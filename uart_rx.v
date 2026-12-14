`timescale 1ns/1ps
module uart_rx #(
    parameter CLKS_PER_BIT = 16
)(
    input  wire       clk,
    input  wire       rstn,
    input  wire       rx,
    output reg  [7:0] rx_data,
    output reg        rx_valid,     // 1-cycle pulse: good byte received
    output reg        frame_err     // 1-cycle pulse: stop bit was 0
);
    localparam IDLE = 3'd0, START = 3'd1, DATA = 3'd2, STOP = 3'd3, WAITH = 3'd4;

    // 2-flop synchroniser
    reg rx_s1, rx_s2;
    always @(posedge clk) begin
        if (!rstn) begin rx_s1 <= 1'b1; rx_s2 <= 1'b1; end
        else       begin rx_s1 <= rx;   rx_s2 <= rx_s1; end
    end

    reg [2:0]  state;
    reg [15:0] clk_cnt;
    reg [2:0]  bit_idx;
    reg [7:0]  shreg;

    always @(posedge clk) begin
        if (!rstn) begin
            state     <= IDLE;
            clk_cnt   <= 16'd0;
            bit_idx   <= 3'd0;
            shreg     <= 8'd0;
            rx_data   <= 8'd0;
            rx_valid  <= 1'b0;
            frame_err <= 1'b0;
        end else begin
            rx_valid  <= 1'b0;
            frame_err <= 1'b0;
            case (state)
                IDLE: begin
                    clk_cnt <= 16'd0;
                    bit_idx <= 3'd0;
                    if (rx_s2 == 1'b0) state <= START;
                end

                START: begin                            // find the middle of the start bit
                    if (clk_cnt == (CLKS_PER_BIT-1)/2) begin
                        if (rx_s2 == 1'b0) begin        // still low: real start bit
                            clk_cnt <= 16'd0;
                            state   <= DATA;
                        end else state <= IDLE;         // glitch, ignore
                    end else clk_cnt <= clk_cnt + 1'b1;
                end

                DATA: begin                             // sample once per bit time
                    if (clk_cnt == CLKS_PER_BIT-1) begin
                        clk_cnt       <= 16'd0;
                        shreg[bit_idx] <= rx_s2;
                        if (bit_idx == 3'd7) begin
                            bit_idx <= 3'd0;
                            state   <= STOP;
                        end else bit_idx <= bit_idx + 1'b1;
                    end else clk_cnt <= clk_cnt + 1'b1;
                end

                STOP: begin
                    if (clk_cnt == CLKS_PER_BIT-1) begin
                        clk_cnt <= 16'd0;
                        rx_data <= shreg;
                        if (rx_s2 == 1'b1) begin
                            rx_valid <= 1'b1;
                            state    <= IDLE;
                        end else begin
                            frame_err <= 1'b1;
                            state     <= WAITH;
                        end
                    end else clk_cnt <= clk_cnt + 1'b1;
                end

                WAITH: if (rx_s2 == 1'b1) state <= IDLE;   // wait for line to recover

                default: state <= IDLE;
            endcase
        end
    end
endmodule