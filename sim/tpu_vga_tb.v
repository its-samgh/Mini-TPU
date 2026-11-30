`timescale 1ns / 1ps

module tpu_vga_tb;
    localparam BASE = 80, DEBOUNCE = 5;
    reg clock = 0, ps2_clock = 1, ps2_data = 1;
    reg [2:0] keys = 3'b110;
    reg [3:0] switches = 4'b0000;
    integer matrix_size = 4;
    wire [6:0] hex0, hex1, hex2, hex3;
    wire [9:0] leds;
    integer entries [0:31];
    reg [7:0] digit_codes [0:9];
    integer idx, step;
    reg [63:0] loaded_a, loaded_b;

    always #10 clock = !clock;

    tpu_vga #(.CLOCK_DIVIDER(BASE), .KEY2_DEBOUNCE_CYCLES(DEBOUNCE)) dut (
        .CLOCK_50(clock), .PS2_CLK(ps2_clock), .PS2_DAT(ps2_data),
        .KEY(keys), .SW(switches), .HEX0(hex0), .HEX1(hex1), .HEX2(hex2), .HEX3(hex3), .LEDR(leds)
    );

    task automatic hold_step(input integer expected, input integer board_cycles);
        begin
            repeat (board_cycles) begin
                @(negedge clock);
                if (dut.sequential_steps !== expected[6:0])
                    $fatal(1, "Unexpected step during hold. Wanted %0d, got %0d",
                           expected, dut.sequential_steps);
            end
            check_step(expected);
        end
    endtask

    task automatic automatic_step(input integer expected, input integer period);
        begin
            hold_step(expected - 1, period - 1);
            @(negedge clock);
            check_step(expected);
        end
    endtask

    task automatic set_mode(input [1:0] mode, input integer expected);
        begin
            switches[1:0] = mode;
            hold_step(expected, 3);
        end
    endtask

    task automatic manual_press(input integer expected);
        begin
            keys[2] = 0;
            hold_step(expected - 1, DEBOUNCE + 2);
            @(negedge clock);
            check_step(expected);
            hold_step(expected, 2 * BASE);
            keys[2] = 1;
            hold_step(expected, DEBOUNCE + 3);
        end
    endtask

    task automatic check_pixel(input integer x, y, input [2:0] expected);
        begin
            while (dut.x !== x[7:0] || dut.y !== y[6:0])
                @(negedge clock);
            if (dut.color !== expected)
                $fatal(1, "Wrong pixel at %0d,%0d. Wanted %0d, got %0d", x, y, expected, dut.color);
        end
    endtask

    initial begin
        digit_codes[0] = 8'h45; digit_codes[1] = 8'h16; digit_codes[2] = 8'h1E;
        digit_codes[3] = 8'h26; digit_codes[4] = 8'h25; digit_codes[5] = 8'h2E;
        digit_codes[6] = 8'h36; digit_codes[7] = 8'h3D; digit_codes[8] = 8'h3E;
        digit_codes[9] = 8'h46;
        for (idx = 0; idx < 32; idx = idx + 1)
            entries[idx] = (idx < 16) ? ((idx*7 + 2) % 10) : ((idx*3 + 1) % 10);

        repeat (4) @(negedge clock);
        keys[0] = 1;
        start_run();
        hold_step(0, BASE);
        if (leds[2] !== 1'b0 || leds[6] !== 1'b0)
            $fatal(1, "The run should wait for both matrices");
        check_pixel(9, 41, 3'b010);
        check_pixel(10, 42, 3'b010);
        check_pixel(18, 42, 3'b000);
        check_pixel(96, 44, 3'b111);
        check_pixel(96, 88, 3'b111);

        send_frame(8'hF0, 0);
        send_frame(digit_codes[1], 1);
        if (dut.input_valid !== 1'b0 || dut.input_cell_index !== 0 || leds[8] !== 1'b1)
            $fatal(1, "Bad parity was accepted or failed to set the error indicator");
        check_pixel(9, 41, 3'b100);

        press(digit_codes[1]);
        if (dut.keyboard_value !== 1 || dut.input_valid !== 1 || leds[8] !== 1'b0)
            $fatal(1, "Valid digit failed to recover from the bad frame");
        press(8'h66);
        press(8'h5A);
        if (dut.input_valid !== 1'b0 || dut.input_cell_index !== 0)
            $fatal(1, "Backspace did not cancel the pending input");

        ps2_bit(0);
        repeat (100010) @(negedge clock);
        if (leds[8] !== 1'b1 || dut.input_cell_index !== 0)
            $fatal(1, "Timed-out frame did not set the error indicator");

        for (idx = 0; idx < 32; idx = idx + 1) begin
            if (idx == 16) begin
                check_pixel(49, 41, 3'b010);
                start_run();
                hold_step(0, BASE);
                if (leds[2] !== 1'b0 || leds[6] !== 1'b0)
                    $fatal(1, "The run started with only A loaded");
            end
            press(digit_codes[entries[idx]]);
            if (dut.input_valid !== 1'b1 || dut.keyboard_value !== entries[idx][3:0] || leds[8] !== 0)
                $fatal(1, "Pending numeric input incorrect");
            if (idx == 0)
                check_pixel(10, 42, 3'b111);
            press(8'h5A);
            if (dut.input_cell_index !== idx + 1)
                $fatal(1, "Enter failed to save cell %0d", idx);
            if (idx == 0) begin
                check_pixel(10, 42, 3'b011);
                check_pixel(17, 41, 3'b010);
            end
        end

        if (leds[2] !== 1'b1 || dut.matrices_ready !== 1'b1)
            $fatal(1, "Load did not complete after 32 entries");
        for (idx = 0; idx < 16; idx = idx + 1) begin
            if (dut.matrix_a[4*idx +: 4] !== entries[idx][3:0] ||
                dut.matrix_b[4*idx +: 4] !== entries[16+idx][3:0])
                $fatal(1, "Packed inputs differ from typed values");
        end
        check_pixel(49, 41, 3'b000);
        check_pixel(50, 42, 3'b101);
        loaded_a = dut.matrix_a;
        loaded_b = dut.matrix_b;
        press(digit_codes[9]);
        press(8'h5A);
        if (dut.matrix_a !== loaded_a || dut.matrix_b !== loaded_b || dut.input_cell_index !== 6'd32)
            $fatal(1, "Extra input changed the loaded matrices");

        start_run();
        hold_step(0, BASE);
        manual_press(1);
        manual_press(2);
        set_mode(2'b01, 2);
        automatic_step(3, BASE);
        set_mode(2'b10, 3);
        automatic_step(4, BASE / 4);
        set_mode(2'b11, 4);
        for (step = 5; step <= 64; step = step + 1)
            automatic_step(step, BASE / 8);
        hold_step(64, BASE);
        if (dut.sums !== dut.sequential_sums || leds[6] !== 1'b0)
            $fatal(1, "Final results differ or the comparison did not stop");
        check_pixel(100, 42, 3'b010);
        check_pixel(100, 86, 3'b010);

        set_mode(2'b00, 64);
        start_run();
        hold_step(0, BASE);
        if (dut.matrix_a !== loaded_a || dut.matrix_b !== loaded_b || leds[6] !== 1'b1)
            $fatal(1, "Restart failed to keep the matrices");
        keys[0] = 0;
        hold_step(0, 3);
        if (dut.matrix_a !== 0 || dut.matrix_b !== 0 || dut.input_cell_index !== 0 || leds[2] !== 0)
            $fatal(1, "Reset did not clear the matrices and cursor");

        keys[0] = 1;
        press(digit_codes[4]);
        press(8'h5A);
        if (dut.matrix_a !== 4 || dut.input_cell_index !== 1)
            $fatal(1, "Reset did not unlock keyboard entry");
        check_size(2'b01, 2);
        check_size(2'b10, 3);
        check_size(2'b11, 4);
        $display("PASS: keyboard entry and errors, all sizes and speeds, per-step TPU/sequential sums, HEX, resized grids and completion colors, size locking, restart and reset");
        $finish;
    end

    initial begin
        #100000000;
        $fatal(1, "Keyboard comparison timed out");
    end
    task automatic ps2_bit(input bit data);
        begin
            ps2_data = data;
            #120;
            ps2_clock = 0;
            #300;
            ps2_clock = 1;
            #300;
        end
    endtask

    task automatic send_frame(input [7:0] payload, input bit bad_parity);
        integer bit_index;
        begin
            ps2_bit(0);
            for (bit_index = 0; bit_index < 8; bit_index = bit_index + 1)
                ps2_bit(payload[bit_index]);
            ps2_bit((!(^payload)) ^ bad_parity);
            ps2_bit(1);
            repeat (6) @(negedge clock);
        end
    endtask

    task automatic press(input [7:0] code);
        begin
            send_frame(code, 0);
            send_frame(8'hF0, 0);
            send_frame(code, 0);
        end
    endtask

    task automatic start_run;
        begin
            keys[1] = 0;
            @(negedge clock);
            keys[1] = 1;
        end
    endtask

    function automatic [6:0] seg(input integer digit);
        case (digit)
            0: seg = 7'b1000000;
            1: seg = 7'b1111001;
            2: seg = 7'b0100100;
            3: seg = 7'b0110000;
            4: seg = 7'b0011001;
            5: seg = 7'b0010010;
            6: seg = 7'b0000010;
            7: seg = 7'b1111000;
            8: seg = 7'b0000000;
            9: seg = 7'b0010000;
        endcase
    endfunction

    task automatic check_step(input integer step_number);
        integer row, col, k, tpu_steps, tpu_expected, seq_expected;
        begin
            tpu_steps = step_number < 3*matrix_size-2 ? step_number : 3*matrix_size-2;
            if (dut.steps !== tpu_steps[3:0] || dut.sequential_steps !== step_number[6:0])
                $fatal(1, "Wrong step count at shared step %0d", step_number);
            for (row = 0; row < 4; row = row + 1) begin
                for (col = 0; col < 4; col = col + 1) begin
                    tpu_expected = 0;
                    seq_expected = 0;
                    if (row < matrix_size && col < matrix_size) begin
                        for (k = 0; k < matrix_size; k = k + 1) begin
                            if (step_number >= row + col + k + 1)
                                tpu_expected = tpu_expected + entries[matrix_size*row+k] *
                                               entries[matrix_size*matrix_size+matrix_size*k+col];
                            if (step_number >= matrix_size * (matrix_size * row + col) + k + 1)
                                seq_expected = seq_expected + entries[matrix_size*row+k] *
                                               entries[matrix_size*matrix_size+matrix_size*k+col];
                        end
                    end
                    if (dut.sums[10*(4*row + col) +: 10] !== tpu_expected[9:0] ||
                        dut.sequential_sums[10*(4*row + col) +: 10] !== seq_expected[9:0])
                        $fatal(1, "Wrong sum at step %0d in C[%0d][%0d]", step_number, row, col);
                end
            end
            if (hex0 !== seg(tpu_steps % 10) || hex1 !== seg(tpu_steps / 10) ||
                hex2 !== seg(step_number % 10) || hex3 !== seg(step_number / 10) ||
                leds[0] !== (tpu_steps == 3*matrix_size-2) ||
                leds[1] !== (tpu_steps >= 2*matrix_size-1))
                $fatal(1, "Wrong HEX or LED output at step %0d", step_number);
        end
    endtask

    task automatic check_size(input [1:0] size_code, input integer n);
        integer entry, row, col, value_a, value_b, current_step, total;
        reg [63:0] saved_a, saved_b;
        begin
            @(negedge clock);
            keys = 3'b110;
            switches = {size_code, 2'b00};
            matrix_size = n;
            repeat (6) @(negedge clock);
            keys[0] = 1;
            repeat (6) @(negedge clock);
            if (dut.matrix_size !== n || dut.input_cell_index !== 0 || leds[2] !== 0)
                $fatal(1, "Reset did not prepare size %0d", n);
            check_size_grid(n);
            start_run();
            hold_step(0, BASE);
            if (leds[6] !== 0)
                $fatal(1, "Size %0d started before input was ready", n);

            // Size can change before typing the first digit.
            switches[3:2] = (size_code == 2'b01) ? 2'b10 : 2'b01;
            repeat (4) @(negedge clock);
            if (dut.matrix_size === n)
                $fatal(1, "Size preview did not respond before entry");
            switches[3:2] = size_code;
            repeat (4) @(negedge clock);

            for (entry = 0; entry < 2*n*n; entry = entry + 1) begin
                entries[entry] = n == 2 ? 9 :
                                 (entry < n*n ? (entry*7+2)%10 : (entry*3+1)%10);
                press(digit_codes[entries[entry]]);
                if (entry == 0) begin
                    // Lock on the pending digit, before its Enter is received.
                    switches[3:2] = size_code == 2'b01 ? 2'b10 : 2'b01;
                    repeat (4) @(negedge clock);
                    if (dut.matrix_size !== n || dut.size_locked !== 1)
                        $fatal(1, "Size changed while typing the first entry");
                end
                press(8'h5A);
                if (dut.input_cell_index !== entry+1 ||
                    dut.matrices_ready !== (entry+1 == 2*n*n))
                    $fatal(1, "Size %0d incorrect ready/cursor after entry %0d", n, entry);
                if (entry == n-1)
                    check_pixel(9, 49, 3'b010); // Wrap to the next active row.
                if (entry == n*n-1) begin
                    check_pixel(49, 41, 3'b010); // Continue with B.
                    start_run();
                    hold_step(0, BASE);
                    if (leds[6] !== 0)
                        $fatal(1, "Size %0d started with only A entered", n);
                end
            end
            for (row = 0; row < 4; row = row+1) begin
                for (col = 0; col < 4; col = col+1) begin
                    value_a = (row < n && col < n) ? entries[n*row+col] : 0;
                    value_b = (row < n && col < n) ? entries[n*n+n*row+col] : 0;
                    if (dut.matrix_a[4*(4*row+col) +: 4] !== value_a[3:0] ||
                        dut.matrix_b[4*(4*row+col) +: 4] !== value_b[3:0])
                        $fatal(1, "Wrong keyboard storage/padding for size %0d [%0d][%0d]", n, row, col);
                end
            end
            saved_a = dut.matrix_a;
            saved_b = dut.matrix_b;
            press(digit_codes[8]);
            press(8'h5A);
            if (dut.matrix_a !== saved_a || dut.matrix_b !== saved_b || dut.matrix_size !== n)
                $fatal(1, "Extra input or size switch changed loaded size %0d", n);

            start_run();
            hold_step(0, BASE);
            // Check KEY2 bounce and holding without extra computation steps.
            keys[2] = 0;
            hold_step(0, 1);
            keys[2] = 1;
            hold_step(0, DEBOUNCE+3);
            for (current_step = 1; current_step <= n; current_step = current_step+1) begin
                manual_press(current_step);
                if (n < 4 && (current_step == 1 || current_step == n)) begin
                    // The chosen matrices give C00 = 81->162 or 16->115.
                    check_pixel(101, 42, current_step == n ? 3'b010 : 3'b110);
                    check_pixel(101, 86, current_step == n ? 3'b010 : 3'b110);
                end
            end
            set_mode(2'b01, n);
            automatic_step(n+1, BASE);
            set_mode(2'b10, n+1);
            automatic_step(n+2, BASE/4);
            set_mode(2'b11, n+2);
            total = n*n*n;
            for (current_step = n+3; current_step <= total; current_step = current_step+1)
                automatic_step(current_step, BASE/8);
            hold_step(total, BASE);
            if (dut.sums !== dut.sequential_sums || leds[6] !== 0 || dut.matrix_size !== n)
                $fatal(1, "Size %0d final results, stop or size lock failed", n);
            check_size_grid(n);

            set_mode(2'b00, total);
            start_run();
            hold_step(0, BASE);
            manual_press(1);
            start_run(); // Restart with operands in flight.
            hold_step(0, BASE);
            for (current_step = 1; current_step <= total; current_step = current_step+1)
                manual_press(current_step);
            hold_step(total, BASE);
            if (dut.matrix_a !== saved_a || dut.matrix_b !== saved_b || dut.sums !== dut.sequential_sums)
                $fatal(1, "Size %0d restart did not preserve inputs or results", n);
            keys[0] = 0;
            hold_step(0, 4);
            if (dut.matrix_a !== 0 || dut.matrix_b !== 0 || dut.size_locked !== 0)
                $fatal(1, "Size %0d reset did not clear input and unlock size", n);
        end
    endtask

    task automatic check_size_grid(input integer n);
        begin
            check_pixel(8+8*n, 40+8*n, 3'b001);
            check_pixel(48+8*n, 40+8*n, 3'b001);
            check_pixel(88+16*n, 40+8*n, 3'b001);
            check_pixel(88+16*n, 84+8*n, 3'b001);
            if (n < 4) begin
                check_pixel(40, 72, 3'b000);
                check_pixel(80, 72, 3'b000);
                check_pixel(152, 72, 3'b000);
                check_pixel(152, 116, 3'b000);
            end
        end
    endtask

endmodule
