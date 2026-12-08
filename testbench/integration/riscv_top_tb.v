`timescale 1ns/1ps
module riscv_top_tb;
    reg clk = 0, reset = 1;
    integer pass_count = 0, fail_count = 0;

    riscv_top uut (.clk(clk), .reset(reset),.stall_in(1'b0),.io_we(),.io_addr(),.io_wdata());
    always #5 clk = ~clk;

    task check_reg(input [4:0] r, input [31:0] exp, input [12*8-1:0] name);
    begin
        if (uut.u_rf.regs[r] === exp) pass_count = pass_count + 1;
        else begin fail_count = fail_count + 1;
            $display("FAIL %0s: x%0d got=%h want=%h", name, r, uut.u_rf.regs[r], exp); end
    end
    endtask

    task check_mem(input [31:0] idx, input [31:0] exp, input [12*8-1:0] name);
    begin
        if (uut.u_dmem.mem[idx] === exp) pass_count = pass_count + 1;
        else begin fail_count = fail_count + 1;
            $display("FAIL %0s: mem[%0d] got=%h want=%h", name, idx, uut.u_dmem.mem[idx], exp); end
    end
    endtask

    task check_pc(input [31:0] exp, input [12*8-1:0] name);
    begin
        if (uut.pc === exp) pass_count = pass_count + 1;
        else begin fail_count = fail_count + 1;
            $display("FAIL %0s: pc got=%h want=%h", name, uut.pc, exp); end
    end
    endtask

    initial begin
        $dumpfile("simulation/waveforms/riscv_top.vcd");
        $dumpvars(0, riscv_top_tb);

        repeat (2) @(posedge clk);
        #1 reset = 0;
        repeat (20) @(posedge clk);
        #1;

        check_reg(5'd1, 32'd10, "x1 = 10");
        check_reg(5'd2, 32'd20, "x2 = 20");
        check_reg(5'd3, 32'd30, "x3 = 30");
        check_reg(5'd4, 32'd30, "x4 = lw");
        check_reg(5'd5, 32'd0,  "x5 skipped");
        check_reg(5'd6, 32'd7,  "x6 = 7");
        check_reg(5'd0, 32'd0,  "x0 = 0");
        check_mem(32'd0, 32'd30, "mem[0] = 30");
        check_pc(32'h20, "pc halt loop");

        $display("=====================================");
        $display("Passed:%0d    failed:%0d", pass_count, fail_count);
        if (fail_count == 0) $display("ALL TESTCASES PASSED");
        $finish;
    end
endmodule