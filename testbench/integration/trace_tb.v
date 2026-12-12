`timescale 1ns/1ps
module trace_tb;
    parameter HEX = "programs/fibonacci.hex";
    parameter OUT = "trace.txt";
    parameter MAX = 400;

    reg clk = 0, reset = 1;
    always #5 clk = ~clk;

    riscv_top      #(.INIT_FILE(HEX)) sc (.clk(clk),.reset(reset),.stall_in(1'b0),.io_we(),.io_addr(),.io_wdata());
    riscv_pipeline #(.INIT_FILE(HEX)) pl (.clk(clk),.reset(reset),.stall_in(1'b0),.io_we(),.io_addr(),.io_wdata());

    integer f, cycle, sc_halt, pl_halt;

    initial begin
        f = $fopen(OUT, "w");
        sc_halt = -1;
        pl_halt = -1;
        repeat (2) @(negedge clk);
        reset = 0;
        for (cycle = 1; cycle <= MAX; cycle = cycle + 1) begin
            #1;
            if (sc_halt < 0)
                $fdisplay(f, "S %0d %h %h %0d %0d %h %0d %h %h %0d %0d %h %0d",
                    cycle, sc.pc, sc.instruction,
                    sc.reg_write, sc.rd, sc.wb_data,
                    sc.mem_write, sc.alu_result, sc.read_data2,
                    sc.branch_taken, sc.jump, sc.next_pc,
                    sc.mem_write & sc.alu_result[31]);
            if (pl_halt < 0)
                $fdisplay(f, "P %0d %h", cycle, pl.trace);
            if (sc_halt < 0 && sc.jump && sc.next_pc == sc.pc)         sc_halt = cycle;
            if (pl_halt < 0 && pl.ex_jump && pl.ex_target == pl.ex_pc) pl_halt = cycle;
            if (sc_halt > 0 && pl_halt > 0) begin
                $fdisplay(f, "H %0d %0d", sc_halt, pl_halt);
                $fclose(f);
                $finish;
            end
            @(negedge clk);
        end
        $fdisplay(f, "H %0d %0d", sc_halt, pl_halt);
        $fclose(f);
        $finish;
    end
endmodule
