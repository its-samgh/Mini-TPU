module tpu_m2 #(
    parameter CLOCK_DIVIDER = 50_000_000
) (
    input wire CLOCK_50,
    output wire [9:0] LEDR,
    input wire [1:0] KEY,
    output wire [6:0] HEX1, HEX0
);
    // The standalone Milestone 2 top uses its original matrix pair.
    localparam [63:0] MATRIX_A = 64'h4444_3333_2222_1111;
    localparam [63:0] MATRIX_B = 64'h8888_7777_6666_5555;

    tpu_m2_core #(.CLOCK_DIVIDER(CLOCK_DIVIDER)) core (
        .CLOCK_50(CLOCK_50), .KEY(KEY), .LEDR(LEDR), .HEX0(HEX0), .HEX1(HEX1),
        .matrix_a(MATRIX_A), .matrix_b(MATRIX_B), .matrix_size(3'd4), .inputs_ready(1'b1),
        .speed_mode(2'b01), .manual_step(1'b0),
        .continue_stepping(1'b0), .start(), .step_enable(),
        .steps(), .sums()
    );
endmodule

// The Milestone 2 computation shares its inputs, results and timing with VGA.
module tpu_m2_core #(
    parameter CLOCK_DIVIDER = 50_000_000
) (
    input wire CLOCK_50,
    input wire [1:0] KEY,
    input wire [63:0] matrix_a, matrix_b,
    input wire [2:0] matrix_size,
    input wire inputs_ready,
    input wire [1:0] speed_mode,
    input wire manual_step,
    input wire continue_stepping,
    output wire [9:0] LEDR,
    output wire [6:0] HEX1, HEX0,
    output wire start, step_enable,
    output reg [3:0] steps,
    output wire [159:0] sums
);
    wire [15:0] a_left, b_top;
    wire overflow;
    wire [3:0] total_cycles = (matrix_size == 3'd2) ? 4'd4 :
                              (matrix_size == 3'd3) ? 4'd7 : 4'd10;
    wire [3:0] feed_cycles = {matrix_size, 1'b0} - 4'd1;

    reg start_prev;
    reg running;

    wire reset = ~KEY[0];
    assign start = ~KEY[1] & start_prev & inputs_ready;
    wire array_reset = reset | start;

    localparam DIVIDER_BITS = (CLOCK_DIVIDER > 1) ? $clog2(CLOCK_DIVIDER) : 1;
    localparam [DIVIDER_BITS-1:0] ONE_HZ_LIMIT = CLOCK_DIVIDER - 1;
    localparam [DIVIDER_BITS-1:0] FOUR_HZ_LIMIT = (CLOCK_DIVIDER < 4) ? 0 : CLOCK_DIVIDER / 4 - 1;
    localparam [DIVIDER_BITS-1:0] EIGHT_HZ_LIMIT = (CLOCK_DIVIDER < 8) ? 0 : CLOCK_DIVIDER / 8 - 1;
    reg [DIVIDER_BITS-1:0] divider_count;
    reg [1:0] previous_speed;

    wire pacing = running || continue_stepping;
    wire speed_changed = speed_mode != previous_speed;
    wire manual_mode = (speed_mode == 2'b00);
    wire [DIVIDER_BITS-1:0] divider_limit = (speed_mode == 2'b11) ? EIGHT_HZ_LIMIT :
                                          (speed_mode == 2'b10) ? FOUR_HZ_LIMIT : ONE_HZ_LIMIT;
    // Both methods take this same step, and the VGA scanner runs independently.
    assign step_enable = pacing && !array_reset && !speed_changed &&
                         (manual_mode ? manual_step : divider_count == divider_limit);
    wire compute_enable = running && step_enable;

    // detect when the start button is pressed
    always @(posedge CLOCK_50) begin
        if (reset)
            start_prev <= 1'b1;
        else
            start_prev <= KEY[1];
    end

    // A mode change discards the old timing interval and leaves the sums alone.
    always @(posedge CLOCK_50) begin
        previous_speed <= speed_mode;
        if (array_reset || !pacing || speed_changed || manual_mode || step_enable)
            divider_count <= 0;
        else
            divider_count <= divider_count + 1'b1;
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

            if (steps == total_cycles - 4'd1)
                running <= 1'b0;
        end
    end

    matrix_4x4_feeder feeder (
        .clock(CLOCK_50), .reset(reset), .start(start), .step_enable(compute_enable),
        .a_top(a_left[3:0]), .a_m1(a_left[7:4]), .a_m2(a_left[11:8]), .a_bottom(a_left[15:12]),
        .b_left(b_top[3:0]), .b_m1(b_top[7:4]), .b_m2(b_top[11:8]), .b_right(b_top[15:12]),
        .matrix_a(matrix_a), .matrix_b(matrix_b), .matrix_size(matrix_size)
    );
    systolic_array_4x4 array_inst (
        .clk(CLOCK_50), .reset(array_reset), .enable(compute_enable),
        .a_left(a_left), .b_top(b_top), .c(sums)
    );
    hex_readout display (
        CLOCK_50, array_reset, compute_enable, HEX0, HEX1, overflow
    );

    // led0 indicates completion, led9 indicates counter overflow
    assign LEDR = {overflow, 7'b0, (steps >= feed_cycles), (steps == total_cycles)};
endmodule

// Dynamic Feeder Code
module matrix_4x4_feeder (
    // Inputs
    input wire clock, reset, start, step_enable,
    input wire [2:0] matrix_size,
    input wire [63:0] matrix_a, matrix_b, // Matrix Storage

    // Outputs
    output wire [3:0] a_top, a_m1, a_m2, a_bottom,
    output wire [3:0] b_left, b_m1, b_m2, b_right
);
    reg [2:0] cycle_count; // Tracks cycles (0-7)
    reg feeding; // Feed values or zeros

    always @(posedge clock) begin
        if (reset) begin // Synchronous Reset stops feeding  and resets cycle count
            cycle_count <= 3'd0;
            feeding <= 1'b0;
        end else if (start) begin  // Initiates cycle count and start feeding
            cycle_count <= 3'd0;
            feeding <= 1'b1;
        end else if (step_enable && feeding) begin // Increments cycle_count
            cycle_count <= cycle_count + 1'b1;
            if (cycle_count == {matrix_size, 1'b0} - 4'd2) // Checks when to stop feeding (2n - 2, show diagram)
                feeding <= 1'b0;
        end
    end

    wire [15:0] a_left, b_top; // 16 bit wires for top and left
    assign {a_bottom, a_m2, a_m1, a_top} = a_left; // 4-bit each
    assign {b_right, b_m2, b_m1, b_left} = b_top;

    genvar lane; // A var that can be copied per loop and change in each instance 
    generate
        for (lane = 0; lane < 4; lane = lane + 1) begin : feed // builds 4 lanes
            localparam [2:0] DELAY = lane; // Sets delay
            wire [2:0] offset = cycle_count - DELAY; // Applies delay
            wire [1:0] k = offset[1:0]; // Checks up to 4 then hits 0 again
            wire valid = feeding &&                 // Is feeding active?
                         DELAY < matrix_size &&     // Is this lane required for given size?
                         cycle_count >= DELAY &&    // Has cycle offset reached 0? 
                         offset < matrix_size;      // Does it have operands remaining to be fed?
            assign a_left[4*lane +: 4] = valid ? matrix_a[16*lane + 4*k +: 4] : 4'd0;
            assign b_top[4*lane +: 4] = valid ? matrix_b[16*k + 4*lane +: 4] : 4'd0;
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
