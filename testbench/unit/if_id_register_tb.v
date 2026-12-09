module if_id_register_tb;
    reg  clk=0,reset,stall,flush;
    reg [31:0] pc_in,instr_in;
    wire [31:0] pc_out,instr_out;
    integer passcount=0,failcount=0;

if_id_register uut(
    .clk(clk),.reset(reset),.stall(stall),.flush(flush),
    .pc_in(pc_in),.instr_in(instr_in),.pc_out(pc_out),.instr_out(instr_out));
always #5 clk=~clk;

task step(
    input r,
    input st,
    input fl,
    input [31:0]pc,
    input [31:0]instr,
    input [31:0]exp_pc,
    input [31:0]exp_instr,
    input [12*8-1:0]name
    );
begin

@(negedge clk)begin
pc_in=pc;instr_in=instr;reset=r;stall=st;flush=fl;
end
@(posedge clk);
#1;
if(pc_out === exp_pc && instr_out === exp_instr) passcount=passcount+1;
else begin
failcount=failcount+1;
$display("Failed %0s want:%h %h got:%h %h",name,exp_pc,exp_instr,pc_out,instr_out);
end
end
endtask

initial begin
    $dumpfile("simulation/waveforms/if_id_register.vcd");
    $dumpvars(0, if_id_register_tb);

    step(1,0,0, 32'h10, 32'hAAAAAAAA, 32'h00, 32'h00000013, "reset");
    step(0,0,0, 32'h04, 32'h00500093, 32'h04, 32'h00500093, "load 1");
    step(0,0,0, 32'h08, 32'h00308113, 32'h08, 32'h00308113, "load 2");
    step(0,1,0, 32'h0C, 32'h002081B3, 32'h08, 32'h00308113, "stall hold");
    step(0,0,1, 32'h0C, 32'h002081B3, 32'h00, 32'h00000013, "flush");
    step(0,0,0, 32'h10, 32'h00700013, 32'h10, 32'h00700013, "load 3");
    step(0,1,1, 32'h14, 32'h004002B3, 32'h10, 32'h00700013, "stall>flush");
    step(0,0,0, 32'h14, 32'h004002B3, 32'h14, 32'h004002B3, "resume");

    $display("=====================================");
    $display("Passed:%0d    failed:%0d", passcount, failcount);
    if (failcount == 0) $display("ALL TESTCASES PASSED");
    $finish;
end

endmodule
