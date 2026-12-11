`timescale 1ns/1ps
module compare_pair #(
    parameter HEX  = "programs/test_program.hex",
    parameter NAME = "program"
)(
    input clk,
    input reset
);
    riscv_top      #(.INIT_FILE(HEX)) sc (.clk(clk),.reset(reset),.stall_in(1'b0),.io_we(),.io_addr(),.io_wdata());
    riscv_pipeline #(.INIT_FILE(HEX)) pl (.clk(clk),.reset(reset),.stall_in(1'b0),.io_we(),.io_addr(),.io_wdata());

    integer cycle = 0, sc_halt = -1, pl_halt = -1;
    integer reg_diff, mem_diff, k;
    reg ok;

    always @(posedge clk) if (!reset) begin
        cycle = cycle + 1;
        if (sc_halt < 0 && sc.jump && sc.next_pc == sc.pc)       sc_halt = cycle;
        if (pl_halt < 0 && pl.ex_jump && pl.ex_target == pl.ex_pc) pl_halt = cycle;
    end

    task report;
    begin
        reg_diff = 0;
        mem_diff = 0;
        for (k = 0; k < 32; k = k + 1)
            if (sc.u_rf.regs[k] !== pl.u_rf.regs[k]) begin
                reg_diff = reg_diff + 1;
                $display("    %0s: x%0d single=%h pipeline=%h", NAME, k, sc.u_rf.regs[k], pl.u_rf.regs[k]);
            end
        for (k = 0; k < 64; k = k + 1)
            if (sc.u_dmem.mem[k] !== pl.u_dmem.mem[k]) begin
                mem_diff = mem_diff + 1;
                $display("    %0s: mem[%0d] single=%h pipeline=%h", NAME, k, sc.u_dmem.mem[k], pl.u_dmem.mem[k]);
            end
        ok = (reg_diff == 0) && (mem_diff == 0) && (sc_halt > 0) && (pl_halt > 0);
        $display("%-14s %8d %10d %8d     %0s", NAME, sc_halt, pl_halt, pl_halt - sc_halt,
                 ok ? "yes" : "NO");
    end
    endtask
endmodule

module compare_tb;
    reg clk = 0, reset = 1;
    always #5 clk = ~clk;

    compare_pair #(.HEX("programs/test_program.hex"), .NAME("test_program")) p_test (.clk(clk),.reset(reset));
    compare_pair #(.HEX("programs/fibonacci.hex"),    .NAME("fibonacci"))    p_fib  (.clk(clk),.reset(reset));
    compare_pair #(.HEX("programs/hazards.hex"),      .NAME("hazards"))      p_haz  (.clk(clk),.reset(reset));
    compare_pair #(.HEX("programs/upper.hex"),        .NAME("upper"))        p_up   (.clk(clk),.reset(reset));
    compare_pair #(.HEX("programs/alu_ops.hex"),      .NAME("alu_ops"))      p_alu  (.clk(clk),.reset(reset));
    compare_pair #(.HEX("programs/branches.hex"),     .NAME("branches"))     p_br   (.clk(clk),.reset(reset));
    compare_pair #(.HEX("programs/jumps.hex"),        .NAME("jumps"))        p_jmp  (.clk(clk),.reset(reset));
    compare_pair #(.HEX("programs/array_sum.hex"),    .NAME("array_sum"))    p_arr  (.clk(clk),.reset(reset));

    initial begin
        repeat (2) @(negedge clk);
        reset = 0;
        repeat (300) @(posedge clk);
        #1;

        $display("");
        $display("program        single   pipeline    extra     results match");
        $display("-------------- -------- ---------- --------  -------------");
        p_test.report;
        p_fib.report;
        p_haz.report;
        p_up.report;
        p_alu.report;
        p_br.report;
        p_jmp.report;
        p_arr.report;
        $display("=====================================");
        if (p_test.ok && p_fib.ok && p_haz.ok && p_up.ok && p_alu.ok && p_br.ok && p_jmp.ok && p_arr.ok) $display("ALL PROGRAMS MATCH");
        else                                   $display("MISMATCH FOUND");
        $display("cycles = clock cycles until the halt loop runs; -1 = never halted");
        $finish;
    end
endmodule
