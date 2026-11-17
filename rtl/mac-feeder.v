
module main(CLOCK_50, KEY, HEX0, HEX1, LEDR);

    input CLOCK_50;
    input [1:0] KEY;

    output [6:0] HEX0, HEX1;
    output [9:0] LEDR;

    // change this value to adjust the computation speed
    parameter CLOCK_DIVIDER = 50_000_000;

    wire reset;
    wire start;
    wire array_reset;
    wire step_enable;
    wire compute_enable;

    wire [3:0] a_top, a_bottom;
    wire [3:0] b_left, b_right;

    wire [8:0] c00, c01, c10, c11;
    wire overflow;

    reg start_prev;
    reg running;
    reg [2:0] steps;
    reg [25:0] divider_count;

    // the board keys are active low
    assign reset = ~KEY[0];
    assign start = ~KEY[1] & start_prev;

    assign array_reset = reset | start;

    // one pulse every second while running
    assign step_enable = (divider_count == CLOCK_DIVIDER - 1);
    assign compute_enable = running && step_enable;

    // detect when the start button is pressed
    always @(posedge CLOCK_50) begin
        if (reset)
            start_prev <= 1'b1;
        else
            start_prev <= KEY[1];
    end

    // divide the 50 mhz clock into computation steps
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

    // track how many computation steps have completed
    always @(posedge CLOCK_50) begin
        if (reset) begin
            running <= 1'b0;
            steps <= 3'd0;
        end
        else if (start) begin
            running <= 1'b1;
            steps <= 3'd0;
        end
        else if (compute_enable) begin
            steps <= steps + 1'b1;

            if (steps == 3'd3)
                running <= 1'b0;
        end
    end

    // supply matrix values to the array
    matrix_feeder feeder(
        CLOCK_50, reset, start, compute_enable,
        a_top, a_bottom, b_left, b_right
    );

    // sam's 2x2 systolic array
    systolic_array_2x2 array_inst(
        .clk(CLOCK_50),
        .reset(array_reset),
        .enable(compute_enable),
        .a_left_0(a_top),
        .a_left_1(a_bottom),
        .b_top_0(b_left),
        .b_top_1(b_right),
        .c00(c00),
        .c01(c01),
        .c10(c10),
        .c11(c11)
    );

    // display the number of computation cycles
    hex_readout display(
        CLOCK_50, array_reset, compute_enable,
        HEX0, HEX1, overflow
    );

    // led0 indicates completion, led9 indicates counter overflow
    assign LEDR = {overflow, 8'b0, (steps == 3'd4)};

endmodule


module matrix_feeder(
    clock, reset, start, step_enable,
    a_top, a_bottom, b_left, b_right
);

    input clock, reset, start, step_enable;

    output reg [3:0] a_top, a_bottom;
    output reg [3:0] b_left, b_right;

    reg [1:0] cycle_count;
    reg feeding;

    // advance the feeder with the array
    always @(posedge clock) begin
        if (reset) begin
            cycle_count <= 2'd0;
            feeding <= 1'b0;
        end
        else if (start) begin
            cycle_count <= 2'd0;
            feeding <= 1'b1;
        end
        else if (step_enable && feeding) begin
            if (cycle_count == 2'd2) begin // If one before feeding
                cycle_count <= 2'd3; // End of feeding
                feeding <= 1'b0; // Turn off input
            end
            else begin
                cycle_count <= cycle_count + 1'b1;
            end
        end
    end

    // select the inputs for each computation cycle
    always @(*) begin
        a_top = 4'd0;
        a_bottom = 4'd0;
        b_left = 4'd0;
        b_right = 4'd0;

        if (feeding) begin // inputs based on feed timing to 2x2 sys-array
            case (cycle_count)
                2'd0: begin 
                    a_top = 4'd1;
                    a_bottom = 4'd0;
                    b_left = 4'd5;
                    b_right = 4'd0;
                end

                2'd1: begin
                    a_top = 4'd2;
                    a_bottom = 4'd3;
                    b_left = 4'd7;
                    b_right = 4'd6;
                end

                2'd2: begin
                    a_top = 4'd0;
                    a_bottom = 4'd4;
                    b_left = 4'd0;
                    b_right = 4'd8;
                end

                default: begin
                    a_top = 4'd0;
                    a_bottom = 4'd0;
                    b_left = 4'd0;
                    b_right = 4'd0;
                end
            endcase
        end
    end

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
