`timescale 1ns / 1ps

module cycle_counter (
    input wire clk,
    input wire reset,
    input wire start,
    input wire step_enable,
    input wire [2:0] matrix_size,
    output wire compute_enable,
    output wire done,
    output reg running,
    output reg [3:0] cycles
);
    // N products plus N-1 row delays and N-1 column delays: 3*N-2.
    wire [3:0] total_cycles = (matrix_size == 3'd2) ? 4'd4 :
                              (matrix_size == 3'd3) ? 4'd7 : 4'd10;

    // Before each enabled edge, cycles is the feeder's zero-based step index.
    assign compute_enable = running && step_enable && !reset && !start;
    assign done = (cycles == total_cycles);

    always @(posedge clk) begin
        if (reset) begin
            running <= 1'b0;
            cycles <= 4'd0;
        end else if (start) begin
            running <= 1'b1;
            cycles <= 4'd0;
        end else if (compute_enable) begin
            cycles <= cycles + 4'd1;
            if (cycles == total_cycles - 4'd1)
                running <= 1'b0;
        end
    end
endmodule
