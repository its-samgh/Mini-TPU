`timescale 1ns / 1ps

module systolic_array_2x2_tb;
    reg clk = 0;
    reg reset = 0;
    reg enable = 0;
    reg [3:0] a_left_0 = 0, a_left_1 = 0;
    reg [3:0] b_top_0 = 0, b_top_1 = 0;
    wire [8:0] c00, c01, c10, c11;

    systolic_array_2x2 dut (
        .clk(clk), .reset(reset), .enable(enable),
        .a_left_0(a_left_0), .a_left_1(a_left_1),
        .b_top_0(b_top_0), .b_top_1(b_top_1),
        .c00(c00), .c01(c01), .c10(c10), .c11(c11)
    );

    always #5 clk = ~clk;

    task check_cycle;
        input next_reset, next_enable;
        input [3:0] a0, a1, b0, b1;
        input [8:0] expected_00, expected_01, expected_10, expected_11;
        begin
            // Drive before the rising edge and sample after the MAC registers update.
            @(negedge clk);
            reset = next_reset;
            enable = next_enable;
            a_left_0 = a0;
            a_left_1 = a1;
            b_top_0 = b0;
            b_top_1 = b1;

            @(posedge clk);
            #1;
            if ({c00, c01, c10, c11} !== {expected_00, expected_01, expected_10, expected_11}) begin
                $fatal(1, "At %0t: C=[%0d %0d; %0d %0d], expected [%0d %0d; %0d %0d]",
                       $time, c00, c01, c10, c11,
                       expected_00, expected_01, expected_10, expected_11);
            end
        end
    endtask

    initial begin
        // [1 2; 3 4] x [5 6; 7 8] = [19 22; 43 50].
        // Row 1 and column 1 start one enabled edge later than row 0 and column 0.
        check_cycle(1, 0,  0,  0,  0,  0,    0,   0,   0,   0);
        check_cycle(0, 1,  1,  0,  5,  0,    5,   0,   0,   0); // edge 1
        check_cycle(0, 1,  2,  3,  7,  6,   19,   6,  15,   0); // edge 2
        check_cycle(0, 0, 15, 15, 15, 15,   19,   6,  15,   0); // pause mid-product
        check_cycle(0, 1,  0,  4,  0,  8,   19,  22,  43,  18); // edge 3
        check_cycle(0, 1,  0,  0,  0,  0,   19,  22,  43,  50); // edge 4 (drain)
        check_cycle(0, 0, 15, 15, 15, 15,   19,  22,  43,  50); // hold result
        $display("C = [%0d %0d; %0d %0d]", c00, c01, c10, c11);

        // Reset wins over enable. Every output must fit two products of 15 x 15.
        check_cycle(1, 1, 15, 15, 15, 15,    0,   0,   0,   0);
        check_cycle(0, 1, 15,  0, 15,  0,  225,   0,   0,   0);
        check_cycle(0, 1, 15, 15, 15, 15,  450, 225, 225,   0);
        check_cycle(0, 1,  0, 15,  0, 15,  450, 450, 450, 225);
        check_cycle(0, 1,  0,  0,  0,  0,  450, 450, 450, 450);

        $display("PASS: 2x2 systolic array product, timing, pause, reset, and maximum sum");
        $finish;
    end
endmodule
