`timescale 1ns / 1ps

// Simulation shell: tests inspect the renderer before vendor RAM and PLL.
module vga_adapter #(
    parameter RESOLUTION = "160x120", COLOR_DEPTH = 3, BACKGROUND_IMAGE = ""
) (
    input wire clock, resetn, write,
    input wire [7:0] x,
    input wire [6:0] y,
    input wire [COLOR_DEPTH-1:0] color,
    output wire [7:0] VGA_R, VGA_G, VGA_B,
    output wire VGA_HS, VGA_VS, VGA_BLANK_N, VGA_SYNC_N, VGA_CLK
);
endmodule
