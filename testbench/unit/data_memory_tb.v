`timescale 1ns/1ps
module data_memory_tb;

    reg         clk = 0;
    reg         mem_write = 0;
    reg         mem_read  = 0;
    reg  [31:0] addr = 0;
    reg  [31:0] write_data = 0;
    wire [31:0] read_data;

    integer pass_count = 0;
    integer fail_count = 0;

    data_memory #(.ADDR_BITS(8)) uut (
        .clk(clk),
        .mem_write(mem_write),
        .mem_read(mem_read),
        .addr(addr),
        .write_data(write_data),
        .read_data(read_data)
    );

    always #5 clk = ~clk;
    task write_mem(input [31:0] a, input [31:0] d, input we);
    begin
        @(negedge clk);
        addr = a; write_data = d; mem_write = we;
        @(posedge clk); #1;
        mem_write = 0;
    end
    endtask

    task check_rd(input [31:0] a, input re, input [31:0] exp, input [12*8-1:0] name);
    begin
        addr = a; mem_read = re;
        #1;
        if (read_data === exp)
            pass_count = pass_count + 1;
        else begin
            fail_count = fail_count + 1;
            $display("FAIL %0s", name);
            $display("  got  %h", read_data);
            $display("  want %h", exp);
        end
    end
    endtask

    initial begin
        $dumpfile("simulation/waveforms/data_memory.vcd");
        $dumpvars(0, data_memory_tb);

        write_mem(32'h00, 32'h11111111, 1); check_rd(32'h00, 1, 32'h11111111, "write/read 0");
        write_mem(32'h04, 32'h22222222, 1); check_rd(32'h04, 1, 32'h22222222, "write/read 4");
        check_rd(32'h00, 1, 32'h11111111, "word 0 kept");
        check_rd(32'h08, 1, 32'h00000000, "unwritten=0");
        write_mem(32'hFC, 32'hFFFFFFFF, 1); check_rd(32'hFC, 1, 32'hFFFFFFFF, "last word");
        check_rd(32'h05, 1, 32'h22222222, "unaligned 5");
        write_mem(32'h08, 32'h33333333, 0); check_rd(32'h08, 1, 32'h00000000, "no write en");
        write_mem(32'h00, 32'hAAAAAAAA, 1); check_rd(32'h00, 1, 32'hAAAAAAAA, "overwrite");
        check_rd(32'h00, 0, 32'h00000000, "read en off");
        check_rd(32'h400, 1, 32'hAAAAAAAA, "wraps to 0");

        @(negedge clk);
        addr = 32'h04; write_data = 32'hBBBBBBBB; mem_write = 1; mem_read = 1;
        check_rd(32'h04, 1, 32'h22222222, "old value");
        @(posedge clk); #1;
        mem_write = 0;
        check_rd(32'h04, 1, 32'hBBBBBBBB, "new value");

        $display("=====================================");
        $display("Passed:%0d    failed:%0d", pass_count, fail_count);
        if (fail_count == 0) $display("ALL TESTCASES PASSED");
        $finish;
    end
endmodule