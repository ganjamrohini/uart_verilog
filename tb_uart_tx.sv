`timescale 1ns/1ps
module tb_uart_tx;
    parameter CPB = 16;

    reg        clk = 0, rstn = 0, tx_start = 0;
    reg  [7:0] tx_data = 0;
    wire       tx, tx_busy, tx_done;

    uart_tx #(.CLKS_PER_BIT(CPB)) dut (
        .clk(clk), .rstn(rstn), .tx_start(tx_start), .tx_data(tx_data),
        .tx(tx), .tx_busy(tx_busy), .tx_done(tx_done)
    );

    always #5 clk = ~clk;

    // Independent receiver model: samples the middle of every bit
    task recv_byte(output [7:0] b, output ok);
        integer i;
        begin
            ok = 1;
            @(negedge tx);                       // start bit begins
            repeat (CPB/2) @(posedge clk);       // middle of start bit
            if (tx !== 1'b0) ok = 0;
            for (i = 0; i < 8; i = i + 1) begin
                repeat (CPB) @(posedge clk);     // middle of data bit i
                b[i] = tx;
            end
            repeat (CPB) @(posedge clk);         // middle of stop bit
            if (tx !== 1'b1) ok = 0;
        end
    endtask

    task send_and_check(input [7:0] d);
        reg [7:0] got;
        reg       ok;
        begin
            fork
                begin
                    @(posedge clk);
                    tx_data <= d; tx_start <= 1;
                    @(posedge clk);
                    tx_start <= 0;
                end
                recv_byte(got, ok);
            join
            if (ok && got === d) $display("PASS sent %h, decoded %h", d, got);
            else                 $display("FAIL sent %h, decoded %h, frame_ok=%b", d, got, ok);
            while (tx_busy) @(posedge clk);
            repeat (4) @(posedge clk);
        end
    endtask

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
        $finish;
    end

    initial begin                       // watchdog
        #200000;
        $display("TIMEOUT");
        $finish;
    end
endmodule