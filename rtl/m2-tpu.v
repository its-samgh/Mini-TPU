module tpu_m2(CLOCK_50, LEDR, KEY, HEX1, HEX0);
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

    wire [3:0] a_top, a_m1, a_m2,a_bottom;
    wire [3:0] b_left, b_m1, b_m2, b_right;

    wire [9:0] c00, c01, c02, c03;
	 wire [9:0] c10, c11, c12, c13;
	 wire [9:0] c20, c21, c22, c23;
	 wire [9:0] c30, c31, c32, c33;
    wire overflow;

    reg start_prev;
    reg running;
    reg [3:0] steps;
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

    // supply matrix values to the array
    matrix_4x4_feeder feeder(
        CLOCK_50, reset, start, compute_enable,
        a_top, a_m1, a_m2, a_bottom,
		  b_left, b_m1, b_m2, b_right);

    // sam's 4x4 systolic array
	 systolic_array_4x4 array_inst(
	 	 .clk(CLOCK_50),
		 .reset(array_reset),
		 .enable(compute_enable),
		 .a_left({a_bottom, a_m2, a_m1, a_top}),
		 .b_top({b_right, b_m2, b_m1, b_left}),
		 .c({c33, c32, c31, c30,
			  c23, c22, c21, c20,
			  c13, c12, c11, c10,
			  c03, c02, c01, c00})
	 );

    // display the number of computation cycles
    hex_readout display(
        CLOCK_50, array_reset, compute_enable,
        HEX0, HEX1, overflow
    );

    // led0 indicates completion, led9 indicates counter overflow
    assign LEDR = {overflow, 7'b0, (steps >= 4'd7), (steps == 4'd10)};
endmodule


module matrix_4x4_feeder(clock, reset, start, step_enable, 
									a_top, a_m1, a_m2, a_bottom, 
									b_left, b_m1, b_m2, b_right);

    input clock, reset, start, step_enable;

    output reg [3:0] a_top, a_m1, a_m2, a_bottom;
    output reg [3:0] b_left, b_m1, b_m2, b_right;

    reg [2:0] cycle_count;
    reg feeding;

    // advance the feeder with the array
    always @(posedge clock) begin
        if (reset) begin
            cycle_count <= 3'd0;
            feeding <= 1'b0;
        end
        else if (start) begin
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

    // select the inputs for each computation cycle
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
					     a_top = 4'd1;
						  a_m1 = 4'd0;
						  a_m2 = 4'd0;
						  a_bottom = 4'd0;
						  b_left = 4'd5;
						  b_m1 = 4'd0;
						  b_m2 = 4'd0;
						  b_right = 4'd0;
                end

                3'd1: begin
					     a_top = 4'd1;
						  a_m1 = 4'd2;
						  a_m2 = 4'd0;
						  a_bottom = 4'd0;
						  b_left = 4'd6;
						  b_m1 = 4'd5;
						  b_m2 = 4'd0;
						  b_right = 4'd0;
                end

                3'd2: begin
					     a_top = 4'd1;
						  a_m1 = 4'd2;
						  a_m2 = 4'd3;
						  a_bottom = 4'd0;
						  b_left = 4'd7;
						  b_m1 = 4'd6;
						  b_m2 = 4'd5;
						  b_right = 4'd0;
					 end
					 
                3'd3: begin
					     a_top = 4'd1;
						  a_m1 = 4'd2;
						  a_m2 = 4'd3;
						  a_bottom = 4'd4;
						  b_left = 4'd8;
						  b_m1 = 4'd7;
						  b_m2 = 4'd6;
						  b_right = 4'd5;
					 end
                
					 3'd4: begin
					     a_top = 4'd0;
						  a_m1 = 4'd2;
						  a_m2 = 4'd3;
						  a_bottom = 4'd4;
						  b_left = 4'd0;
						  b_m1 = 4'd8;
						  b_m2 = 4'd7;
						  b_right = 4'd6;
					 end
                
					 3'd5: begin
					     a_top = 4'd0;
						  a_m1 = 4'd0;
						  a_m2 = 4'd3;
						  a_bottom = 4'd4;
						  b_left = 4'd0;
						  b_m1 = 4'd0;
						  b_m2 = 4'd8;
						  b_right = 4'd7;
					 end
					 
                3'd6: begin
					     a_top = 4'd0;
						  a_m1 = 4'd0;
						  a_m2 = 4'd0;
						  a_bottom = 4'd4;
						  b_left = 4'd0;
						  b_m1 = 4'd0;
						  b_m2 = 4'd0;
						  b_right = 4'd8;
					 end
					
                3'd7: begin // Redundant case as feeding blocks execution
					     a_top = 4'd0;
						  a_m1 = 4'd0;
						  a_m2 = 4'd0;
						  a_bottom = 4'd0;
						  b_left = 4'd0;
						  b_m1 = 4'd0;
						  b_m2 = 4'd0;
						  b_right = 4'd0;
					end
					
                default: begin
                    a_top = 4'd0;
						  a_m1 = 4'd0;
						  a_m2 = 4'd0;
						  a_bottom = 4'd0;
						  b_left = 4'd0;
						  b_m1 = 4'd0;
						  b_m2 = 4'd0;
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
