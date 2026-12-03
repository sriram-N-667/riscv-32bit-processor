module next_pc_unit_tb;

reg [31:0] pc,imm,rs1_data;
reg branch_taken,jump,jalr;
wire [31:0] next_pc;
wire  [31:0] pc_plus4;
integer passcount=0;
integer failcount=0;

next_pc_unit uut(.pc(pc),.imm(imm),.rs1_data(rs1_data),.branch_taken(branch_taken),.jump(jump),.jalr(jalr),
                 .next_pc(next_pc),.pc_plus4(pc_plus4));


task check_npc(
    input [31:0] p,i,rs1,
    input br,ju,ja,
    input [31:0] exp_next,exp_plus4,
    input [12*8-1:0]name
);
begin
    pc=p;imm=i;rs1_data=rs1;branch_taken=br;jump=ju;jalr=ja;#1;
        if(next_pc===exp_next && pc_plus4===exp_plus4)
            passcount=passcount+1;
        else begin
            failcount=failcount+1;
            $display("FAILED: %0s | next_pc Got:%h Expected:%h | pc_plus4 Got:%h Expected:%h",name, next_pc, exp_next, pc_plus4, exp_plus4);
        end
end
endtask


initial begin
$dumpfile("simulation/waveforms/next_pc_unit.vcd");
$dumpvars(0,next_pc_unit_tb);

check_npc(32'h1000, 32'h0, 32'h0, 0, 0, 0, 32'h1004, 32'h1004, "normal");
check_npc(32'hFFFFFFFC, 32'h0, 32'h0, 0, 0, 0, 32'h00000000, 32'h00000000, "wraparound");
check_npc(32'h0, 32'h0, 32'h0, 0, 0, 0, 32'h4, 32'h4, "zero pc");
check_npc(32'h1000, 32'h20, 32'h0, 1, 0, 0, 32'h1020, 32'h1004, "branch forward");
check_npc(32'h1000, 32'hFFFFFFE0, 32'h0, 1, 0, 0, 32'hFE0, 32'h1004, "branch backward");
check_npc(32'h1000, 32'h20, 32'h0, 0, 0, 0, 32'h1004, 32'h1004, "branch not taken");
check_npc(32'hFFFFFFF0, 32'h30, 32'h0, 1, 0, 0, 32'h20, 32'hFFFFFFF4, "branch wrap");
check_npc(32'h1000, 32'h40, 32'h0, 0, 1, 0, 32'h1040, 32'h1004, "jal forward");
check_npc(32'h1000, 32'hFFFFFFC0, 32'h0, 0, 1, 0, 32'hFC0, 32'h1004, "jal backward");
check_npc(32'h1000, 32'h40, 32'h0, 1, 1, 0, 32'h1040, 32'h1004, "jal priority");
check_npc(32'h1000, 32'h10, 32'h2000, 0, 1, 1, 32'h2010, 32'h1004, "jalr even");
check_npc(32'h1000, 32'h11, 32'h2000, 0, 1, 1, 32'h2010, 32'h1004, "jalr odd");
check_npc(32'h1000, 32'h0, 32'h2001, 0, 1, 1, 32'h2000, 32'h1004, "jalr clear bit");
check_npc(32'h1000, 32'hFFFFFFF0, 32'h2010, 0, 1, 1, 32'h2000, 32'h1004, "jalr negative");
check_npc(32'h1000, 32'h10, 32'h2000, 1, 1, 1, 32'h2010, 32'h1004, "jalr priority");
check_npc(32'h1000, 32'h10, 32'hFFFFFFF8, 0, 1, 1, 32'h8, 32'h1004, "jalr overflow");
check_npc(32'h1000, 32'h20, 32'h2000, 1, 1, 0, 32'h1020, 32'h1004, "jump over branch");
check_npc(32'h1000, 32'h10, 32'h2000, 0, 0, 1, 32'h1004, 32'h1004, "invalid jalr");
check_npc(32'h1000, 32'h20, 32'h0, 1, 0, 0, 32'h1020, 32'h1004, "branch only");
check_npc(32'h1000, 32'h20, 32'h0, 0, 1, 0, 32'h1020, 32'h1004, "jal only");
check_npc(32'h1000, 32'h10, 32'h2000, 0, 1, 1, 32'h2010, 32'h1004, "jalr only");

$display("====================================");
$display("Passed:%0d    failed:%0d", passcount, failcount);
if (failcount == 0) $display("ALL TESTCASES PASSED");


$finish;
end
endmodule