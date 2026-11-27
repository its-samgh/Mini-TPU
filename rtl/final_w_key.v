module tpu_m2 #(
    parameter CLOCK_DIVIDER = 50_000_000
) (
    input wire CLOCK_50,
    input wire PS2_CLK, PS2_DAT,
    output wire [9:0] LEDR,
    input wire [1:0] KEY,
    output wire [6:0] HEX1, HEX0
);

    tpu_m2_core #(.CLOCK_DIVIDER(CLOCK_DIVIDER)) core (
        .CLOCK_50(CLOCK_50),
        .PS2_CLK(PS2_CLK),
        .PS2_DAT(PS2_DAT),
        .KEY(KEY),
        .LEDR(LEDR),
        .HEX0(HEX0),
        .HEX1(HEX1),
        .steps(),
        .sums(),
        .matrix_A(),
        .matrix_B(),
        .cell_index(),
        .matrices_ready(),
        .keyboard_value(),
        .input_valid(),
        .input_error()
    );

endmodule


module tpu_m2_core #(
    parameter CLOCK_DIVIDER = 50_000_000
) (
    input wire CLOCK_50,
    input wire PS2_CLK, PS2_DAT,
    input wire [1:0] KEY,

    output wire [9:0] LEDR,
    output wire [6:0] HEX1, HEX0,

    output reg [3:0] steps,
    output wire [159:0] sums,

    // Matrix information for VGA
    output wire [63:0] matrix_A, matrix_B,
    output wire [5:0] cell_index,
    output wire matrices_ready,

    // Keyboard information for VGA
    output wire [3:0] keyboard_value,
    output wire input_valid,
    output wire input_error
);

    wire [15:0] a_left, b_top;
    wire overflow;
    wire value_ready;

    reg start_prev;
    reg running;
    reg [25:0] divider_count;

    wire reset = ~KEY[0];

    // Only allow computation when both matrices are filled
    wire start = ~KEY[1] & start_prev
                 & matrices_ready & ~running;

    wire array_reset = reset | start;

    wire step_enable = (divider_count == CLOCK_DIVIDER - 1);
    wire compute_enable = running && step_enable;


    // Detect when the start button is pressed
    always @(posedge CLOCK_50) begin
        if (reset)
            start_prev <= 1'b1;
        else
            start_prev <= KEY[1];
    end


    // Divide the 50 MHz clock into computation steps
    always @(posedge CLOCK_50) begin
        if (reset || start)
            divider_count <= 26'd0;

        else if (running) begin
            if (step_enable)
                divider_count <= 26'd0;
            else
                divider_count <= divider_count + 1'b1;
        end

        else
            divider_count <= 26'd0;
    end


    // Track how many computation steps have completed
    always @(posedge CLOCK_50) begin
        if (reset) begin
            running <= 1'b0;
            steps <= 4'd0;
        end

        else if (start) begin
            running <= 1'b1;
            steps <= 4'd0;
        end

        else if (compute_enable) begin
            steps <= steps + 1'b1;

            if (steps == 4'd9)
                running <= 1'b0;
        end
    end


    // Keyboard decoder
    keyboard_decoder keyboard (
        .CLOCK_50(CLOCK_50),
        .reset(reset),
        .PS2_CLK(PS2_CLK),
        .PS2_DAT(PS2_DAT),

        .value(keyboard_value),
        .value_ready(value_ready),
        .input_valid(input_valid),
        .input_error(input_error)
    );


    // Matrix storage and feeder
    matrix_4x4_feeder feeder (
        .clock(CLOCK_50),
        .reset(reset),
        .start(start),
        .step_enable(compute_enable),

        .keyboard_value(keyboard_value),
        .value_ready(value_ready),

        .matrices_ready(matrices_ready),
        .cell_index(cell_index),
        .matrix_A(matrix_A),
        .matrix_B(matrix_B),

        .a_top(a_left[3:0]),
        .a_m1(a_left[7:4]),
        .a_m2(a_left[11:8]),
        .a_bottom(a_left[15:12]),

        .b_left(b_top[3:0]),
        .b_m1(b_top[7:4]),
        .b_m2(b_top[11:8]),
        .b_right(b_top[15:12])
    );


    // Systolic array
    systolic_array_4x4 array_inst (
        .clk(CLOCK_50),
        .reset(array_reset),
        .enable(compute_enable),
        .a_left(a_left),
        .b_top(b_top),
        .c(sums)
    );


    // HEX computation counter
    hex_readout display (
        CLOCK_50,
        array_reset,
        compute_enable,
        HEX0,
        HEX1,
        overflow
    );


    // Status LEDs
    assign LEDR = {
        overflow,
        input_error,
        input_valid,
        running,
        3'b000,
        matrices_ready,
        (steps >= 4'd7),
        (steps == 4'd10)
    };

endmodule

module matrix_4x4_feeder(clock, reset, start, step_enable,
                        keyboard_value, value_ready,
                        matrices_ready, cell_index,
                        matrix_A, matrix_B,
                        a_top, a_m1, a_m2, a_bottom,
                        b_left, b_m1, b_m2, b_right);

    input clock, reset, start, step_enable;

    input [3:0] keyboard_value;
    input value_ready;

    output matrices_ready;
    output reg [5:0] cell_index;

    output [63:0] matrix_A, matrix_B;

    output reg [3:0] a_top, a_m1, a_m2, a_bottom;
    output reg [3:0] b_left, b_m1, b_m2, b_right;

    reg [3:0] A [0:15];
    reg [3:0] B [0:15];

    reg [2:0] cycle_count;
    reg feeding;

    integer i;

    assign matrices_ready = (cell_index == 6'd32);

    // Store keyboard inputs into matrices A and B
    always @(posedge clock) begin
        if (reset) begin
            cell_index <= 6'd0;

            for (i = 0; i < 16; i = i + 1) begin
                A[i] <= 4'd0;
                B[i] <= 4'd0;
            end
        end
        else if (value_ready && !matrices_ready && keyboard_value <= 4'd9) begin
            if (cell_index < 6'd16)
                A[cell_index[3:0]] <= keyboard_value;
            else
                B[cell_index[3:0]] <= keyboard_value;

            cell_index <= cell_index + 1'b1;
        end
    end

    // Advance the feeder with the array
    always @(posedge clock) begin
        if (reset) begin
            cycle_count <= 3'd0;
            feeding <= 1'b0;
        end
        else if (start && matrices_ready) begin
            cycle_count <= 3'd0;
            feeding <= 1'b1;
        end
        else if (step_enable && feeding) begin
            if (cycle_count == 3'd6) begin
                cycle_count <= 3'd7;
                feeding <= 1'b0;
            end
            else begin
                cycle_count <= cycle_count + 1'b1;
            end
        end
    end

    // Select the inputs for each computation cycle
    always @(*) begin
        a_top = 4'd0;
        a_m1 = 4'd0;
        a_m2 = 4'd0;
        a_bottom = 4'd0;

        b_left = 4'd0;
        b_m1 = 4'd0;
        b_m2 = 4'd0;
        b_right = 4'd0;

        if (feeding) begin
            case (cycle_count)

                3'd0: begin
                    a_top = A[0];
                    b_left = B[0];
                end

                3'd1: begin
                    a_top = A[1];
                    a_m1 = A[4];

                    b_left = B[4];
                    b_m1 = B[1];
                end

                3'd2: begin
                    a_top = A[2];
                    a_m1 = A[5];
                    a_m2 = A[8];

                    b_left = B[8];
                    b_m1 = B[5];
                    b_m2 = B[2];
                end

                3'd3: begin
                    a_top = A[3];
                    a_m1 = A[6];
                    a_m2 = A[9];
                    a_bottom = A[12];

                    b_left = B[12];
                    b_m1 = B[9];
                    b_m2 = B[6];
                    b_right = B[3];
                end

                3'd4: begin
                    a_m1 = A[7];
                    a_m2 = A[10];
                    a_bottom = A[13];

                    b_m1 = B[13];
                    b_m2 = B[10];
                    b_right = B[7];
                end

                3'd5: begin
                    a_m2 = A[11];
                    a_bottom = A[14];

                    b_m2 = B[14];
                    b_right = B[11];
                end

                3'd6: begin
                    a_bottom = A[15];
                    b_right = B[15];
                end

                default: begin
                    // Outputs remain zero
                end

            endcase
        end
    end

    // Make stored matrices accessible to VGA
    genvar j;

    generate
        for (j = 0; j < 16; j = j + 1) begin : pack_matrices
            assign matrix_A[4*j +: 4] = A[j];
            assign matrix_B[4*j +: 4] = B[j];
        end
    endgenerate

endmodule

module hex_readout(clock, reset, enable, HEX0, HEX1, LEDR9);

    input clock, reset, enable;
    output [6:0] HEX0, HEX1;
    output reg LEDR9;

    reg [7:0] cycle_count;

    // count in bcd so each hex display gets one decimal digit
    always @(posedge clock) begin
        if (reset) begin
            cycle_count <= 8'h00;
            LEDR9 <= 1'b0;
        end
        else if (enable) begin
            if (cycle_count == 8'h99) begin
                cycle_count <= 8'h99;
                LEDR9 <= 1'b1;
            end
            else if (cycle_count[3:0] == 4'd9) begin
                cycle_count[3:0] <= 4'd0;
                cycle_count[7:4] <= cycle_count[7:4] + 1'b1;
            end
            else begin
                cycle_count[3:0] <= cycle_count[3:0] + 1'b1;
            end
        end
    end

    seg7 ones_display(cycle_count[3:0], HEX0);
    seg7 tens_display(cycle_count[7:4], HEX1);

endmodule

module seg7(in, out);

    input [3:0] in;
    output reg [6:0] out;

    // active low seven segment decoder
    always @(*) begin
        case (in)
            4'd0: out = 7'b1000000;
            4'd1: out = 7'b1111001;
            4'd2: out = 7'b0100100;
            4'd3: out = 7'b0110000;
            4'd4: out = 7'b0011001;
            4'd5: out = 7'b0010010;
            4'd6: out = 7'b0000010;
            4'd7: out = 7'b1111000;
            4'd8: out = 7'b0000000;
            4'd9: out = 7'b0010000;

            default: out = 7'b1111111;
        endcase
    end

endmodule
