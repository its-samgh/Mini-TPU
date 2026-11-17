`timescale 1ns / 1ps
// a MAC is a multiply-accumulate unit
// It multiplies two numbers and adds the product to a running total
module mac #(
    parameter ACC_WIDTH = 9
) (
    input wire clk,
    input wire reset,
    input wire enable,
    input wire [3:0] a_in,
    input wire [3:0] b_in,
    output reg [3:0] a_out,
    output reg [3:0] b_out,
    output reg [ACC_WIDTH-1:0] sum
);
    // An unsigned 4-bit by 4-bit product needs up to 8 bits
    wire [7:0] product;
    assign product = a_in * b_in;

    always @(posedge clk) begin
        // Synchronous reset takes priority over enable and clears stale operands
        if (reset) begin
            sum <= 0;
            a_out <= 0;
            b_out <= 0;
        end else if (enable) begin
            // Accumulate the current inputs and forward them on the same edge
            // The cell to the right receives A and the cell below receives B
            sum <= sum + product;
            a_out <= a_in;
            b_out <= b_in;
        end
        // With enable low, all three registers hold their values
    end
endmodule
