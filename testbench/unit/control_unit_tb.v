module control_unit_tb;
reg [6:0]opcode;
reg [2:0]funct3;
reg [6:0]funct7;
wire reg_write;
wire alu_src;
wire [3:0]alu_control;
wire mem_read;
wire mem_write;
wire [1:0] result_src;
wire jump,branch,jalr;
integer passcount=0;
integer failcount=0;


control_unit uut(.opcode(opcode),.funct3(funct3),.funct7(funct7),.reg_write(reg_write),.alu_src(alu_src),
                 .alu_control(alu_control),.mem_read(mem_read),.mem_write(mem_write),.result_src(result_src),
                 .jump(jump),.branch(branch),.jalr(jalr));


task check_ctr(
    input [6:0]op,
    input [2:0]fn3,
    input [6:0]fn7,
    input rw,
    input a_src,
    input [3:0]ac,
    input mr,
    input mw,
    input [1:0] r_src,
    input ju,br,ja,
    input [12*8-1:0] name
);
begin
opcode=op;funct3=fn3;funct7=fn7;#1;
if(rw===reg_write && a_src===alu_src && ac===alu_control && mr===mem_read && mw===mem_write && r_src===result_src &&
   ju===jump && br===branch && ja===jalr)
   passcount=passcount+1;

else begin
failcount=failcount+1;
$display("Failed %0s opcode:%h funct3:%h funct7:%h",name,opcode,funct3,funct7);
$display("  got  rw=%b src=%b alu=%b mr=%b mw=%b rs=%b br=%b jp=%b jr=%b",reg_write, alu_src, alu_control, mem_write, mem_read, result_src, branch, jump, jalr);
$display("  want  rw=%b src=%b alu=%b mr=%b mw=%b rs=%b br=%b jp=%b jr=%b",rw,a_src,ac,mr,mw,r_src,br,ju,ja);
end
end
endtask

initial begin 
        $dumpfile("simulation/waveforms/control_unit.vcd");
        $dumpvars(0, control_unit_tb);

check_ctr(7'b0110011, 3'b000, 7'b0000000, 1,0,4'b0000,0,0,2'b00,0,0,0,"ADD");
check_ctr(7'b0110011, 3'b000, 7'b0100000, 1,0,4'b0001,0,0,2'b00,0,0,0,"SUB");
check_ctr(7'b0110011, 3'b001, 7'b0000000, 1,0,4'b0101,0,0,2'b00,0,0,0,"SLL");
check_ctr(7'b0110011, 3'b010, 7'b0000000, 1,0,4'b1000,0,0,2'b00,0,0,0,"SLT");
check_ctr(7'b0110011, 3'b011, 7'b0000000, 1,0,4'b1001,0,0,2'b00,0,0,0,"SLTU");
check_ctr(7'b0110011, 3'b100, 7'b0000000, 1,0,4'b0100,0,0,2'b00,0,0,0,"XOR");
check_ctr(7'b0110011, 3'b101, 7'b0000000, 1,0,4'b0110,0,0,2'b00,0,0,0,"SRL");
check_ctr(7'b0110011, 3'b101, 7'b0100000, 1,0,4'b0111,0,0,2'b00,0,0,0,"SRA");
check_ctr(7'b0110011, 3'b110, 7'b0000000, 1,0,4'b0011,0,0,2'b00,0,0,0,"OR");
check_ctr(7'b0110011, 3'b111, 7'b0000000, 1,0,4'b0010,0,0,2'b00,0,0,0,"AND");

check_ctr(7'b0010011, 3'b000, 7'b0000000, 1,1,4'b0000,0,0,2'b00,0,0,0,"ADDI");
check_ctr(7'b0010011, 3'b010, 7'b0000000, 1,1,4'b1000,0,0,2'b00,0,0,0,"SLTI");
check_ctr(7'b0010011, 3'b011, 7'b0000000, 1,1,4'b1001,0,0,2'b00,0,0,0,"SLTIU");
check_ctr(7'b0010011, 3'b100, 7'b0000000, 1,1,4'b0100,0,0,2'b00,0,0,0,"XORI");
check_ctr(7'b0010011, 3'b110, 7'b0000000, 1,1,4'b0011,0,0,2'b00,0,0,0,"ORI");
check_ctr(7'b0010011, 3'b111, 7'b0000000, 1,1,4'b0010,0,0,2'b00,0,0,0,"ANDI");
check_ctr(7'b0010011, 3'b001, 7'b0000000, 1,1,4'b0101,0,0,2'b00,0,0,0,"SLLI");
check_ctr(7'b0010011, 3'b101, 7'b0000000, 1,1,4'b0110,0,0,2'b00,0,0,0,"SRLI");
check_ctr(7'b0010011, 3'b101, 7'b0100000, 1,1,4'b0111,0,0,2'b00,0,0,0,"SRAI");

check_ctr(7'b0000011, 3'b000, 7'b0000000, 1,1,4'b0000,1,0,2'b01,0,0,0,"LB");
check_ctr(7'b0000011, 3'b001, 7'b0000000, 1,1,4'b0000,1,0,2'b01,0,0,0,"LH");
check_ctr(7'b0000011, 3'b010, 7'b0000000, 1,1,4'b0000,1,0,2'b01,0,0,0,"LW");
check_ctr(7'b0000011, 3'b100, 7'b0000000, 1,1,4'b0000,1,0,2'b01,0,0,0,"LBU");

check_ctr(7'b0100011, 3'b000, 7'b0000000, 0,1,4'b0000,0,1,2'b00,0,0,0,"SB");
check_ctr(7'b0100011, 3'b001, 7'b0000000, 0,1,4'b0000,0,1,2'b00,0,0,0,"SH");
check_ctr(7'b0100011, 3'b010, 7'b0000000, 0,1,4'b0000,0,1,2'b00,0,0,0,"SW");

check_ctr(7'b1100011, 3'b000, 7'b0000000, 0,0,4'b0001,0,0,2'b00,0,1,0,"BEQ");
check_ctr(7'b1100011, 3'b001, 7'b0000000, 0,0,4'b0001,0,0,2'b00,0,1,0,"BNE");
check_ctr(7'b1100011, 3'b100, 7'b0000000, 0,0,4'b1000,0,0,2'b00,0,1,0,"BLT");
check_ctr(7'b1100011, 3'b101, 7'b0000000, 0,0,4'b1000,0,0,2'b00,0,1,0,"BGE");
check_ctr(7'b1100011, 3'b110, 7'b0000000, 0,0,4'b1001,0,0,2'b00,0,1,0,"BLTU");
check_ctr(7'b1100011, 3'b111, 7'b0000000, 0,0,4'b1001,0,0,2'b00,0,1,0,"BGEU");

check_ctr(7'b1101111, 3'b000, 7'b0000000, 1,0,4'b0000,0,0,2'b10,1,0,0,"JAL");
check_ctr(7'b1100111, 3'b000, 7'b0000000, 1,1,4'b0000,0,0,2'b10,1,0,1,"JALR");

            $display("====================================");
        $display("Passed:%0d    failed:%0d", passcount, failcount);
        if (failcount == 0) $display("ALL TESTCASES PASSED");


$finish;
end
endmodule

