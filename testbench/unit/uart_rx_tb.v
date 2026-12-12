`timescale 1ns/1ps
module uart_rx_tb;
    localparam CLKS_PER_BIT = 234;
    reg        clk = 0, reset = 1, start = 0;
    reg  [7:0] tx_data = 0;
    reg        use_tx = 1, manual = 1;
    wire       busy, tx, rx;
    wire [7:0] data;
    wire       valid;
    integer    passcount = 0, failcount = 0;
    integer    valid_count = 0, valid_width = 0, max_width = 0;
    reg  [7:0] last;

    always #5 clk = ~clk;

    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_tx (
        .clk(clk), .reset(reset), .start(start), .data(tx_data), .busy(busy), .tx(tx));

    assign rx = use_tx ? tx : manual;

    uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) uut (
        .clk(clk), .reset(reset), .rx(rx), .data(data), .valid(valid));

    always @(posedge clk) begin
        if (valid) begin
            valid_count = valid_count + 1;
            valid_width = valid_width + 1;
            last = data;
        end
        else
            valid_width = 0;
        if (valid_width > max_width) max_width = valid_width;
    end

    task check(input cond, input [8*48:1] msg);
    begin
        if (cond) passcount = passcount + 1;
        else begin
            failcount = failcount + 1;
            $display("FAIL: %0s (data=%h valid_count=%0d)", msg, last, valid_count);
        end
    end
    endtask

    task send_byte(input [7:0] b);
    begin
        @(negedge clk);
        tx_data = b;
        start   = 1;
        @(negedge clk);
        start   = 0;
        @(negedge clk);
        wait (!busy);
    end
    endtask

    task bit_out(input b);
    begin
        manual = b;
        repeat (CLKS_PER_BIT) @(negedge clk);
    end
    endtask

    task expect_byte(input [7:0] b);
    integer n0;
    begin
        n0 = valid_count;
        send_byte(b);
        repeat (CLKS_PER_BIT) @(negedge clk);
        check(valid_count == n0 + 1, "exactly one valid per byte");
        check(last == b, "received byte equals sent byte");
    end
    endtask

    integer k, n0;

    initial begin
        repeat (5) @(negedge clk);
        reset = 0;
        repeat (5) @(negedge clk);

        expect_byte(8'h53);
        expect_byte(8'h52);
        expect_byte(8'h00);
        expect_byte(8'hFF);
        expect_byte(8'hA5);

        n0 = valid_count;
        send_byte(8'h12);
        send_byte(8'h34);
        repeat (CLKS_PER_BIT) @(negedge clk);
        check(valid_count == n0 + 2, "back-to-back bytes both received");
        check(last == 8'h34, "second back-to-back byte correct");

        use_tx = 0;
        manual = 1;
        repeat (CLKS_PER_BIT) @(negedge clk);
        n0 = valid_count;
        manual = 0;
        repeat (20) @(negedge clk);
        manual = 1;
        repeat (12 * CLKS_PER_BIT) @(negedge clk);
        check(valid_count == n0, "short glitch ignored");

        n0 = valid_count;
        bit_out(0);
        for (k = 0; k < 8; k = k + 1) bit_out(k[0]);
        bit_out(0);
        manual = 1;
        repeat (3 * CLKS_PER_BIT) @(negedge clk);
        check(valid_count == n0, "bad stop bit gives no valid");

        n0 = valid_count;
        bit_out(0);
        for (k = 0; k < 8; k = k + 1) bit_out(k == 0 || k == 7);
        bit_out(1);
        repeat (2 * CLKS_PER_BIT) @(negedge clk);
        check(valid_count == n0 + 1, "receiver recovers after framing error");
        check(last == 8'h81, "byte after framing error correct");

        check(max_width == 1, "valid is exactly one clock wide");

        $display("Passed:%0d    failed:%0d", passcount, failcount);
        $finish;
    end
endmodule
