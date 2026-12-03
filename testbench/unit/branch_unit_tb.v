module branch_unit_tb;
reg [31:0] rs1_data,rs2_data;
reg [2:0] funct3;
reg branch;
wire branch_taken;
integer passcount=0;
integer failcount=0;

branch_unit uut(.rs1_data(rs1_data),.rs2_data(rs2_data),.funct3(funct3),.branch(branch),.branch_taken(branch_taken));

task check_br(
    input [31:0] rs1,
    input [31:0] rs2,
    input [2:0] fu3,
    input br,exp,
    input [12*8-1:0]name
);
begin
rs1_data=rs1;rs2_data=rs2;funct3=fu3;branch=br;#1;
        if(branch_taken===exp)
            passcount=passcount+1;
        else begin
            failcount=failcount+1;
            $display("Failed %0s  got:%h  want:%h ",name,branch_taken,exp);
        end
end
endtask

initial begin 
$dumpfile("simulation/waveforms/branch_unit.vcd");
$dumpvars(0,branch_unit_tb);

rs1_data = 0;
rs2_data = 0;
funct3 = 0;
branch = 0;

check_br(32'h5, 32'h5, 3'd0, 1, 1, "beq equal");
check_br(32'h5, 32'h6, 3'd0, 1, 0, "beq differ");
check_br(32'h80000000, 32'h0, 3'd0, 1, 0, "beq hi bit");
check_br(32'h80000000, 32'h80000000, 3'd0, 1, 1, "beq same neg");
check_br(32'h5, 32'h5, 3'd1, 1, 0, "bne equal");
check_br(32'h5, 32'h6, 3'd1, 1, 1, "bne differ");
check_br(32'h1, 32'h2, 3'd4, 1, 1, "blt 1<2");
check_br(32'h2, 32'h1, 3'd4, 1, 0, "blt 2<1");
check_br(32'h3, 32'h3, 3'd4, 1, 0, "blt equal");
check_br(32'hFFFFFFFF, 32'h1, 3'd4, 1, 1, "blt -1<1");
check_br(32'h1, 32'hFFFFFFFF, 3'd4, 1, 0, "blt 1<-1");
check_br(32'h80000000, 32'h7FFFFFFF, 3'd4, 1, 1, "blt min<max");
check_br(32'h3, 32'h3, 3'd5, 1, 1, "bge equal");
check_br(32'h2, 32'h1, 3'd5, 1, 1, "bge 2>=1");
check_br(32'h1, 32'h2, 3'd5, 1, 0, "bge 1>=2");
check_br(32'hFFFFFFFF, 32'h1, 3'd5, 1, 0, "bge -1>=1");
check_br(32'h1, 32'hFFFFFFFF, 3'd5, 1, 1, "bge 1>=-1");
check_br(32'h7FFFFFFF, 32'h80000000, 3'd5, 1, 1, "bge max>=min");
check_br(32'h1, 32'h2, 3'd6, 1, 1, "bltu 1<2");
check_br(32'hFFFFFFFF, 32'h1, 3'd6, 1, 0, "bltu big<1");
check_br(32'h1, 32'hFFFFFFFF, 3'd6, 1, 1, "bltu 1<big");
check_br(32'h7, 32'h7, 3'd6, 1, 0, "bltu equal");
check_br(32'h80000000, 32'h7FFFFFFF, 3'd6, 1, 0, "bltu min<max");
check_br(32'h7, 32'h7, 3'd7, 1, 1, "bgeu equal");
check_br(32'hFFFFFFFF, 32'h1, 3'd7, 1, 1, "bgeu big>=1");
check_br(32'h1, 32'hFFFFFFFF, 3'd7, 1, 0, "bgeu 1>=big");
check_br(32'h7FFFFFFF, 32'h80000000, 3'd7, 1, 0, "bgeu max>=mn");
check_br(32'h5, 32'h5, 3'd0, 0, 0, "beq br=0");
check_br(32'h5, 32'h6, 3'd1, 0, 0, "bne br=0");
check_br(32'h1, 32'h2, 3'd4, 0, 0, "blt br=0");
check_br(32'h2, 32'h1, 3'd5, 0, 0, "bge br=0");
check_br(32'h5, 32'h5, 3'd2, 1, 0, "funct3=010");
check_br(32'h5, 32'h6, 3'd3, 1, 0, "funct3=011");

$display("=============================");
$display("Passed:%0d  failed:%0d",passcount,failcount);
if(failcount==0) $display("ALL TESTCASES PASSED");


$finish;
end
endmodule