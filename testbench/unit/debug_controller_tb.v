`timescale 1ns/1ps
module debug_controller_tb;
    localparam CLKS_PER_BIT = 8;
    localparam PACKET = 42;

    reg         clk = 0, reset = 1;
    reg  [7:0]  cmd = 0;
    reg         cmd_valid = 0;
    wire        debug_mode, cpu_freeze, cpu_reset, tx_start, tx_busy, tx_line, pc_valid;
    wire [7:0]  tx_data, pc_data;
    reg  [287:0] trace;
    reg  [31:0] cpu_count = 0;
    integer     passcount = 0, failcount = 0;
    integer     nbytes = 0, k, steps;
    reg  [7:0]  pkt [0:255];
    reg  [7:0]  x;
    reg  [31:0] got_cycle, got_word0;
    reg  [31:0] count_before;
    reg         saw_reset;

    always #5 clk = ~clk;

    always @(posedge clk) begin
        if (cpu_reset)        cpu_count <= 0;
        else if (!cpu_freeze) cpu_count <= cpu_count + 1;
        if (cpu_reset) saw_reset <= 1;
    end

    always @(*) begin
        for (k = 0; k < 9; k = k + 1)
            trace[k*32 +: 32] = cpu_count + k * 32'h01010101;
    end

    debug_controller uut (
        .clk(clk), .reset(reset), .rx_data(cmd), .rx_valid(cmd_valid), .tx_busy(tx_busy), .trace(trace),
        .debug_mode(debug_mode), .cpu_freeze(cpu_freeze), .cpu_reset(cpu_reset),
        .tx_start(tx_start), .tx_data(tx_data));

    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_tx (
        .clk(clk), .reset(reset), .start(tx_start), .data(tx_data), .busy(tx_busy), .tx(tx_line));

    uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_pc (
        .clk(clk), .reset(reset), .rx(tx_line), .data(pc_data), .valid(pc_valid));

    always @(posedge clk) if (pc_valid) begin
        pkt[nbytes % 256] <= pc_data;
        nbytes <= nbytes + 1;
    end

    task check(input cond, input [8*56:1] msg);
    begin
        if (cond) passcount = passcount + 1;
        else begin
            failcount = failcount + 1;
            $display("FAIL: %0s  (cycle=%0d word0=%h cpu_count=%0d)", msg, got_cycle, got_word0, cpu_count);
        end
    end
    endtask

    task send_cmd(input [7:0] c);
    begin
        @(negedge clk);
        cmd = c;
        cmd_valid = 1;
        @(negedge clk);
        cmd_valid = 0;
    end
    endtask

    task get_packet(output ok);
    integer start, t;
    begin
        start = nbytes;
        t = 0;
        while (nbytes < start + PACKET && t < PACKET * 12 * CLKS_PER_BIT + 200) begin
            @(negedge clk);
            t = t + 1;
        end
        ok = (nbytes == start + PACKET);
        x = 0;
        for (k = 1; k <= 40; k = k + 1) x = x ^ pkt[(start + k) % 256];
        got_cycle = {pkt[(start+4)%256], pkt[(start+3)%256], pkt[(start+2)%256], pkt[(start+1)%256]};
        got_word0 = {pkt[(start+8)%256], pkt[(start+7)%256], pkt[(start+6)%256], pkt[(start+5)%256]};
        if (ok) begin
            check(pkt[start % 256] == 8'hA5, "packet starts with 0xA5");
            check(pkt[(start + 41) % 256] == x, "checksum matches");
            check({pkt[(start+40)%256], pkt[(start+39)%256], pkt[(start+38)%256], pkt[(start+37)%256]}
                  == got_word0 + 8 * 32'h01010101, "last trace word in the right place");
        end
    end
    endtask

    task no_packet(input [8*56:1] msg);
    integer start;
    begin
        start = nbytes;
        repeat (PACKET * 12 * CLKS_PER_BIT) @(negedge clk);
        check(nbytes == start, msg);
    end
    endtask

    reg ok;

    initial begin
        repeat (5) @(negedge clk);
        reset = 0;
        repeat (20) @(negedge clk);

        check(debug_mode == 0 && cpu_freeze == 0, "power-up: run mode, CPU not frozen");
        count_before = cpu_count;
        repeat (10) @(negedge clk);
        check(cpu_count == count_before + 10, "run mode: CPU advances every cycle");

        send_cmd("S");
        no_packet("'S' in run mode is ignored");
        send_cmd("P");
        no_packet("'P' in run mode is ignored");

        saw_reset = 0;
        send_cmd("R");
        get_packet(ok);
        check(ok, "'R' sends one 42-byte packet");
        check(saw_reset, "'R' resets the CPU");
        check(debug_mode && cpu_freeze, "'R' enters debug mode with the CPU frozen");
        check(got_cycle == 1, "'R' packet is cycle 1");
        check(got_word0 == 0, "'R' packet shows the state right after reset");

        count_before = cpu_count;
        repeat (50) @(negedge clk);
        check(cpu_count == count_before, "frozen CPU does not advance");

        for (steps = 1; steps <= 4; steps = steps + 1) begin
            count_before = cpu_count;
            send_cmd("S");
            get_packet(ok);
            check(ok, "'S' sends one packet");
            check(cpu_count == count_before + 1, "'S' advances the CPU by exactly one cycle");
            check(got_cycle == steps + 1, "cycle number counts up by one");
            check(got_word0 == cpu_count, "packet shows the state after the step");
        end

        count_before = cpu_count;
        send_cmd("P");
        get_packet(ok);
        check(ok && got_cycle == 5 && got_word0 == 4, "'P' resends the current packet");
        check(cpu_count == count_before, "'P' does not step the CPU");

        send_cmd("Q");
        no_packet("unknown command is ignored");

        send_cmd("G");
        repeat (3) @(negedge clk);
        check(!debug_mode && !cpu_freeze, "'G' returns to run mode");
        count_before = cpu_count;
        repeat (10) @(negedge clk);
        check(cpu_count == count_before + 10, "CPU runs freely after 'G'");

        send_cmd("R");
        get_packet(ok);
        check(ok && got_cycle == 1 && got_word0 == 0, "second 'R' starts again from cycle 1");

        $display("Passed:%0d    failed:%0d", passcount, failcount);
        $finish;
    end
endmodule
