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
    input mw,           
    input mr,
    input [1:0] r_src,
    input br,ju,ja,    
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

        check_ctr(7'b0110011, 3'd0, 7'b0000000, 1, 0, 4'd0, 0, 0, 2'd0, 0, 0, 0, "add");
        check_ctr(7'b0110011, 3'd0, 7'b0100000, 1, 0, 4'd1, 0, 0, 2'd0, 0, 0, 0, "sub");
        check_ctr(7'b0110011, 3'd1, 7'b0000000, 1, 0, 4'd5, 0, 0, 2'd0, 0, 0, 0, "sll");
        check_ctr(7'b0110011, 3'd2, 7'b0000000, 1, 0, 4'd8, 0, 0, 2'd0, 0, 0, 0, "slt");
        check_ctr(7'b0110011, 3'd3, 7'b0000000, 1, 0, 4'd9, 0, 0, 2'd0, 0, 0, 0, "sltu");
        check_ctr(7'b0110011, 3'd4, 7'b0000000, 1, 0, 4'd4, 0, 0, 2'd0, 0, 0, 0, "xor");
        check_ctr(7'b0110011, 3'd5, 7'b0000000, 1, 0, 4'd6, 0, 0, 2'd0, 0, 0, 0, "srl");
        check_ctr(7'b0110011, 3'd5, 7'b0100000, 1, 0, 4'd7, 0, 0, 2'd0, 0, 0, 0, "sra");
        check_ctr(7'b0110011, 3'd6, 7'b0000000, 1, 0, 4'd3, 0, 0, 2'd0, 0, 0, 0, "or");
        check_ctr(7'b0110011, 3'd7, 7'b0000000, 1, 0, 4'd2, 0, 0, 2'd0, 0, 0, 0, "and");
        check_ctr(7'b0010011, 3'd0, 7'b0000000, 1, 1, 4'd0, 0, 0, 2'd0, 0, 0, 0, "addi 10");
        check_ctr(7'b0010011, 3'd0, 7'b1111111, 1, 1, 4'd0, 0, 0, 2'd0, 0, 0, 0, "addi -1");
        check_ctr(7'b0010011, 3'd0, 7'b1100000, 1, 1, 4'd0, 0, 0, 2'd0, 0, 0, 0, "addi -1024");
        check_ctr(7'b0010011, 3'd2, 7'b0000000, 1, 1, 4'd8, 0, 0, 2'd0, 0, 0, 0, "slti");
        check_ctr(7'b0010011, 3'd3, 7'b0000000, 1, 1, 4'd9, 0, 0, 2'd0, 0, 0, 0, "sltiu");
        check_ctr(7'b0010011, 3'd4, 7'b0000000, 1, 1, 4'd4, 0, 0, 2'd0, 0, 0, 0, "xori");
        check_ctr(7'b0010011, 3'd6, 7'b0000000, 1, 1, 4'd3, 0, 0, 2'd0, 0, 0, 0, "ori");
        check_ctr(7'b0010011, 3'd7, 7'b0000000, 1, 1, 4'd2, 0, 0, 2'd0, 0, 0, 0, "andi");
        check_ctr(7'b0010011, 3'd1, 7'b0000000, 1, 1, 4'd5, 0, 0, 2'd0, 0, 0, 0, "slli");
        check_ctr(7'b0010011, 3'd5, 7'b0000000, 1, 1, 4'd6, 0, 0, 2'd0, 0, 0, 0, "srli");
        check_ctr(7'b0010011, 3'd5, 7'b0100000, 1, 1, 4'd7, 0, 0, 2'd0, 0, 0, 0, "srai");
        check_ctr(7'b0000011, 3'd2, 7'b0000000, 1, 1, 4'd0, 0, 1, 2'd1, 0, 0, 0, "lw");
        check_ctr(7'b0100011, 3'd2, 7'b0000000, 0, 1, 4'd0, 1, 0, 2'd0, 0, 0, 0, "sw");
        check_ctr(7'b1100011, 3'd0, 7'b0000000, 0, 0, 4'd0, 0, 0, 2'd0, 1, 0, 0, "beq");
        check_ctr(7'b1100011, 3'd1, 7'b0000000, 0, 0, 4'd0, 0, 0, 2'd0, 1, 0, 0, "bne");
        check_ctr(7'b1100011, 3'd4, 7'b0000000, 0, 0, 4'd0, 0, 0, 2'd0, 1, 0, 0, "blt");
        check_ctr(7'b1100011, 3'd5, 7'b0000000, 0, 0, 4'd0, 0, 0, 2'd0, 1, 0, 0, "bge");
        check_ctr(7'b1100011, 3'd6, 7'b0000000, 0, 0, 4'd0, 0, 0, 2'd0, 1, 0, 0, "bltu");
        check_ctr(7'b1100011, 3'd7, 7'b0000000, 0, 0, 4'd0, 0, 0, 2'd0, 1, 0, 0, "bgeu");
        check_ctr(7'b1101111, 3'd0, 7'b0000000, 1, 0, 4'd0, 0, 0, 2'd2, 0, 1, 0, "jal");
        check_ctr(7'b1100111, 3'd0, 7'b0000000, 1, 1, 4'd0, 0, 0, 2'd2, 0, 1, 1, "jalr");
        check_ctr(7'b0000000, 3'd0, 7'b0000000, 0, 0, 4'd0, 0, 0, 2'd0, 0, 0, 0, "zero");
        check_ctr(7'b1111111, 3'd7, 7'b1111111, 0, 0, 4'd0, 0, 0, 2'd0, 0, 0, 0, "unknown");
        check_ctr(7'b1110011, 3'd0, 7'b0000000, 0, 0, 4'd0, 0, 0, 2'd0, 0, 0, 0, "ecall");;

            $display("====================================");
        $display("Passed:%0d    failed:%0d", passcount, failcount);
        if (failcount == 0) $display("ALL TESTCASES PASSED");


$finish;
end
endmodule

