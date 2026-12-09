module hazard_unit_tb;
    reg  stall_in,ex_branch_taken,ex_jump;
    wire stall,flush,redirect;
    integer passcount=0,failcount=0;
    integer i;
    reg exp_stall,exp_flush,exp_redirect;

hazard_unit uut(
    .stall_in(stall_in),.ex_branch_taken(ex_branch_taken),.ex_jump(ex_jump),
    .stall(stall),.flush(flush),.redirect(redirect));

task check(
    input s,
    input taken,
    input jump,
    input e_stall,
    input e_flush,
    input e_redirect
    );
begin
stall_in=s;ex_branch_taken=taken;ex_jump=jump;
#1;
if({stall,flush,redirect} === {e_stall,e_flush,e_redirect}) passcount=passcount+1;
else begin
failcount=failcount+1;
$display("Failed stall_in=%b taken=%b jump=%b : want %b%b%b got %b%b%b",
         s,taken,jump, e_stall,e_flush,e_redirect, stall,flush,redirect);
end
end
endtask

initial begin
    $dumpfile("simulation/waveforms/hazard_unit.vcd");
    $dumpvars(0, hazard_unit_tb);

    check(0,0,0, 0,0,0);
    check(0,0,1, 0,1,1);
    check(0,1,0, 0,1,1);
    check(0,1,1, 0,1,1);
    check(1,0,0, 1,0,0);
    check(1,0,1, 1,0,0);
    check(1,1,0, 1,0,0);
    check(1,1,1, 1,0,0);

    for(i=0;i<8;i=i+1)begin
        exp_stall    = i[2];
        exp_redirect = (i[1] || i[0]) && !i[2];
        exp_flush    = exp_redirect;
        check(i[2],i[1],i[0], exp_stall,exp_flush,exp_redirect);
    end

    $display("=====================================");
    $display("Passed:%0d    failed:%0d", passcount, failcount);
    if (failcount == 0) $display("ALL TESTCASES PASSED");
    $finish;
end

endmodule
