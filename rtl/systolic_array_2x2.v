`timescale 1ns / 1ps

module systolic_array_2x2 (
    input wire clk,
    input wire reset,
    input wire enable,
    input wire [3:0] a_left_0,
    input wire [3:0] a_left_1,
    input wire [3:0] b_top_0,
    input wire [3:0] b_top_1,
    output wire [8:0] c00,
    output wire [8:0] c01,
    output wire [8:0] c10,
    output wire [8:0] c11
);
    // Each MAC forwards A to the right and B down on enabled edges.
    wire [3:0] a_00_to_01, a_10_to_11;
    wire [3:0] b_00_to_10, b_01_to_11;

    mac mac00 (
        .clk(clk), .reset(reset), .enable(enable),
        .a_in(a_left_0), .b_in(b_top_0),
        .a_out(a_00_to_01), .b_out(b_00_to_10), .sum(c00)
    );
    mac mac01 (
        .clk(clk), .reset(reset), .enable(enable),
        .a_in(a_00_to_01), .b_in(b_top_1),
        .a_out(), .b_out(b_01_to_11), .sum(c01)
    );
    mac mac10 (
        .clk(clk), .reset(reset), .enable(enable),
        .a_in(a_left_1), .b_in(b_00_to_10),
        .a_out(a_10_to_11), .b_out(), .sum(c10)
    );
    mac mac11 (
        .clk(clk), .reset(reset), .enable(enable),
        .a_in(a_10_to_11), .b_in(b_01_to_11),
        .a_out(), .b_out(), .sum(c11)
    );
endmodule
