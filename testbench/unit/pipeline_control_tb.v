module pipeline_control_tb;
    reg [31:0] pc,ex_target;
    reg redirect;
    wire [31:0] pc_next;
    integer passcount=0,failcount=0;

pipeline_control uut(
    .pc(pc),.ex_target(ex_target),.redirect(redirect),
    .pc_next(pc_next)
    );

task check_pl(
    input [31:0] p,
    input [31:0] ex,
    input re,
    input [31:0] exp_pc,
    input [12*8-1:0]name
);
begin
pc=p;ex_target=ex;redirect=re;
#1;
if(pc_next === exp_pc) passcount=passcount+1;
else begin
failcount=failcount+1;
$display("Failed %0s pc=%h ex_target=%h redirect=%b want:%h got:%h",name,p,ex,re,exp_pc,pc_next);
end
end
endtask

initial begin
    $dumpfile("simulation/waveforms/pipeline_control.vcd");
    $dumpvars(0, pipeline_control_tb);

    check_pl(32'h00000000, 32'h00000000, 0, 32'h00000004, "after reset");
    check_pl(32'h00000004, 32'h00000000, 0, 32'h00000008, "normal");
    check_pl(32'h00000030, 32'h00000034, 1, 32'h00000034, "beq taken");
    check_pl(32'h00000044, 32'h00000054, 1, 32'h00000054, "jal");
    check_pl(32'h00000060, 32'h00000040, 1, 32'h00000040, "jalr back");
    check_pl(32'h00000050, 32'h00000048, 1, 32'h00000048, "j halt");
    check_pl(32'h00000034, 32'h00001000, 0, 32'h00000038, "no redirect");
    check_pl(32'hFFFFFFFC, 32'h00000000, 0, 32'h00000000, "wrap around");

    $display("=====================================");
    $display("Passed:%0d    failed:%0d", passcount, failcount);
    if (failcount == 0) $display("ALL TESTCASES PASSED");
    $finish;
end

endmodule