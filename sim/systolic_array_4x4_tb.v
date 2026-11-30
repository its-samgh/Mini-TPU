`timescale 1ns / 1ps

module systolic_array_4x4_tb;
    reg clk = 0;
    reg reset = 1, start = 0, step_enable = 0;
    reg [15:0] a_left = 0, b_top = 0;
    wire compute_enable, done, running;
    wire [3:0] cycles;
    wire [159:0] c;

    reg [3:0] a [0:3][0:3];
    reg [3:0] b [0:3][0:3];
    integer row, col, step;

    cycle_counter counter (
        .clk(clk), .reset(reset), .start(start), .step_enable(step_enable),
        .matrix_size(3'd4),
        .compute_enable(compute_enable), .done(done), .running(running),
        .cycles(cycles)
    );

    systolic_array_4x4 dut (
        .clk(clk), .reset(reset | start), .enable(compute_enable),
        .a_left(a_left), .b_top(b_top), .c(c)
    );

    always #5 clk = ~clk;

    task tick;
        input next_reset, next_start, next_step_enable;
        integer lane, k;
        begin
            @(negedge clk);
            reset = next_reset;
            start = next_start;
            step_enable = next_step_enable;

            // Model the feeder using the count before the MACs advance.
            a_left = 0;
            b_top = 0;
            for (lane = 0; lane < 4; lane = lane + 1) begin
                k = cycles - lane;
                if (k >= 0 && k < 4) begin
                    a_left[4*lane +: 4] = a[lane][k];
                    b_top[4*lane +: 4] = b[k][lane];
                end
            end

            @(posedge clk);
            #1;
        end
    endtask

    task check_state;
        input [3:0] expected_cycles;
        input expected_running;
        integer r, j, k;
        reg [9:0] expected_sum;
        begin
            if (cycles !== expected_cycles || running !== expected_running ||
                done !== (expected_cycles == 4'd10) ||
                compute_enable !== (expected_running && step_enable && !reset && !start))
                $fatal(1, "At %0t: cycles=%0d running=%b done=%b enable=%b, expected cycles=%0d running=%b",
                       $time, cycles, running, done, compute_enable, expected_cycles, expected_running);

            for (r = 0; r < 4; r = r + 1) begin
                for (j = 0; j < 4; j = j + 1) begin
                    expected_sum = 0;
                    for (k = 0; k < 4; k = k + 1) begin
                        if (expected_cycles >= k + r + j + 1)
                            expected_sum = expected_sum + a[r][k] * b[k][j];
                    end
                    if (c[10*(4*r + j) +: 10] !== expected_sum)
                        $fatal(1, "After %0d steps, C[%0d][%0d]=%0d, expected %0d",
                               cycles, r, j, c[10*(4*r + j) +: 10], expected_sum);
                end
            end
        end
    endtask

    initial begin
        // Use different row and column patterns to catch swapped lanes.
        for (row = 0; row < 4; row = row + 1) begin
            for (col = 0; col < 4; col = col + 1) begin
                a[row][col] = 4*row + col;
                b[row][col] = (row == col) ? 4'd1 : 4'd0;
            end
            b[row][(row + 1) % 4] = row + 2;
        end

        tick(1, 1, 1); check_state(0, 0);
        tick(0, 0, 1); check_state(0, 0);
        tick(0, 1, 1); check_state(0, 1);
        tick(0, 0, 1); check_state(1, 1);
        tick(0, 0, 1); check_state(2, 1);
        tick(0, 1, 1); check_state(0, 1); // Restart with operands in flight.

        for (step = 1; step <= 10; step = step + 1) begin
            tick(0, 0, 1);
            check_state(step[3:0], step < 10);
            if (step == 4) begin
                repeat (2) begin
                    tick(0, 0, 0);
                    check_state(4, 1);
                end
            end
        end
        tick(0, 0, 1); check_state(10, 0);

        for (row = 0; row < 4; row = row + 1) begin
            for (col = 0; col < 4; col = col + 1) begin
                a[row][col] = 4'd15;
                b[row][col] = 4'd15;
            end
        end

        tick(0, 1, 1); check_state(0, 1);
        for (step = 1; step <= 10; step = step + 1) begin
            tick(0, 0, 1);
            check_state(step[3:0], step < 10);
        end
        $display("PASS: 4x4 multiplication, 900 maximum sum, pause, restart, and 10-step completion");
        $finish;
    end
endmodule
