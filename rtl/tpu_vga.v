`timescale 1ns / 1ps

// Follow this file in three parts. The existing TPU computes the numbers,
// matrix_vga_display turns them into pixels, and the course adapter drives VGA.
module tpu_vga #(
    // At 50 MHz, this gives the TPU one computation step per second.
    parameter CLOCK_DIVIDER = 50_000_000
) (
    input wire CLOCK_50,
    // The buttons read 0 when pressed. KEY0 resets and KEY1 starts a run.
    input wire [1:0] KEY,
    output wire [6:0] HEX0, HEX1,
    output wire [9:0] LEDR,
    // The course adapter drives these pins on the VGA connector.
    output wire [7:0] VGA_R, VGA_G, VGA_B,
    output wire VGA_HS, VGA_VS, VGA_BLANK_N, VGA_SYNC_N, VGA_CLK
);
    // The step count matches HEX. The sums bus carries sixteen 10-bit values.
    wire [3:0] steps;
    wire [159:0] sums;
    // The renderer describes one pixel with its screen column, row, and color.
    // color has one bit each for red, green, and blue, in that order.
    wire [7:0] x;
    wire [6:0] y;
    wire [2:0] color;

    // The Milestone 2 core feeds the matrices, runs the MACs, and updates HEX.
    tpu_m2_core #(.CLOCK_DIVIDER(CLOCK_DIVIDER)) compute (
        .CLOCK_50(CLOCK_50), .KEY(KEY), .LEDR(LEDR), .HEX0(HEX0), .HEX1(HEX1),
        .steps(steps), .sums(sums)
    );

    // The renderer walks the picture at the full board clock speed.
    // Its reset is active high, so invert KEY0 to reset it when pressed.
    matrix_vga_display draw (
        .clock(CLOCK_50), .reset(!KEY[0]), .steps(steps), .sums(sums),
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

// For each screen coordinate, decide what belongs there and output its color.
module matrix_vga_display (
    input wire clock, reset,
    input wire [3:0] steps,
    input wire [159:0] sums,
    output reg [7:0] x,
    output reg [6:0] y,
    output reg [2:0] color
);
    // Character codes 0 through 9 are the decimal digits. These codes select
    // the letters above the grids and an empty character.
    localparam [3:0] LETTER_A = 10, LETTER_B = 11, LETTER_C = 12, BLANK = 15;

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

    // All three grids start at y=40 and have 8-pixel-high cells. A starts
    // at x=8 and B at x=48, with 8-pixel-wide cells. C starts at x=88 and
    // has 16-pixel-wide cells to fit three decimal digits.
    wire [4:0] grid_y = y - 7'd40;
    wire [5:0] c_x = x - 8'd88;

    // Split each offset into a cell number and a position within that cell.
    // For example, grid_y=10 is in row 1 and two pixels below its top.
    // The high bits give row and col. The low bits locate borders and digits.
    wire [1:0] row = grid_y[4:3];
    wire [1:0] col = c_x[5:4];

    // {row, col} packs two 2-bit numbers into 4*row + col. The sums bus puts
    // C[0][0] in bits 9:0, C[0][1] in bits 19:10, and so on across each row.
    // The +: 10 syntax takes ten bits starting at the given bit index.
    wire [3:0] cell_index = {row, col};
    wire [9:0] value = sums[10*cell_index +: 10];

    // A MAC needs four products. Each row down or column right adds one
    // step for the operands to reach it. C[0][0] finishes at HEX 04 and
    // C[3][3] at HEX 10. The leading zero bits make each term 4 bits wide.
    wire [3:0] finish_step = 4'd4 + {2'b00, row} + {2'b00, col};

    // Split the binary sum into decimal digits that the font can draw.
    // Integer division drops the remainder and % gives the remainder.
    // For 104, the digits are 1, 0, and 4.
    wire [3:0] hundreds = value / 10'd100;
    wire [3:0] tens = (value / 10'd10) % 10'd10;
    wire [3:0] ones = value % 10'd10;

    reg [3:0] character; // Which digit or letter goes here.
    reg [1:0] glyph_x;   // Column inside the character, from 0 to 2.
    reg [2:0] glyph_y;   // Row inside the character, from 0 to 4.
    reg [14:0] glyph;    // All 15 pixels of the selected character.

    // For the current (x, y), start with black and an empty character.
    // This block recalculates the pixel whenever its inputs change.
    always @(*) begin
        color = 3'b000;
        character = BLANK;
        glyph_x = 0;
        glyph_y = 0;

        // The labels occupy five pixel rows above the matrices. They start
        // at x=24, 64, and 120. Each start is a multiple of four, so x[1:0]
        // gives the offset from the label's left edge.
        if (y >= 30 && y < 35) begin
            glyph_x = x[1:0];
            glyph_y = y - 7'd30;
            if (x >= 24 && x < 27) character = LETTER_A;
            if (x >= 64 && x < 67) character = LETTER_B;
            if (x >= 120 && x < 123) character = LETTER_C;
        end

        // The y=72 row closes the bottom edge of the grids.
        if (y >= 40 && y <= 72) begin
            // A and B share this drawing logic. x[2:0] is the horizontal
            // offset within an 8-pixel cell because both grids start at
            // multiples of eight. Offset zero draws a blue grid line.
            if ((x >= 8 && x <= 40) || (x >= 48 && x <= 80)) begin
                if (x[2:0] == 0 || grid_y[2:0] == 0) begin
                    color = 3'b001;
                end else if (x[2:0] >= 2 && x[2:0] <= 4 && grid_y[2:0] >= 2) begin
                    // Match the fixed preset in matrix_4x4_feeder in
                    // m2-tpu.v. A's rows repeat 1, 2, 3, 4 and B's rows
                    // repeat 5, 6, 7, 8. Pick 1 or 5, then add the row number.
                    character = ((x < 48) ? 4'd1 : 4'd5) + {2'b00, row};
                    // Each digit starts two pixels right and two down
                    // from the cell's top-left corner.
                    glyph_x = x[2:0] - 3'd2;
                    glyph_y = grid_y[2:0] - 3'd2;
                end
            end else if (x >= 88 && x <= 152) begin
                // C has wider cells, so use the bottom four bits to find
                // the left edge. At x=152 those bits wrap to zero and draw
                // the right edge too.
                if (c_x[3:0] == 0 || grid_y[2:0] == 0) begin
                    color = 3'b001;
                end else if (steps >= finish_step && grid_y[2:0] >= 2) begin
                    // Once the MAC finishes, draw the number right-aligned.
                    // Each digit slot is 4 pixels wide, with 3 for the
                    // character and 1 for spacing. Slots 1, 2, and 3 are
                    // hundreds, tens, and ones. Blank slots hide leading zeros.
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

        // The top-left pixel is bit 14. Move down by subtracting three bits
        // per row, then move right by subtracting one bit per column.
        // Paint the pixel white when the selected bit is 1.
        glyph = font(character);
        if (glyph_x < 3 && glyph_y < 5 && glyph[14 - 3*glyph_y - glyph_x])
            color = 3'b111;
    end

    // A glyph is a 3-by-5 stencil. Read each group of three bits as one
    // row, starting at the top. For 2, the five rows are shown below.
    //   111   ###
    //   001   ..#
    //   111   ###
    //   100   #..
    //   111   ###
    // The default stencil is empty, so it contributes no white pixels.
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
