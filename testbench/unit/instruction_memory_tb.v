module instruction_memory_tb;
reg [31:0]addr;
wire [31:0]instruction;
integer passcount=0;
integer failcount=0;
instruction_memory uut(.addr(addr),.instruction(instruction));

task check_im(
    input [31:0] a,
    input [31:0] exp,
    input [12*8-1:0] name
);
begin
    addr=a;#1;
    if(instruction===exp) 
        passcount=passcount+1;
    else begin
        failcount=failcount+1;
        $display("Failed %0s want:%h got:%h",name,exp,instruction);
    end
end
endtask

initial begin
$dumpfile("simulation/waveforms/instruction_memory.vcd");
$dumpvars(0,instruction_memory_tb);

check_im(32'h00, 32'h00A00093, "word 0");
check_im(32'h04, 32'h00B00113, "word 1");
check_im(32'h08, 32'h002081B3, "word 2");
check_im(32'h0C, 32'hDEADBEEF, "word 3");
check_im(32'h10, 32'h00000013, "unused=NOP");
check_im(32'hFC, 32'h00000013, "last unused");
check_im(32'h05, 32'h00B00113, "unaligned 5");
check_im(32'h0F, 32'hDEADBEEF, "unaligned 15");
check_im(32'h400, 32'h00A00093, "wraps to 0");
check_im(32'h00, 32'h00A00093, "back to 0");

 $display("=========================================================");
        $display("Passed:%0d    failed:%0d", passcount, failcount);
        if (failcount == 0) $display("ALL TESTCASES PASSED");
$finish;
end
endmodule
