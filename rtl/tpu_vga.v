`timescale 1ns / 1ps

module tpu_vga #(
    parameter CLOCK_DIVIDER = 50_000_000
) (
    input wire CLOCK_50,
    input wire PS2_CLK, PS2_DAT,
    input wire [1:0] KEY,
    output wire [6:0] HEX0, HEX1,
    output wire [9:0] LEDR,
    output wire [7:0] VGA_R, VGA_G, VGA_B,
    output wire VGA_HS, VGA_VS, VGA_BLANK_N, VGA_SYNC_N, VGA_CLK
);
    wire [3:0] steps;
    wire [159:0] sums;
    wire [63:0] matrix_A, matrix_B;
    wire [5:0] cell_index;
    wire matrices_ready;
    wire [3:0] keyboard_value;
    wire input_valid, input_error;
    wire [7:0] x;
    wire [6:0] y;
    wire [2:0] color;

    tpu_m2_core #(.CLOCK_DIVIDER(CLOCK_DIVIDER)) compute (
        .CLOCK_50(CLOCK_50), .PS2_CLK(PS2_CLK), .PS2_DAT(PS2_DAT),
        .KEY(KEY), .LEDR(LEDR), .HEX0(HEX0), .HEX1(HEX1),
        .steps(steps), .sums(sums),
        .matrix_A(matrix_A), .matrix_B(matrix_B),
        .cell_index(cell_index), .matrices_ready(matrices_ready),
        .keyboard_value(keyboard_value), .input_valid(input_valid),
        .input_error(input_error)
    );

    matrix_vga_display draw (
        .clock(CLOCK_50), .reset(!KEY[0]), .steps(steps), .sums(sums),
        .matrix_A(matrix_A), .matrix_B(matrix_B),
        .input_cell_index(cell_index), .matrices_ready(matrices_ready),
        .keyboard_value(keyboard_value), .input_valid(input_valid),
        .input_error(input_error), .x(x), .y(y), .color(color)
    );

    vga_adapter #(
        .RESOLUTION("160x120"), .COLOR_DEPTH(3), .BACKGROUND_IMAGE("vga/black.mif")
    ) adapter (
        .clock(CLOCK_50), .resetn(KEY[0]), .x(x), .y(y), .color(color), .write(KEY[0]),
        .VGA_R(VGA_R), .VGA_G(VGA_G), .VGA_B(VGA_B), .VGA_HS(VGA_HS), .VGA_VS(VGA_VS),
        .VGA_BLANK_N(VGA_BLANK_N), .VGA_SYNC_N(VGA_SYNC_N), .VGA_CLK(VGA_CLK)
    );
endmodule

module matrix_vga_display (
    input wire clock, reset,
    input wire [3:0] steps,
    input wire [159:0] sums,
    input wire [63:0] matrix_A, matrix_B,
    input wire [5:0] input_cell_index,
    input wire matrices_ready,
    input wire [3:0] keyboard_value,
    input wire input_valid, input_error,
    output reg [7:0] x,
    output reg [6:0] y,
    output reg [2:0] color
);
    localparam [3:0] LETTER_A = 10, LETTER_B = 11, LETTER_C = 12, BLANK = 15;

    // Scan the original 160x120 picture continuously.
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

    wire [4:0] grid_y = y - 7'd40;
    wire [5:0] c_x = x - 8'd88;
    wire [1:0] row = grid_y[4:3];
    wire [1:0] col = c_x[5:4];

    // Matrix C: original result selection and reveal timing.
    wire [3:0] cell_index = {row, col};
    wire [9:0] value = sums[10*cell_index +: 10];
    wire [3:0] finish_step = 4'd4 + {2'b00, row} + {2'b00, col};
    wire [3:0] hundreds = value / 10'd100;
    wire [3:0] tens = (value / 10'd10) % 10'd10;
    wire [3:0] ones = value % 10'd10;

    // A and B: select the stored value for the current pixel's cell.
    wire drawing_B = (x >= 48);
    wire [4:0] ab_x = drawing_B ? (x - 8'd48) : (x - 8'd8);
    wire [1:0] ab_col = ab_x[4:3];
    wire [3:0] ab_cell = {row, ab_col};
    wire [5:0] global_cell = {1'b0, drawing_B, ab_cell};
    wire selected = !matrices_ready && (global_cell == input_cell_index);
    wire filled = (global_cell < input_cell_index);
    wire [3:0] stored_value = drawing_B ? matrix_B[4*ab_cell +: 4] :
                                         matrix_A[4*ab_cell +: 4];
    wire [3:0] ab_value = selected ? keyboard_value : stored_value;
    wire show_value = filled || (selected && input_valid);

    reg [3:0] character;
    reg [1:0] glyph_x;
    reg [2:0] glyph_y;
    reg [14:0] glyph;

    always @(*) begin
        color = 3'b000;
        character = BLANK;
        glyph_x = 0;
        glyph_y = 0;

        // Original labels.
        if (y >= 30 && y < 35) begin
            glyph_x = x[1:0];
            glyph_y = y - 7'd30;
            if (x >= 24 && x < 27) character = LETTER_A;
            if (x >= 64 && x < 67) character = LETTER_B;
            if (x >= 120 && x < 123) character = LETTER_C;
        end

        if (y >= 40 && y <= 72) begin
            if ((x >= 8 && x <= 40) || (x >= 48 && x <= 80)) begin
                if (x[2:0] == 0 || grid_y[2:0] == 0) begin
                    color = 3'b001;
                end else begin
                    // Green selected cell; keep original blue grid.
                    if (selected)
                        color = input_error ? 3'b100 : 3'b010;

                    // Original single-digit placement, now using live data.
                    if (show_value && ab_value <= 4'd9 &&
                        x[2:0] >= 2 && x[2:0] <= 4 &&
                        grid_y[2:0] >= 2 && grid_y[2:0] <= 6) begin
                        character = ab_value;
                        glyph_x = x[2:0] - 3'd2;
                        glyph_y = grid_y[2:0] - 3'd2;
                    end
                end
            end else if (x >= 88 && x <= 152) begin
                // Original Matrix C drawing logic.
                if (c_x[3:0] == 0 || grid_y[2:0] == 0) begin
                    color = 3'b001;
                end else if (steps >= finish_step && grid_y[2:0] >= 2) begin
                    glyph_x = c_x[1:0];
                    glyph_y = grid_y[2:0] - 3'd2;
                    case (c_x[3:2])
                        2'd1: if (value >= 100) character = hundreds;
                        2'd2: if (value >= 10) character = tens;
                        2'd3: character = ones;
                        default: character = BLANK;
                    endcase
                end
            end
        end

        glyph = font(character);
        if (glyph_x < 3 && glyph_y < 5 && glyph[14 - 3*glyph_y - glyph_x])
            color = 3'b111;
    end

    // Original 3x5 font.
    function [14:0] font;
        input [3:0] ch;
        begin
            case (ch)
                4'd0: font = 15'b111_101_101_101_111;
                4'd1: font = 15'b010_110_010_010_111;
                4'd2: font = 15'b111_001_111_100_111;
                4'd3: font = 15'b111_001_111_001_111;
                4'd4: font = 15'b101_101_111_001_001;
                4'd5: font = 15'b111_100_111_001_111;
                4'd6: font = 15'b111_100_111_101_111;
                4'd7: font = 15'b111_001_010_010_010;
                4'd8: font = 15'b111_101_111_101_111;
                4'd9: font = 15'b111_101_111_001_111;
                LETTER_A: font = 15'b010_101_111_101_101;
                LETTER_B: font = 15'b110_101_110_101_110;
                LETTER_C: font = 15'b111_100_100_100_111;
                default: font = 0;
            endcase
        end
    endfunction
endmodule
