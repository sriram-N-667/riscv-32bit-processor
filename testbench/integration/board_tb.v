`timescale 1ns/1ps
module board_tb;
    parameter HEX       = "programs/fibonacci.hex";
    parameter HELLO     = 0;
    parameter MAX_STEPS = 150;
    localparam CLKS_PER_BIT = 8;
    localparam PACKET = 42;

    reg  clk = 0, pc_reset = 1;
    always #5 clk = ~clk;

    wire       board_rx, board_tx;
    wire [5:0] led;
    reg        pc_start = 0;
    reg  [7:0] pc_byte = 0;
    wire       pc_busy, pc_valid;
    wire [7:0] pc_data;

    tang_nano_20k_top #(.INIT_FILE(HEX), .CLKS_PER_BIT(CLKS_PER_BIT)) board (
        .clk(clk), .uart_rx(board_rx), .uart_tx(board_tx), .led(led));

    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) pc_tx (
        .clk(clk), .reset(pc_reset), .start(pc_start), .data(pc_byte), .busy(pc_busy), .tx(board_rx));

    uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) pc_rx (
        .clk(clk), .reset(pc_reset), .rx(board_tx), .data(pc_data), .valid(pc_valid));

    reg          ref_reset = 1;
    reg  [287:0] ref_trace [1:400];
    integer      rc;
    riscv_pipeline #(.INIT_FILE(HEX)) ref_cpu (
        .clk(clk), .reset(ref_reset), .stall_in(1'b0), .io_we(), .io_addr(), .io_wdata(), .trace());

    initial begin
        repeat (2) @(negedge clk);
        ref_reset = 0;
        for (rc = 1; rc <= 400; rc = rc + 1) begin
            #1;
            ref_trace[rc] = ref_cpu.trace;
            @(negedge clk);
        end
    end

    reg  [7:0] rx_buf [0:65535];
    integer    nbytes = 0;
    always @(posedge clk) if (pc_valid) begin
        rx_buf[nbytes] <= pc_data;
        nbytes <= nbytes + 1;
    end

    integer passcount = 0, failcount = 0;
    task check(input cond, input [8*60:1] msg);
    begin
        if (cond) passcount = passcount + 1;
        else begin
            failcount = failcount + 1;
            $display("FAIL: %0s", msg);
        end
    end
    endtask

    task send(input [7:0] b);
    begin
        @(negedge clk);
        wait (!pc_busy);
        @(negedge clk);
        pc_byte  = b;
        pc_start = 1;
        @(negedge clk);
        pc_start = 0;
        @(negedge clk);
        wait (!pc_busy);
    end
    endtask

    reg  [31:0]  p_cycle;
    reg  [287:0] p_trace;
    reg          p_ok;
    task get_packet;
    integer start, t, k;
    reg [7:0] x;
    begin
        start = nbytes;
        t = 0;
        while (nbytes < start + PACKET && t < 20000) begin
            @(negedge clk);
            t = t + 1;
        end
        p_ok = (nbytes == start + PACKET) && (rx_buf[start] == 8'hA5);
        x = 0;
        for (k = 1; k <= 40; k = k + 1) x = x ^ rx_buf[start + k];
        p_ok = p_ok && (x == rx_buf[start + 41]);
        p_cycle = {rx_buf[start+4], rx_buf[start+3], rx_buf[start+2], rx_buf[start+1]};
        for (k = 0; k < 36; k = k + 1) p_trace[k*8 +: 8] = rx_buf[start + 5 + k];
    end
    endtask

    integer i, step, mismatches, text_end, halted;
    reg [8*16:1] text;

    initial begin
        repeat (3) @(negedge clk);
        pc_reset = 0;
        repeat (40) @(negedge clk);
        check(led[0] == 1'b1, "LED 0 off at power-up (run mode)");

        repeat (6000) @(negedge clk);
        text = 0;
        for (i = 0; i < 16 && i < nbytes; i = i + 1) text = {text[8*15:1], rx_buf[i]};
        if (HELLO) begin
            check(nbytes >= 13, "run mode: program prints over the UART");
            check(rx_buf[0] == "H" && rx_buf[1] == "e" && rx_buf[6] == "R" && rx_buf[12] == "!",
                  "run mode: text starts with \"Hello RISC-V!\"");
        end
        else
            check(nbytes == 0, "run mode: program sends nothing");
        $display("run mode received %0d bytes", nbytes);

        repeat (2000) @(negedge clk);
        text_end = nbytes;

        send("R");
        get_packet;
        check(p_ok, "'R' answered with a valid packet");
        check(p_cycle == 1, "'R' packet is cycle 1");
        check(led[0] == 1'b0, "LED 0 on in debug mode");

        mismatches = 0;
        halted = 0;
        step = 1;
        while (!halted && step <= MAX_STEPS && p_ok) begin
            if (p_trace !== ref_trace[step]) begin
                mismatches = mismatches + 1;
                if (mismatches <= 5)
                    $display("cycle %0d: board %h\n          sim   %h", step, p_trace, ref_trace[step]);
            end
            if (p_cycle != step) mismatches = mismatches + 1;
            halted = p_trace[135] && (p_trace[287:256] == p_trace[127:96]);
            if (!halted) begin
                send("S");
                get_packet;
                step = step + 1;
            end
        end
        check(p_ok, "every packet has a good sync byte and checksum");
        check(mismatches == 0, "every board packet equals the simulated pipeline");
        if (!HELLO) check(halted, "board reached the halt loop");
        $display("debug mode: %0d cycles stepped, %0d mismatches%0s", step, mismatches, halted ? ", halted" : "");

        send("G");
        repeat (5) @(negedge clk);
        check(led[0] == 1'b1, "'G' back to run mode");
        if (HELLO) begin
            i = nbytes;
            repeat (4000) @(negedge clk);
            check(nbytes > i, "run mode prints again after 'G'");
        end

        $display("Passed:%0d    failed:%0d", passcount, failcount);
        $finish;
    end
endmodule
