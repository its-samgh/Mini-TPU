
`timescale 1ns / 1ps

module feeder_tb;

    reg clk = 0;
    reg reset = 1;
    reg start = 0;
    reg enable = 0;

    wire [3:0] a_top, a_bottom;
    wire [3:0] b_left, b_right;

    wire [8:0] c00, c01, c10, c11;

    always #5 clk = ~clk;

    // harish's matrix feeder
    matrix_feeder feeder(
        .clock(clk),
        .reset(reset),
        .start(start),
        .step_enable(enable),
        .a_top(a_top),
        .a_bottom(a_bottom),
        .b_left(b_left),
        .b_right(b_right)
    );

    // sam's 2x2 systolic array
    systolic_array_2x2 array_inst(
        .clk(clk),
        .reset(reset),
        .enable(enable),
        .a_left_0(a_top),
        .a_left_1(a_bottom),
        .b_top_0(b_left),
        .b_top_1(b_right),
        .c00(c00),
        .c01(c01),
        .c10(c10),
        .c11(c11)
    );

    // check inputs before the edge and results after the edge
    task check_step;
        input [3:0] ea0, ea1, eb0, eb1;
        input [8:0] ec00, ec01, ec10, ec11;
        begin
            @(negedge clk);
            enable = 1;

            #1;
            if (a_top !== ea0 || a_bottom !== ea1 ||
                b_left !== eb0 || b_right !== eb1) begin

                $display("FAIL: feeder inputs incorrect");
                $display("got      A=(%0d,%0d) B=(%0d,%0d)",
                         a_top, a_bottom, b_left, b_right);
                $display("expected A=(%0d,%0d) B=(%0d,%0d)",
                         ea0, ea1, eb0, eb1);
                $stop;
            end

            @(posedge clk);
            #1;

            if (c00 !== ec00 || c01 !== ec01 ||
                c10 !== ec10 || c11 !== ec11) begin

                $display("FAIL: array results incorrect");
                $display("got      [%0d %0d; %0d %0d]",
                         c00, c01, c10, c11);
                $display("expected [%0d %0d; %0d %0d]",
                         ec00, ec01, ec10, ec11);
                $stop;
            end
        end
    endtask

    initial begin

        // reset both modules
        @(posedge clk);
        #1;
        reset = 0;

        // start the feeding sequence
        @(negedge clk);
        start = 1;

        @(posedge clk);
        #1;
        start = 0;

        // check each computation cycle
        check_step(1, 0, 5, 0,  5, 0, 0, 0);
        check_step(2, 3, 7, 6, 19, 6, 15, 0);
        check_step(0, 4, 0, 8, 19, 22, 43, 18);
        check_step(0, 0, 0, 0, 19, 22, 43, 50);

        // pause and verify nothing changes
        @(negedge clk);
        enable = 0;

        repeat (3) @(posedge clk);
        #1;

        if (c00 !== 19 || c01 !== 22 ||
            c10 !== 43 || c11 !== 50) begin
            $display("FAIL: array changed while disabled");
            $stop;
        end

        $display("PASS: feeder timing and 2x2 multiplication");
        $finish;

    end

endmodule
