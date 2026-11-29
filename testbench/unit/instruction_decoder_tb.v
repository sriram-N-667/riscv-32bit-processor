module instruction_decoder_tb;
    reg [31:0] instruction;
    wire [6:0]opcode;
    wire [4:0]rd;
    wire [2:0]funct3;
    wire [4:0]rs1;
    wire [4:0]rs2;
    wire [6:0]funct7;
    integer pass_count=0;
    integer fail_count=0;

instruction_decoder uut(.instruction(instruction),.opcode(opcode),.rd(rd),.funct3(funct3),.rs1(rs1),.rs2(rs2),.funct7(funct7));


task check_insdec(input [31:0] instr,
                  input [6:0] exp_op,
                  input [4:0] exp_rd,
                  input [2:0] exp_f3,
                  input [4:0] exp_rs1,
                  input [4:0] exp_rs2,
                  input [6:0] exp_f7,
                  input [12*8-1:0] name);
begin
  instruction = instr;#1;
if(exp_op===opcode && exp_rd===rd && exp_f3===funct3 && exp_rs1===rs1 && exp_rs2===rs2 && exp_f7===funct7)
pass_count=pass_count+1;
else begin
fail_count=fail_count+1;
$display("Failed %0s instruction:%h",name,instruction);
$display("Want opcode:%h rd:%h func3:%h rs1:%h rs2:%h func7:%h",exp_op,exp_rd,exp_f3,exp_rs1,exp_rs2,exp_f7);
$display("got  opcode:%h rd:%h func3:%h rs1:%h rs2:%h func7:%h",opcode,rd,funct3,rs1,rs2,funct7);
end
end
endtask

initial begin
$dumpfile("simulation/waveforms/instruction_decoder.vcd");   
$dumpvars(0, instruction_decoder_tb);                        

check_insdec(32'h002081B3, 7'b0110011, 5'd3, 3'd0, 5'd1, 5'd2, 7'b0000000, "add");
check_insdec(32'h402081B3, 7'b0110011, 5'd3, 3'd0, 5'd1, 5'd2, 7'b0100000, "sub");
check_insdec(32'h407352B3, 7'b0110011, 5'd5, 3'd5, 5'd6, 5'd7, 7'b0100000, "sra");
check_insdec(32'h01DF7FB3, 7'b0110011, 5'd31, 3'd7, 5'd30, 5'd29, 7'b0000000, "and hi regs");
check_insdec(32'h00C5A533, 7'b0110011, 5'd10, 3'd2, 5'd11, 5'd12, 7'b0000000, "slt");
check_insdec(32'h00A00093, 7'b0010011, 5'd1, 3'd0, 5'd0, 5'd10, 7'b0000000, "addi 10");
check_insdec(32'hFFF00093, 7'b0010011, 5'd1, 3'd0, 5'd0, 5'd31, 7'b1111111, "addi -1");
check_insdec(32'h00812183, 7'b0000011, 5'd3, 3'd2, 5'd2, 5'd8, 7'b0000000, "lw");
check_insdec(32'h004100E7, 7'b1100111, 5'd1, 3'd0, 5'd2, 5'd4, 7'b0000000, "jalr");
check_insdec(32'h40315093, 7'b0010011, 5'd1, 3'd5, 5'd2, 5'd3, 7'b0100000, "srai");
check_insdec(32'h00112223, 7'b0100011, 5'd4, 3'd2, 5'd2, 5'd1, 7'b0000000, "sw");
check_insdec(32'hFFFF2C23, 7'b0100011, 5'd24, 3'd2, 5'd30, 5'd31, 7'b1111111, "sw hi regs");
check_insdec(32'h00208463, 7'b1100011, 5'd8, 3'd0, 5'd1, 5'd2, 7'b0000000, "beq");
check_insdec(32'hFE209EE3, 7'b1100011, 5'd29, 3'd1, 5'd1, 5'd2, 7'b1111111, "bne");
check_insdec(32'h00A4E863, 7'b1100011, 5'd16, 3'd6, 5'd9, 5'd10, 7'b0000000, "bltu");
check_insdec(32'h123452B7, 7'b0110111, 5'd5, 3'd5, 5'd8, 5'd3, 7'b0001001, "lui");
check_insdec(32'hABCDE297, 7'b0010111, 5'd5, 3'd6, 5'd27, 5'd28, 7'b1010101, "auipc");
check_insdec(32'h001000EF, 7'b1101111, 5'd1, 3'd0, 5'd0, 5'd1, 7'b0000000, "jal");
check_insdec(32'h00000000, 7'b0000000, 5'd0, 3'd0, 5'd0, 5'd0, 7'b0000000, "all zeros");
check_insdec(32'hFFFFFFFF, 7'b1111111, 5'd31, 3'd7, 5'd31, 5'd31, 7'b1111111, "all ones");
check_insdec(32'h0000007F, 7'b1111111, 5'd0, 3'd0, 5'd0, 5'd0, 7'b0000000, "only opcode");
check_insdec(32'h00000F80, 7'b0000000, 5'd31, 3'd0, 5'd0, 5'd0, 7'b0000000, "only rd");
check_insdec(32'h00007000, 7'b0000000, 5'd0, 3'd7, 5'd0, 5'd0, 7'b0000000, "only funct3");
check_insdec(32'h000F8000, 7'b0000000, 5'd0, 3'd0, 5'd31, 5'd0, 7'b0000000, "only rs1");
check_insdec(32'h01F00000, 7'b0000000, 5'd0, 3'd0, 5'd0, 5'd31, 7'b0000000, "only rs2");
check_insdec(32'hFE000000, 7'b0000000, 5'd0, 3'd0, 5'd0, 5'd0, 7'b1111111, "only funct7");

$display("=====================================");
$display("Passed:%0d    failed:%0d", pass_count, fail_count);
if (fail_count == 0) $display("ALL TESTCASES PASSED");

$finish;
end
endmodule