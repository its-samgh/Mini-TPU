`timescale 1ns / 1ps

module systolic_array_4x4 (
    input wire clk,
    input wire reset,
    input wire enable,
    input wire [15:0] a_left,
    input wire [15:0] b_top,
    output wire [159:0] c
);
    // Input lane 0 is the low nibble. Results are row-major from the low bits.

    // Each MAC forwards A to the right and B down on enabled edges.
    wire [3:0] a_00_to_01, a_01_to_02, a_02_to_03;
    wire [3:0] a_10_to_11, a_11_to_12, a_12_to_13;
    wire [3:0] a_20_to_21, a_21_to_22, a_22_to_23;
    wire [3:0] a_30_to_31, a_31_to_32, a_32_to_33;

    wire [3:0] b_00_to_10, b_01_to_11, b_02_to_12, b_03_to_13;
    wire [3:0] b_10_to_20, b_11_to_21, b_12_to_22, b_13_to_23;
    wire [3:0] b_20_to_30, b_21_to_31, b_22_to_32, b_23_to_33;

    // Four unsigned 4-bit products can sum to 900.
    localparam ACC_WIDTH = 10;

    // Row 0
    mac #(.ACC_WIDTH(ACC_WIDTH)) mac00 (
        .clk(clk), .reset(reset), .enable(enable),
        .a_in(a_left[3:0]), .b_in(b_top[3:0]),
        .a_out(a_00_to_01), .b_out(b_00_to_10), .sum(c[9:0])
    );
    mac #(.ACC_WIDTH(ACC_WIDTH)) mac01 (
        .clk(clk), .reset(reset), .enable(enable),
        .a_in(a_00_to_01), .b_in(b_top[7:4]),
        .a_out(a_01_to_02), .b_out(b_01_to_11), .sum(c[19:10])
    );
    mac #(.ACC_WIDTH(ACC_WIDTH)) mac02 (
        .clk(clk), .reset(reset), .enable(enable),
        .a_in(a_01_to_02), .b_in(b_top[11:8]),
        .a_out(a_02_to_03), .b_out(b_02_to_12), .sum(c[29:20])
    );
    mac #(.ACC_WIDTH(ACC_WIDTH)) mac03 (
        .clk(clk), .reset(reset), .enable(enable),
        .a_in(a_02_to_03), .b_in(b_top[15:12]),
        .a_out(), .b_out(b_03_to_13), .sum(c[39:30])
    );

    // Row 1
    mac #(.ACC_WIDTH(ACC_WIDTH)) mac10 (
        .clk(clk), .reset(reset), .enable(enable),
        .a_in(a_left[7:4]), .b_in(b_00_to_10),
        .a_out(a_10_to_11), .b_out(b_10_to_20), .sum(c[49:40])
    );
    mac #(.ACC_WIDTH(ACC_WIDTH)) mac11 (
        .clk(clk), .reset(reset), .enable(enable),
        .a_in(a_10_to_11), .b_in(b_01_to_11),
        .a_out(a_11_to_12), .b_out(b_11_to_21), .sum(c[59:50])
    );
    mac #(.ACC_WIDTH(ACC_WIDTH)) mac12 (
        .clk(clk), .reset(reset), .enable(enable),
        .a_in(a_11_to_12), .b_in(b_02_to_12),
        .a_out(a_12_to_13), .b_out(b_12_to_22), .sum(c[69:60])
    );
    mac #(.ACC_WIDTH(ACC_WIDTH)) mac13 (
        .clk(clk), .reset(reset), .enable(enable),
        .a_in(a_12_to_13), .b_in(b_03_to_13),
        .a_out(), .b_out(b_13_to_23), .sum(c[79:70])
    );

    // Row 2
    mac #(.ACC_WIDTH(ACC_WIDTH)) mac20 (
        .clk(clk), .reset(reset), .enable(enable),
        .a_in(a_left[11:8]), .b_in(b_10_to_20),
        .a_out(a_20_to_21), .b_out(b_20_to_30), .sum(c[89:80])
    );
    mac #(.ACC_WIDTH(ACC_WIDTH)) mac21 (
        .clk(clk), .reset(reset), .enable(enable),
        .a_in(a_20_to_21), .b_in(b_11_to_21),
        .a_out(a_21_to_22), .b_out(b_21_to_31), .sum(c[99:90])
    );
    mac #(.ACC_WIDTH(ACC_WIDTH)) mac22 (
        .clk(clk), .reset(reset), .enable(enable),
        .a_in(a_21_to_22), .b_in(b_12_to_22),
        .a_out(a_22_to_23), .b_out(b_22_to_32), .sum(c[109:100])
    );
    mac #(.ACC_WIDTH(ACC_WIDTH)) mac23 (
        .clk(clk), .reset(reset), .enable(enable),
        .a_in(a_22_to_23), .b_in(b_13_to_23),
        .a_out(), .b_out(b_23_to_33), .sum(c[119:110])
    );

    // Row 3
    mac #(.ACC_WIDTH(ACC_WIDTH)) mac30 (
        .clk(clk), .reset(reset), .enable(enable),
        .a_in(a_left[15:12]), .b_in(b_20_to_30),
        .a_out(a_30_to_31), .b_out(), .sum(c[129:120])
    );
    mac #(.ACC_WIDTH(ACC_WIDTH)) mac31 (
        .clk(clk), .reset(reset), .enable(enable),
        .a_in(a_30_to_31), .b_in(b_21_to_31),
        .a_out(a_31_to_32), .b_out(), .sum(c[139:130])
    );
    mac #(.ACC_WIDTH(ACC_WIDTH)) mac32 (
        .clk(clk), .reset(reset), .enable(enable),
        .a_in(a_31_to_32), .b_in(b_22_to_32),
        .a_out(a_32_to_33), .b_out(), .sum(c[149:140])
    );
    mac #(.ACC_WIDTH(ACC_WIDTH)) mac33 (
        .clk(clk), .reset(reset), .enable(enable),
        .a_in(a_32_to_33), .b_in(b_23_to_33),
        .a_out(), .b_out(), .sum(c[159:150])
    );

    /* Original generate-based implementation
    wire [3:0] a_path [0:3][0:4];
    wire [3:0] b_path [0:4][0:3];

    genvar row, col;
    generate
        for (row = 0; row < 4; row = row + 1) begin : rows
            assign a_path[row][0] = a_left[4*row +: 4];
            assign b_path[0][row] = b_top[4*row +: 4];

            for (col = 0; col < 4; col = col + 1) begin : cols
                // Four unsigned 4-bit products can sum to 900.
                mac #(.ACC_WIDTH(10)) cell_mac (
                    .clk(clk), .reset(reset), .enable(enable),
                    .a_in(a_path[row][col]), .b_in(b_path[row][col]),
                    .a_out(a_path[row][col + 1]), .b_out(b_path[row + 1][col]),
                    .sum(c[10*(4*row + col) +: 10])
                );
            end
        end
    endgenerate
    */
endmodule
