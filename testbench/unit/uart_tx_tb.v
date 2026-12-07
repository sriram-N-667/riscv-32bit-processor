`timescale 1ns/1ps
module uart_tx_tb;
    localparam CLKS_PER_BIT = 234;
    reg        clk = 0, reset = 1, start = 0;
    reg  [7:0] data = 0;
    wire       busy, tx;
    integer    passcount = 0, failcount = 0;

    always #5 clk = ~clk;                 // ONE clock generator only

    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) uut (
        .clk(clk), .reset(reset), .start(start),
        .data(data), .busy(busy), .tx(tx)
    );

    // ------------------------------------------------------------ tasks
    task send_byte(input [7:0] b);
    begin
        @(negedge clk);                   // drive inputs on the falling edge
        data  = b;
        start = 1;
        @(negedge clk);
        start = 0;                        // exactly one clock wide
    end
    endtask

    reg [7:0] rx;
    integer   i;

    task receive_byte;                    // behaves like the BL616 receiver
    begin
        wait (tx == 0);                               // 1. start bit begins
        repeat (CLKS_PER_BIT/2) @(posedge clk);       // 2. middle of start bit
        check_bit(tx, 1'b0, "start bit");             // 3. still low?
        for (i = 0; i < 8; i = i + 1) begin           // 4. 8 data bits, LSB first
            repeat (CLKS_PER_BIT) @(posedge clk);
            rx[i] = tx;
        end
        repeat (CLKS_PER_BIT) @(posedge clk);         // 5. middle of stop bit
        check_bit(tx, 1'b1, "stop bit");
    end
    endtask

    task check_byte(input [7:0] expected);
    begin
        if (rx === expected) passcount = passcount + 1;
        else begin
            failcount = failcount + 1;
            $display("FAIL: sent %h, received %h", expected, rx);
        end
    end
    endtask

    task check_bit(input got, input want, input [12*8-1:0] name);
    begin
        if (got === want) passcount = passcount + 1;
        else begin
            failcount = failcount + 1;
            $display("FAIL %0s: got %b want %b (time %0t)", name, got, want, $time);
        end
    end
    endtask

    // send one byte and check everything about it
    task test_byte(input [7:0] b);
    begin
        send_byte(b);
        check_bit(busy, 1'b1, "busy rises");   // one clock after start
        receive_byte;
        check_byte(b);
        wait (busy == 0);                      // frame finished
    end
    endtask

    // ------------------------------------------------------------ test sequence
    initial begin
        $dumpfile("simulation/waveforms/uart_tx.vcd");
        $dumpvars(0, uart_tx_tb);

        repeat (3) @(negedge clk);
        reset = 0;
        @(negedge clk);
        check_bit(tx,   1'b1, "idle high");    // line idles high after reset
        check_bit(busy, 1'b0, "idle busy");

        test_byte(8'h48);                      // 'H'
        test_byte(8'h55);                      // 'U'  01010101 - catches bit order
        test_byte(8'h00);                      // all zeros - only stop bit high
        test_byte(8'hFF);                      // all ones  - only start bit low

        // back to back: next byte starts the moment busy drops
        test_byte(8'hA5);
        test_byte(8'h3C);

        // start pulsed while busy must be ignored (the first byte must survive)
        send_byte(8'h41);                      // 'A'
        repeat (10) @(negedge clk);
        send_byte(8'hEE);                      // arrives mid-frame: ignored
        receive_byte;
        check_byte(8'h41);
        wait (busy == 0);
        repeat (CLKS_PER_BIT * 2) @(posedge clk);
        check_bit(tx, 1'b1, "no 2nd frame");   // the ignored byte never got sent

        $display("====================================");
        $display("Passed:%0d    failed:%0d", passcount, failcount);
        if (failcount == 0) $display("ALL TESTCASES PASSED");
        $finish;
    end

    initial begin                              // watchdog: never hang forever
        #50_000_000;
        $display("TIMEOUT: simulation ran too long");
        $finish;
    end
endmodule
