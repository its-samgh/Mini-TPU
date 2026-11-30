`timescale 1ns / 1ps

// Both multipliers use the matrices entered on the PS/2 keyboard.
// The display turns both result matrices into pixels for the course adapter.
module tpu_vga #(
    // At 50 MHz, the slow speed is one step per second and KEY2 debounce is 10 ms.
    parameter CLOCK_DIVIDER = 50_000_000,
    parameter KEY2_DEBOUNCE_CYCLES = 500_000
) (
    input wire CLOCK_50,
    input wire PS2_CLK, PS2_DAT,
    // The buttons read 0 when pressed. KEY2 steps once in manual mode.
    input wire [2:0] KEY,
    input wire [3:0] SW,
    output wire [6:0] HEX0, HEX1, HEX2, HEX3,
    output wire [9:0] LEDR,
    // The course adapter drives these pins on the VGA connector.
    output wire [7:0] VGA_R, VGA_G, VGA_B,
    output wire VGA_HS, VGA_VS, VGA_BLANK_N, VGA_SYNC_N, VGA_CLK
);
    wire reset = !KEY[0];
    localparam DEBOUNCE_BITS = (KEY2_DEBOUNCE_CYCLES > 1) ? $clog2(KEY2_DEBOUNCE_CYCLES) : 1;
    localparam [DEBOUNCE_BITS-1:0] DEBOUNCE_LIMIT = KEY2_DEBOUNCE_CYCLES - 1;
    reg [1:0] speed_meta, speed_mode;
    reg [1:0] size_meta, size_mode;
    reg size_locked;
    reg [2:0] entry_size;
    wire [2:0] selected_size = (size_mode == 2'b01) ? 3'd2 :
                               (size_mode == 2'b10) ? 3'd3 : 3'd4;
    wire [2:0] matrix_size = size_locked ? entry_size : selected_size;
    reg key2_meta, key2_sync, key2_pressed, manual_step;
    reg [DEBOUNCE_BITS-1:0] debounce_count;

    wire start, step_enable, sequential_running;
    wire [63:0] matrix_a, matrix_b;
    wire [5:0] input_cell_index;
    wire [3:0] keyboard_value;
    wire matrices_ready, input_valid, input_error;
    wire [9:0] tpu_leds;
    // Each sums bus carries sixteen values.
    wire [3:0] steps;
    wire [159:0] sums;
    wire [6:0] sequential_steps;
    wire [159:0] sequential_sums;
    wire [3:0] sequential_ones = sequential_steps % 7'd10;
    wire [3:0] sequential_tens = sequential_steps / 7'd10;
    // The renderer describes one pixel with its screen column, row, and color.
    // color has one bit each for red, green, and blue, in that order.
    wire [7:0] x;
    wire [6:0] y;
    wire [2:0] color;

    // Synchronize the switches and KEY2 to the board clock. Debounce both
    // KEY2 edges and emit a single pulse when a press is confirmed.
    always @(posedge CLOCK_50) begin
        if (reset) begin
            speed_meta <= 0;
            speed_mode <= 0;
            key2_meta <= 0;
            key2_sync <= 0;
            key2_pressed <= 0;
            manual_step <= 0;
            debounce_count <= 0;
        end else begin
            speed_meta <= SW[1:0];
            speed_mode <= speed_meta;
            key2_meta <= !KEY[2];
            key2_sync <= key2_meta;
            manual_step <= 1'b0;

            if (key2_sync == key2_pressed) begin
                debounce_count <= 0;
            end else if (debounce_count == DEBOUNCE_LIMIT) begin
                debounce_count <= 0;
                key2_pressed <= key2_sync;
                manual_step <= key2_sync;
            end else begin
                debounce_count <= debounce_count + 1'b1;
            end
        end
    end

    // Preview the selected size until the first digit is typed. Keep that
    // size through entry, computation and restart; KEY0 starts a new pair.
    always @(posedge CLOCK_50) begin
        size_meta <= SW[3:2];
        size_mode <= size_meta;
        if (reset) begin
            size_locked <= 1'b0;
            entry_size <= 3'd4;
        end else if (!size_locked && input_valid) begin
            size_locked <= 1'b1;
            entry_size <= selected_size;
        end
    end

    matrix_keyboard_input keyboard (
        .clock(CLOCK_50), .reset(reset), .PS2_CLK(PS2_CLK), .PS2_DAT(PS2_DAT),
        .matrix_size(matrix_size), .matrix_a(matrix_a), .matrix_b(matrix_b),
        .cell_index(input_cell_index),
        .matrices_ready(matrices_ready), .value(keyboard_value),
        .input_valid(input_valid), .input_error(input_error)
    );

    // Keep stepping at the selected rate until the sequential multiplier finishes.
    tpu_m2_core #(.CLOCK_DIVIDER(CLOCK_DIVIDER)) compute (
        .CLOCK_50(CLOCK_50), .KEY(KEY[1:0]), .LEDR(tpu_leds), .HEX0(HEX0), .HEX1(HEX1),
        .matrix_a(matrix_a), .matrix_b(matrix_b), .matrix_size(matrix_size),
        .inputs_ready(matrices_ready),
        .speed_mode(speed_mode), .manual_step(manual_step),
        .continue_stepping(sequential_running), .start(start), .step_enable(step_enable),
        .steps(steps), .sums(sums)
    );

    sequential_matrix_4x4 sequential_compute (
        .clock(CLOCK_50), .reset(reset), .start(start), .step_enable(step_enable),
        .matrix_a(matrix_a), .matrix_b(matrix_b), .matrix_size(matrix_size),
        .running(sequential_running), .steps(sequential_steps), .sums(sequential_sums)
    );

    // The TPU drives HEX1:HEX0. The sequential count uses the next pair.
    seg7 sequential_ones_display (sequential_ones, HEX2);
    seg7 sequential_tens_display (sequential_tens, HEX3);

    // LEDR2 shows both matrices are ready. LEDR6 tracks the whole comparison.
    assign LEDR = {tpu_leds[9], input_error && !matrices_ready,
                   input_valid && !matrices_ready, sequential_running,
                   3'b000, matrices_ready, tpu_leds[1:0]};

    // The renderer walks the picture at the full board clock speed.
    matrix_vga_display draw (
        .clock(CLOCK_50), .reset(reset), .matrix_a(matrix_a), .matrix_b(matrix_b),
        .matrix_size(matrix_size), .input_cell_index(input_cell_index),
        .keyboard_value(keyboard_value),
        .input_valid(input_valid), .input_error(input_error),
        .steps(steps), .sums(sums), .sequential_steps(sequential_steps),
        .sequential_sums(sequential_sums),
        .x(x), .y(y), .color(color)
    );

    // The adapter starts with a black image in video memory. It saves the
    // pixel at (x, y) on every board clock while KEY0 is released. It also
    // reads that memory at its own pixel clock to refresh the monitor.
    vga_adapter #(
        .RESOLUTION("160x120"), .COLOR_DEPTH(3), .BACKGROUND_IMAGE("vga/black.mif")
    ) adapter (
        .clock(CLOCK_50), .resetn(KEY[0]), .x(x), .y(y), .color(color), .write(KEY[0]),
        .VGA_R(VGA_R), .VGA_G(VGA_G), .VGA_B(VGA_B), .VGA_HS(VGA_HS), .VGA_VS(VGA_VS),
        .VGA_BLANK_N(VGA_BLANK_N), .VGA_SYNC_N(VGA_SYNC_N), .VGA_CLK(VGA_CLK)
    );
endmodule

// Compute one product per enabled edge and visit the result cells in row order.
module sequential_matrix_4x4 (
    input wire clock, reset, start, step_enable,
    input wire [2:0] matrix_size,
    input wire [63:0] matrix_a, matrix_b,
    output reg running,
    output reg [6:0] steps,
    output reg [159:0] sums
);
    // Visit only the active NxN cells, using the 4-wide storage stride.
    reg [1:0] row, col, k;
    wire [3:0] cell_index = {row, col};
    wire [3:0] a = matrix_a[16*row + 4*k +: 4];
    wire [3:0] b = matrix_b[16*k + 4*col +: 4];

    // Seed the accumulator with zero on each cell's first product. This
    // starts the next cell without spending a separate step clearing it.
    reg [9:0] accumulated_sum;
    wire [7:0] product = a * b;
    wire [9:0] addend = (k == 0) ? 10'd0 : accumulated_sum;
    wire [9:0] next_sum = addend + {2'b00, product};

    always @(posedge clock) begin
        if (reset || start) begin
            running <= !reset;
            steps <= 0;
            sums <= 0;
            accumulated_sum <= 0;
            row <= 0;
            col <= 0;
            k <= 0;
        end else if (running && step_enable) begin
            accumulated_sum <= next_sum;
            sums[10*cell_index +: 10] <= next_sum;
            steps <= steps + 1'b1;
            if ({1'b0, k} == matrix_size - 3'd1) begin
                k <= 0;
                if ({1'b0, col} == matrix_size - 3'd1) begin
                    col <= 0;
                    if ({1'b0, row} == matrix_size - 3'd1)
                        running <= 1'b0;
                    else
                        row <= row + 1'b1;
                end else
                    col <= col + 1'b1;
            end else
                k <= k + 1'b1;
        end
    end
endmodule

// For each screen coordinate, decide what belongs there and output its color.
module matrix_vga_display (
    input wire clock, reset,
    input wire [2:0] matrix_size,
    input wire [63:0] matrix_a, matrix_b,
    input wire [5:0] input_cell_index,
    input wire [3:0] keyboard_value,
    input wire input_valid, input_error,
    input wire [3:0] steps,
    input wire [159:0] sums,
    input wire [6:0] sequential_steps,
    input wire [159:0] sequential_sums,
    output reg [7:0] x,
    output reg [6:0] y,
    output reg [2:0] color
);
    localparam [2:0] BLACK = 3'b000, BLUE = 3'b001, GREEN = 3'b010,
                     CYAN = 3'b011, RED = 3'b100, MAGENTA = 3'b101,
                     YELLOW = 3'b110, WHITE = 3'b111;
    // Character codes 0 through 9 are the decimal digits.
    localparam [4:0] LETTER_A = 10, LETTER_B = 11, LETTER_C = 12,
                     DASH = 13, ARROW_RIGHT = 14, ARROW_DOWN = 15,
                     TIMES = 16, BLANK = 17,
                     LETTER_T = 18, LETTER_P = 19, LETTER_U = 20,
                     LETTER_S = 21, LETTER_E = 22, LETTER_Q = 23;
    localparam [6:0] TOP_GRID = 40, SEQUENTIAL_GRID = 84;
    wire [6:0] grid_height = {1'b0, matrix_size, 3'b000};
    wire [7:0] result_width = {1'b0, matrix_size, 4'b0000};
    localparam [6:0] TOP_LABEL = 30, SEQUENTIAL_LABEL = 76;

    // The picture is 160 pixels wide and 120 high. Start at its top-left
    // corner, move right until x=159, then go to the start of the next row.
    // After y=119, wrap back to (0, 0) and redraw the picture.
    always @(posedge clock) begin
        if (reset) begin
            x <= 0;
            y <= 0;
        end else if (x == 159) begin
            x <= 0;
            y <= (y == 119) ? 7'd0 : y + 1'b1;
        end else begin
            x <= x + 1'b1;
        end
    end

    // The input grids share the upper result's y range. Both result grids
    // start at x=88 and use 16-pixel-wide cells to fit three decimal digits.
    wire in_top_grid = y >= TOP_GRID && y <= TOP_GRID + grid_height;
    wire in_sequential_grid = y >= SEQUENTIAL_GRID && y <= SEQUENTIAL_GRID + grid_height;
    wire sequential_row = y >= SEQUENTIAL_LABEL;
    wire [6:0] label_top = sequential_row ? SEQUENTIAL_LABEL : TOP_LABEL;
    wire in_label = y >= label_top && y < label_top + 7'd5;

    wire in_a = x >= 8 && x <= 8 + grid_height;
    wire in_b = x >= 48 && x <= 48 + grid_height;
    wire [4:0] input_x = in_a ? x - 8'd8 : x - 8'd48;
    wire [4:0] input_y = y - TOP_GRID;
    wire [3:0] input_index = {input_y[4:3], input_x[4:3]};
    wire [5:0] cells_per_matrix = matrix_size * matrix_size;
    wire [5:0] input_cell = (in_b ? cells_per_matrix : 6'd0) +
                            input_y[4:3] * matrix_size + input_x[4:3];
    wire selected = input_cell == input_cell_index;
    wire show_input = (input_cell < input_cell_index) || (selected && input_valid);
    wire [63:0] input_matrix = in_a ? matrix_a : matrix_b;
    wire [3:0] input_value = input_matrix[4*input_index +: 4];

    wire [4:0] c_y = sequential_row ? y - SEQUENTIAL_GRID : y - TOP_GRID;
    wire [5:0] c_x = x - 8'd88;
    wire [1:0] row = c_y[4:3];
    wire [1:0] col = c_x[5:4];
    wire [3:0] cell_index = {row, col};

    // The TPU waits row + col steps for the first product. The single MAC
    // waits N steps for each earlier active cell in row order.
    wire [6:0] result_steps = sequential_row ? sequential_steps : {3'b000, steps};
    wire [6:0] wait_steps = sequential_row ? (row * matrix_size + col) * matrix_size :
                            {5'b0, row} + {5'b0, col};
    wire result_started = result_steps > wait_steps;
    wire result_finished = result_steps >= wait_steps + {4'b0000, matrix_size};
    wire [2:0] result_ink = !result_started ? WHITE : (result_finished ? GREEN : YELLOW);

    // Use the same decimal digit logic for both result grids.
    wire [159:0] result_sums = sequential_row ? sequential_sums : sums;
    wire [9:0] value = result_sums[10*cell_index +: 10];
    wire [3:0] hundreds = value / 10'd100;
    wire [3:0] tens = (value / 10'd10) % 10'd10;
    wire [3:0] ones = value % 10'd10;

    reg [4:0] character; // Which digit or symbol goes here.
    reg [2:0] ink;
    reg [1:0] glyph_x;   // Column inside the character, from 0 to 2.
    reg [2:0] glyph_y;   // Row inside the character, from 0 to 4.
    reg [14:0] glyph;    // All 15 pixels of the selected character.

    // For the current (x, y), start with black and an empty character.
    // This block recalculates the pixel whenever its inputs change.
    always @(*) begin
        color = BLACK;
        character = BLANK;
        ink = WHITE;
        glyph_x = 0;
        glyph_y = 0;

        if (in_label) begin
            glyph_x = x[1:0];
            glyph_y = y - label_top;
            case (x[7:2])
                6'd6:  if (!sequential_row) begin character = LETTER_A;    ink = CYAN;    end
                6'd7:  if (!sequential_row) begin character = ARROW_RIGHT; ink = CYAN;    end
                6'd16: if (!sequential_row) begin character = LETTER_B;    ink = MAGENTA; end
                6'd17: if (!sequential_row) begin character = ARROW_DOWN;  ink = MAGENTA; end
                6'd22: character = LETTER_C;
                6'd24: character = sequential_row ? LETTER_S : LETTER_T;
                6'd25: character = sequential_row ? LETTER_E : LETTER_P;
                6'd26: character = sequential_row ? LETTER_Q : LETTER_U;
                default: character = BLANK;
            endcase
        end

        if (x >= 43 && x < 46 && y >= 54 && y < 59) begin
            character = TIMES;
            glyph_x = x - 8'd43;
            glyph_y = y - 7'd54;
        end

        if (in_top_grid && (in_a || in_b)) begin
            if (input_x[2:0] == 0 || input_y[2:0] == 0) begin
                color = BLUE;
            end else begin
                if (selected)
                    color = input_error ? RED : GREEN;
                if (show_input && input_x[2:0] >= 2 && input_x[2:0] <= 4 && input_y[2:0] >= 2) begin
                    character = selected ? {1'b0, keyboard_value} : {1'b0, input_value};
                    ink = selected ? WHITE : (in_a ? CYAN : MAGENTA);
                    glyph_x = input_x[2:0] - 3'd2;
                    glyph_y = input_y[2:0] - 3'd2;
                end
            end
        end else if ((in_top_grid || in_sequential_grid) && x >= 88 && x <= 88 + result_width) begin
            if (c_x[3:0] == 0 || c_y[2:0] == 0) begin
                color = BLUE;
            end else if (c_y[2:0] >= 2) begin
                // Use the middle slot for the dash and right-align sums.
                glyph_x = c_x[1:0];
                glyph_y = c_y[2:0] - 3'd2;
                ink = result_ink;
                if (!result_started) begin
                    if (c_x[3:2] == 2'd2) character = DASH;
                end else begin
                    case (c_x[3:2])
                        2'd1: if (value >= 100) character = {1'b0, hundreds};
                        2'd2: if (value >= 10) character = {1'b0, tens};
                        2'd3: character = {1'b0, ones};
                        default: character = BLANK;
                    endcase
                end
            end
        end

        // The top-left pixel is bit 14. Move down by subtracting three bits
        // per row, then move right by subtracting one bit per column.
        // Use the selected ink when the stencil bit is 1.
        glyph = font(character);
        if (glyph_x < 3 && glyph_y < 5 && glyph[14 - 3*glyph_y - glyph_x])
            color = ink;
    end

    // A glyph is a 3-by-5 stencil. Read each group of three bits as one
    // row, starting at the top. For 2, the five rows are shown below.
    //   111   ###
    //   001   ..#
    //   111   ###
    //   100   #..
    //   111   ###
    // The default stencil is empty, so it contributes no pixels.
    function [14:0] font;
        input [4:0] ch;
        begin
            case (ch)
                5'd0: font = 15'b111_101_101_101_111;
                5'd1: font = 15'b010_110_010_010_111;
                5'd2: font = 15'b111_001_111_100_111;
                5'd3: font = 15'b111_001_111_001_111;
                5'd4: font = 15'b101_101_111_001_001;
                5'd5: font = 15'b111_100_111_001_111;
                5'd6: font = 15'b111_100_111_101_111;
                5'd7: font = 15'b111_001_010_010_010;
                5'd8: font = 15'b111_101_111_101_111;
                5'd9: font = 15'b111_101_111_001_111;
                LETTER_A: font = 15'b010_101_111_101_101;
                LETTER_B: font = 15'b110_101_110_101_110;
                LETTER_C: font = 15'b111_100_100_100_111;
                DASH: font = 15'b000_000_111_000_000;
                ARROW_RIGHT: font = 15'b100_010_111_010_100;
                ARROW_DOWN: font = 15'b010_010_010_111_010;
                TIMES: font = 15'b000_101_010_101_000;
                LETTER_T: font = 15'b111_010_010_010_010;
                LETTER_P: font = 15'b110_101_110_100_100;
                LETTER_U: font = 15'b101_101_101_101_111;
                LETTER_S: font = 15'b111_100_111_001_111;
                LETTER_E: font = 15'b111_100_110_100_111;
                LETTER_Q: font = 15'b111_101_101_111_001;
                default: font = 0;
            endcase
        end
    endfunction
endmodule
