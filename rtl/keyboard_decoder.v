`timescale 1ns / 1ps

// Enter A, then B, in row-major order. Keep both matrices stable once full.
module matrix_keyboard_input (
    input wire clock, reset, PS2_CLK, PS2_DAT,
    input wire [2:0] matrix_size,
    output reg [63:0] matrix_a, matrix_b,
    output reg [5:0] cell_index,
    output wire matrices_ready,
    output wire [3:0] value,
    output wire input_valid, input_error
);
    wire value_ready;
    wire [5:0] cells_per_matrix = matrix_size * matrix_size;
    assign matrices_ready = (cell_index == 2 * cells_per_matrix);
    reg [1:0] entry_row, entry_col;
    reg entering_b;
    wire [3:0] storage_index = {entry_row, entry_col};

    keyboard_decoder decoder (
        .CLOCK_50(clock), .reset(reset), .PS2_CLK(PS2_CLK), .PS2_DAT(PS2_DAT),
        .value(value), .value_ready(value_ready),
        .input_valid(input_valid), .input_error(input_error)
    );

    always @(posedge clock) begin
        if (reset) begin
            matrix_a <= 0;
            matrix_b <= 0;
            cell_index <= 0;
            entry_row <= 0;
            entry_col <= 0;
            entering_b <= 0;
        end else if (value_ready && !matrices_ready) begin
            if (!entering_b)
                matrix_a[4*storage_index +: 4] <= value;
            else
                matrix_b[4*storage_index +: 4] <= value;
            cell_index <= cell_index + 1'b1;
            if ({1'b0, entry_col} == matrix_size - 3'd1) begin
                entry_col <= 0;
                if ({1'b0, entry_row} == matrix_size - 3'd1) begin
                    entry_row <= 0;
                    entering_b <= 1;
                end else
                    entry_row <= entry_row + 1'b1;
            end else
                entry_col <= entry_col + 1'b1;
        end
    end
endmodule

module keyboard_decoder(CLOCK_50, reset, PS2_CLK, PS2_DAT,
                        value, value_ready, input_valid, input_error);
    input CLOCK_50, reset, PS2_CLK, PS2_DAT;
    output reg [3:0] value;
    output reg value_ready, input_valid, input_error;
    wire [7:0] scan_code;
    wire scan_ready, frame_error;
    reg release_code, extended_code;
    reg [11:0] key_held;
    reg [3:0] digit;
    reg is_digit;

    ps2_receiver receiver(CLOCK_50, reset, PS2_CLK, PS2_DAT,
                          scan_code, scan_ready, frame_error);

    always @(*) begin
        is_digit = 1'b1;
        case (scan_code)
            8'h45: digit = 0;
            8'h16: digit = 1;
            8'h1E: digit = 2;
            8'h26: digit = 3;
            8'h25: digit = 4;
            8'h2E: digit = 5;
            8'h36: digit = 6;
            8'h3D: digit = 7;
            8'h3E: digit = 8;
            8'h46: digit = 9;
            default: begin digit = 0; is_digit = 0; end
        endcase
    end

    always @(posedge CLOCK_50) begin
        if (reset) begin
            value <= 0;
            value_ready <= 0;
            input_valid <= 0;
            input_error <= 0;
            release_code <= 0;
            extended_code <= 0;
            key_held <= 0;
        end else begin
            value_ready <= 0;
            if (frame_error) begin
                // Recover from a dropped byte in a multi-byte key sequence.
                release_code <= 0;
                extended_code <= 0;
                key_held <= 0;
                input_error <= 1;
            end else if (scan_ready) begin
                if (scan_code == 8'hE0)
                    extended_code <= 1;
                else if (scan_code == 8'hF0)
                    release_code <= 1;
                else begin
                    if (!extended_code) begin
                        if (is_digit) begin
                            if (release_code)
                                key_held[digit] <= 0;
                            else if (!key_held[digit]) begin
                                key_held[digit] <= 1;
                                // A new digit replaces the pending digit.
                                value <= digit;
                                input_valid <= 1;
                                input_error <= 0;
                            end
                        end else if (scan_code == 8'h5A) begin
                            if (release_code)
                                key_held[10] <= 0;
                            else if (!key_held[10]) begin
                                key_held[10] <= 1;
                                if (input_valid) begin
                                    value_ready <= 1;
                                    input_valid <= 0;
                                    input_error <= 0;
                                end
                            end
                        end else if (scan_code == 8'h66) begin
                            if (release_code)
                                key_held[11] <= 0;
                            else if (!key_held[11]) begin
                                key_held[11] <= 1;
                                value <= 0;
                                input_valid <= 0;
                                input_error <= 0;
                            end
                        end
                    end
                    release_code <= 0;
                    extended_code <= 0;
                end
            end
        end
    end
endmodule

module ps2_receiver(CLOCK_50, reset, PS2_CLK, PS2_DAT,
                    scan_code, scan_ready, frame_error);
    input CLOCK_50, reset, PS2_CLK, PS2_DAT;
    output reg [7:0] scan_code;
    output reg scan_ready, frame_error;
    reg [2:0] clk_sync;
    reg [1:0] data_sync;
    reg [3:0] bit_count;
    reg [7:0] data_buffer;
    reg parity_bit;
    reg [16:0] timeout_count;
    wire falling_edge = clk_sync[2] & ~clk_sync[1];

    always @(posedge CLOCK_50) begin
        if (reset) begin
            clk_sync <= 3'b111;
            data_sync <= 2'b11;
        end else begin
            clk_sync <= {clk_sync[1:0], PS2_CLK};
            data_sync <= {data_sync[0], PS2_DAT};
        end
    end

    always @(posedge CLOCK_50) begin
        if (reset) begin
            bit_count <= 0;
            data_buffer <= 0;
            parity_bit <= 0;
            scan_code <= 0;
            scan_ready <= 0;
            frame_error <= 0;
            timeout_count <= 0;
        end else begin
            scan_ready <= 0;
            frame_error <= 0;
            if (falling_edge) begin
                timeout_count <= 0;
                if (bit_count == 0) begin
                    if (!data_sync[1]) bit_count <= 1;
                end else if (bit_count <= 8) begin
                    data_buffer[bit_count - 1] <= data_sync[1];
                    bit_count <= bit_count + 1'b1;
                end else if (bit_count == 9) begin
                    parity_bit <= data_sync[1];
                    bit_count <= 10;
                end else if (bit_count == 10) begin
                    if (data_sync[1] && ((^data_buffer) ^ parity_bit)) begin
                        scan_code <= data_buffer;
                        scan_ready <= 1;
                    end else
                        frame_error <= 1;
                    bit_count <= 0;
                end
            end else if (bit_count != 0) begin
                if (timeout_count == 17'd100000) begin
                    bit_count <= 0;
                    timeout_count <= 0;
                    frame_error <= 1;
                end else timeout_count <= timeout_count + 1'b1;
            end
        end
    end
endmodule
