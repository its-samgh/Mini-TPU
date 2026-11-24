`timescale 1ns / 1ps

module cycle_counter (
    input wire clk,
    input wire reset,
    input wire start,
    input wire step_enable,
    output wire compute_enable,
    output wire done,
    output reg running,
    output reg [3:0] cycles
);
    // Four products plus three row delays and three column delays.
    localparam [3:0] TOTAL_CYCLES = 4'd10;

    // Before each enabled edge, cycles is the feeder's zero-based step index.
    assign compute_enable = running && step_enable && !reset && !start;
    assign done = (cycles == TOTAL_CYCLES);

    always @(posedge clk) begin
        if (reset) begin
            running <= 1'b0;
            cycles <= 4'd0;
        end else if (start) begin
            running <= 1'b1;
            cycles <= 4'd0;
        end else if (compute_enable) begin
            cycles <= cycles + 4'd1;
            if (cycles == TOTAL_CYCLES - 4'd1)
                running <= 1'b0;
        end
    end
endmodule
