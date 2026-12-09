module id_ex_register_tb;
    reg  clk=0,reset,stall,flush;
    reg  reg_write_in,alu_src_in,mem_read_in,mem_write_in,branch_in,jump_in,jalr_in;
    reg  [3:0] alu_control_in;
    reg  [1:0] result_src_in;
    reg  [2:0] funct3_in;
    reg  [31:0] pc_in,rs1_data_in,rs2_data_in,imm_in;
    reg  [4:0] rd_in;
    wire reg_write_out,alu_src_out,mem_read_out,mem_write_out,branch_out,jump_out,jalr_out;
    wire [3:0] alu_control_out;
    wire [1:0] result_src_out;
    wire [2:0] funct3_out;
    wire [31:0] pc_out,rs1_data_out,rs2_data_out,imm_out;
    wire [4:0] rd_out;
    integer passcount=0,failcount=0;

id_ex_register uut(
    .clk(clk),.reset(reset),.stall(stall),.flush(flush),
    .reg_write_in(reg_write_in),.alu_src_in(alu_src_in),.alu_control_in(alu_control_in),
    .mem_read_in(mem_read_in),.mem_write_in(mem_write_in),.result_src_in(result_src_in),
    .branch_in(branch_in),.jump_in(jump_in),.jalr_in(jalr_in),.funct3_in(funct3_in),
    .pc_in(pc_in),.rs1_data_in(rs1_data_in),.rs2_data_in(rs2_data_in),.imm_in(imm_in),.rd_in(rd_in),
    .reg_write_out(reg_write_out),.alu_src_out(alu_src_out),.alu_control_out(alu_control_out),
    .mem_read_out(mem_read_out),.mem_write_out(mem_write_out),.result_src_out(result_src_out),
    .branch_out(branch_out),.jump_out(jump_out),.jalr_out(jalr_out),.funct3_out(funct3_out),
    .pc_out(pc_out),.rs1_data_out(rs1_data_out),.rs2_data_out(rs2_data_out),.imm_out(imm_out),.rd_out(rd_out));
always #5 clk=~clk;

wire [148:0] got = {reg_write_out,alu_src_out,alu_control_out,mem_read_out,mem_write_out,result_src_out,
                    branch_out,jump_out,jalr_out,funct3_out,pc_out,rs1_data_out,rs2_data_out,imm_out,rd_out};

function [148:0] pack(
    input rw,as, input [3:0] ac, input mr,mw, input [1:0] rs, input br,j,jr, input [2:0] f3,
    input [31:0] pc,r1,r2,imm, input [4:0] rd);
    pack = {rw,as,ac,mr,mw,rs,br,j,jr,f3,pc,r1,r2,imm,rd};
endfunction

reg [148:0] ADD, SW, LW, BEQ, JAL, JALR, SUB;
localparam [148:0] BUBBLE = 149'b0;

task step(
    input r,
    input st,
    input fl,
    input [148:0] in_vec,
    input [148:0] exp_vec,
    input [12*8-1:0] name
    );
begin
@(negedge clk)begin
reset=r;stall=st;flush=fl;
{reg_write_in,alu_src_in,alu_control_in,mem_read_in,mem_write_in,result_src_in,
 branch_in,jump_in,jalr_in,funct3_in,pc_in,rs1_data_in,rs2_data_in,imm_in,rd_in} = in_vec;
end
@(posedge clk);
#1;
if(got === exp_vec) passcount=passcount+1;
else begin
failcount=failcount+1;
$display("Failed %0s", name);
$display("   got : rw%b as%b ac%b mr%b mw%b rs%b br%b j%b jr%b f3=%b pc=%h rs1=%h rs2=%h imm=%h rd=%0d",
         reg_write_out,alu_src_out,alu_control_out,mem_read_out,mem_write_out,result_src_out,
         branch_out,jump_out,jalr_out,funct3_out,pc_out,rs1_data_out,rs2_data_out,imm_out,rd_out);
$display("   want: rw%b as%b ac%b mr%b mw%b rs%b br%b j%b jr%b f3=%b pc=%h rs1=%h rs2=%h imm=%h rd=%0d",
         exp_vec[148],exp_vec[147],exp_vec[146:143],exp_vec[142],exp_vec[141],exp_vec[140:139],
         exp_vec[138],exp_vec[137],exp_vec[136],exp_vec[135:133],exp_vec[132:101],exp_vec[100:69],
         exp_vec[68:37],exp_vec[36:5],exp_vec[4:0]);
end
end
endtask

initial begin
    $dumpfile("simulation/waveforms/id_ex_register.vcd");
    $dumpvars(0, id_ex_register_tb);

    ADD  = pack(1,0,4'b0000,0,0,2'b00,0,0,0,3'b000,32'h08,32'd5, 32'd8, 32'h00,5'd3);
    SW   = pack(0,1,4'b0000,0,1,2'b00,0,0,0,3'b010,32'h18,32'd0, 32'd26,32'h04,5'd4);
    LW   = pack(1,1,4'b0000,1,0,2'b01,0,0,0,3'b010,32'h1C,32'd0, 32'd26,32'h04,5'd6);
    BEQ  = pack(0,0,4'b0000,0,0,2'b00,1,0,0,3'b000,32'h28,32'd27,32'd27,32'h0C,5'd12);
    JAL  = pack(1,0,4'b0000,0,0,2'b10,0,1,0,3'b101,32'h3C,32'd0, 32'd0, 32'h18,5'd11);
    JALR = pack(1,1,4'b0000,0,0,2'b10,0,1,1,3'b000,32'h58,32'h40,32'd0, 32'h00,5'd0);
    SUB  = pack(1,0,4'b0001,0,0,2'b00,0,0,0,3'b000,32'h60,32'd10,32'd3, 32'h00,5'd5);

    step(1,0,0, ADD, BUBBLE, "reset");
    step(0,0,0, ADD, ADD,    "add");
    step(0,0,0, SW,  SW,     "sw");
    step(0,1,0, LW,  SW,     "stall hold");
    step(0,0,0, LW,  LW,     "lw");
    step(0,0,1, BEQ, BUBBLE, "flush");
    step(0,0,0, JAL, JAL,    "jal");
    step(0,1,1, BEQ, JAL,    "stall>flush");
    step(0,0,0, JALR,JALR,   "jalr");
    step(0,0,0, SUB, SUB,    "sub");
    step(0,0,0, BEQ, BEQ,    "beq");
    step(1,0,0, SUB, BUBBLE, "reset again");

    $display("=====================================");
    $display("Passed:%0d    failed:%0d", passcount, failcount);
    if (failcount == 0) $display("ALL TESTCASES PASSED");
    $finish;
end

endmodule
