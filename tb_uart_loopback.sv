`timescale 1ns/1ps
module tb_uart_loopback;
    parameter CPB = 16;
    parameter RX_CPB = 16;

    reg        clk = 0, rstn = 0, tx_start = 0;
    reg  [7:0] tx_data = 0;
    wire       tx, tx_busy, tx_done;
    wire [7:0] rx_data;
    wire       rx_valid, frame_err;

    reg force_en = 0, force_val = 1;
    wire rx_in = force_en ? force_val : tx;

    uart_tx #(.CLKS_PER_BIT(CPB)) u_tx (
        .clk(clk), .rstn(rstn), .tx_start(tx_start), .tx_data(tx_data),
        .tx(tx), .tx_busy(tx_busy), .tx_done(tx_done));

    uart_rx #(.CLKS_PER_BIT(RX_CPB)) u_rx (
        .clk(clk), .rstn(rstn), .rx(rx_in),
        .rx_data(rx_data), .rx_valid(rx_valid), .frame_err(frame_err));

    always #5 clk = ~clk;
    integer vcnt = 0, ecnt = 0;
    always @(posedge clk) begin
        if (rx_valid)  vcnt <= vcnt + 1;
        if (frame_err) ecnt <= ecnt + 1;
    end

    // Normal loopback: send a byte through TX and expect RX to return it
    task send_and_check(input [7:0] d);
        integer t;
        begin
            @(posedge clk);
            tx_data <= d; tx_start <= 1;
            @(posedge clk);
            tx_start <= 0;
            t = 0;
            while (!rx_valid && t < CPB*20) begin @(posedge clk); t = t + 1; end
            if (t >= CPB*20)      $display("FAIL timeout for %h", d);
            else if (rx_data === d) $display("PASS loopback %h", d);
            else                  $display("FAIL sent %h, got %h", d, rx_data);
            while (tx_busy) @(posedge clk);
        end
    endtask

    // Drive a hand-made frame (start, 8 data bits, chosen stop value)
    task send_raw(input [7:0] d, input stop_val);
        integer i;
        begin
            force_en <= 1; force_val <= 1; repeat (CPB) @(posedge clk);
            force_val <= 0;                repeat (CPB) @(posedge clk);
            for (i = 0; i < 8; i = i + 1) begin
                force_val <= d[i];         repeat (CPB) @(posedge clk);
            end
            force_val <= stop_val;         repeat (CPB) @(posedge clk);
            force_val <= 1;                repeat (CPB) @(posedge clk);
            force_en <= 0;                 repeat (4)   @(posedge clk);
        end
    endtask

    // Short pulse on the line, much shorter than a start bit
    task glitch;
        begin
            force_en <= 1; force_val <= 1; repeat (4) @(posedge clk);
            force_val <= 0;                repeat (3) @(posedge clk);
            force_val <= 1;                repeat (CPB*12) @(posedge clk);
            force_en <= 0;                 repeat (4) @(posedge clk);
        end
    endtask

     task send_break;
        begin
            force_en <= 1; force_val <= 0; repeat (CPB*30) @(posedge clk);
            force_val <= 1;                repeat (CPB*4)  @(posedge clk);
            force_en <= 0;                 repeat (4)      @(posedge clk);
        end
        endtask
    integer v0, e0;
    initial begin
        repeat (5) @(posedge clk);
        rstn <= 1;
        repeat (5) @(posedge clk);

        send_and_check(8'h55);
        send_and_check(8'hA3);
        send_and_check(8'h00);
        send_and_check(8'hFF);
        send_and_check(8'h01);
        send_and_check(8'h80);
        send_and_check(8'h3C);      // these follow each other with almost no gap
        send_and_check(8'hC3);

        v0 = vcnt; e0 = ecnt;       // bad stop bit
        send_raw(8'h3C, 1'b0);
        if (ecnt == e0 + 1 && vcnt == v0) $display("PASS framing error detected");
        else                              $display("FAIL framing error (ecnt=%0d vcnt=%0d)", ecnt - e0, vcnt - v0);

        v0 = vcnt; e0 = ecnt;       // glitch must be ignored
        glitch;
        if (ecnt == e0 && vcnt == v0) $display("PASS glitch ignored");
        else                          $display("FAIL glitch caused a frame");
        v0 = vcnt; e0 = ecnt;
        send_break;
        if (ecnt == e0 + 1 && vcnt == v0) $display("PASS break gives one error");
        else                              $display("FAIL break: errors=%0d valid=%0d", ecnt - e0, vcnt - v0);
        send_and_check(8'h5A);      // receiver still works afterwards
        $finish;
    end

    initial begin
        #500000;
        $display("TIMEOUT");
        $finish;
    end
endmodule