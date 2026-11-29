module immediate_generator_tb;
reg [31:0]instruction;
wire [31:0]imm;


integer pass_count=0;
integer fail_count=0;

immediate_generator uut(.instruction(instruction),.imm(imm));

task check_imm(input [31:0]instr,input [31:0]exp,input [12*8-1:0]name);
begin

instruction=instr;#1;
if(imm===exp)
pass_count=pass_count+1;
else begin 
fail_count=fail_count+1;
$display("Fail %0s instruction:%h",name,instruction);
$display("want imm=%h",imm);
$display("Got imm=%h",exp);
end
end
endtask

initial begin 
$dumpfile("simulation/waveforms/immediate_generator.vcd");
$dumpvars(0,immediate_generator_tb);
check_imm(32'h00A00093, 32'h0000000A, "addi 10");
check_imm(32'hFFF00093, 32'hFFFFFFFF, "addi -1");
check_imm(32'h00812183, 32'h00000008, "lw 8(x2)");
check_imm(32'h004100E7, 32'h00000004, "jalr 4(x2)");
check_imm(32'h00112223, 32'h00000004, "sw 4(x2)");
check_imm(32'hFE112C23, 32'hFFFFFFF8, "sw -8(x2)");
check_imm(32'h00208463, 32'h00000008, "beq +8");
check_imm(32'hFE209EE3, 32'hFFFFFFFC, "bne -4");
check_imm(32'h002080E3, 32'h00000800, "beq +2048");
check_imm(32'h123452B7, 32'h12345000, "lui 0x12345");
check_imm(32'h12345297, 32'h12345000, "auipc 0x1234");
check_imm(32'h001000EF, 32'h00000800, "jal +2048");
check_imm(32'hFF1FF06F, 32'hFFFFFFF0, "jal -16");
check_imm(32'h002081B3, 32'h00000000, "add (R)");

$display("Passed:%0d    failed:%0d", pass_count, fail_count);
if (fail_count == 0) $display("ALL TESTCASES PASSED");
$finish; 

end

endmodule

