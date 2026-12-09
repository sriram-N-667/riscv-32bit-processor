module forwarding_unit_tb;
    reg  [4:0] id_rs1,id_rs2,ex_rd;
    reg  ex_reg_write;
    wire forward_a,forward_b;
    integer passcount=0,failcount=0;

forwarding_unit uut(
    .id_rs1(id_rs1),.id_rs2(id_rs2),.ex_rd(ex_rd),.ex_reg_write(ex_reg_write),
    .forward_a(forward_a),.forward_b(forward_b));

task check(
    input [4:0] rs1,
    input [4:0] rs2,
    input [4:0] rd,
    input rw,
    input exp_a,
    input exp_b,
    input [16*8-1:0] name
    );
begin
id_rs1=rs1;id_rs2=rs2;ex_rd=rd;ex_reg_write=rw;
#1;
if(forward_a === exp_a) passcount=passcount+1;
else begin
failcount=failcount+1;
$display("Failed %0s forward_a want:%b got:%b",name,exp_a,forward_a);
end
if(forward_b === exp_b) passcount=passcount+1;
else begin
failcount=failcount+1;
$display("Failed %0s forward_b want:%b got:%b",name,exp_b,forward_b);
end
end
endtask

initial begin
    $dumpfile("simulation/waveforms/forwarding_unit.vcd");
    $dumpvars(0, forwarding_unit_tb);

    check(5'd1, 5'd3, 5'd1, 1, 1, 0, "rs1 match");
    check(5'd1, 5'd2, 5'd2, 1, 0, 1, "rs2 match");
    check(5'd3, 5'd3, 5'd3, 1, 1, 1, "both match");
    check(5'd0, 5'd4, 5'd0, 1, 0, 0, "x0 never");
    check(5'd0, 5'd5, 5'd5, 1, 0, 1, "store data");
    check(5'd7, 5'd8, 5'd8, 1, 0, 1, "branch compare");
    check(5'd4, 5'd1, 5'd4, 0, 0, 0, "store in EX");
    check(5'd0, 5'd0, 5'd0, 0, 0, 0, "bubble in EX");
    check(5'd1, 5'd2, 5'd9, 1, 0, 0, "no match");
    check(5'd9, 5'd9, 5'd9, 0, 0, 0, "match, rw=0");
    check(5'd31,5'd31,5'd31,1, 1, 1, "x31 both");
    check(5'd30,5'd31,5'd31,1, 0, 1, "x30 vs x31");

    $display("=====================================");
    $display("Passed:%0d    failed:%0d", passcount, failcount);
    if (failcount == 0) $display("ALL TESTCASES PASSED");
    $finish;
end

endmodule