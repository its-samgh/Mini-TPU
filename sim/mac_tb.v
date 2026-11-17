`timescale 1ns / 1ps

module mac_tb;
    reg clk = 0;
    reg reset = 0;
    reg enable = 0;
    reg [3:0] a_in = 0;
    reg [3:0] b_in = 0;
    wire [3:0] a_out;
    wire [3:0] b_out;
    wire [8:0] sum;

    mac dut (
        .clk(clk),
        .reset(reset),
        .enable(enable),
        .a_in(a_in),
        .b_in(b_in),
        .a_out(a_out),
        .b_out(b_out),
        .sum(sum)
    );

    always #5 clk = ~clk;

    task check_cycle;
        input next_reset;
        input next_enable;
        input [3:0] next_a;
        input [3:0] next_b;
        input [8:0] expected_sum;
        input [3:0] expected_a;
        input [3:0] expected_b;
        begin
            // Set inputs before the rising edge and sample after the registers update.
            @(negedge clk);
            reset = next_reset;
            enable = next_enable;
            a_in = next_a;
            b_in = next_b;

            @(posedge clk);
            #1;
            if (sum !== expected_sum || a_out !== expected_a || b_out !== expected_b) begin
                $display("FAIL at %0t: sum=%0d A=%0d B=%0d, expected sum=%0d A=%0d B=%0d",
                         $time, sum, a_out, b_out, expected_sum, expected_a, expected_b);
                $stop;
            end
        end
    endtask

    initial begin
        // Reset, accumulate two products, then hold while the inputs change.
        check_cycle(1, 0, 0, 0,  0, 0, 0);
        check_cycle(0, 1, 2, 3,  6, 2, 3);
        check_cycle(0, 1, 4, 5, 26, 4, 5);
        check_cycle(0, 0, 7, 8, 26, 4, 5);

        // Reset wins over enable. Two maximum products must fit in nine bits.
        check_cycle(1, 1, 15, 15,   0,  0,  0);
        check_cycle(0, 1, 15, 15, 225, 15, 15);
        check_cycle(0, 1, 15, 15, 450, 15, 15);

        $display("PASS: MAC reset, accumulation, forwarding, hold, and maximum sum");
        $finish;
    end
endmodule
