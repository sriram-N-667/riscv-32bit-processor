module program_counter_tb;
reg clk,reset=1,stall;
reg [31:0] next_pc=0;
wire [31:0] pc;
integer pass_count=0;
integer fail_count=0;

program_counter uut(.clk(clk),.reset(reset),.stall(stall),.next_pc(next_pc),.pc(pc));

initial clk=0;
always #5 clk=~clk;

task step(input r,input s,input [31:0]n);
begin
    @(negedge clk);
        reset=r;next_pc=n;stall=s;
    @(posedge clk)#1;
end
endtask


task check_pc(input [31:0] exp,input [12*8-1:0] name);
begin
    if(pc===exp)begin
        pass_count=pass_count+1;
    end

    else begin
    fail_count=fail_count+1;
    $display("FAILED %0s pc:%h",name,pc);
    $display("want %h",exp);
    $display("got  %h",pc);
    end
end
endtask

initial begin
$dumpfile("simulation/waveforms/program_counter.vcd");
$dumpvars(0,program_counter_tb);
reset=1; stall=0; next_pc=0;

step(1, 0, 32'h0);          check_pc(32'h0,        "reset");
step(0, 0, 32'h4);          check_pc(32'h4,        "load 4");
step(0, 0, 32'h8);          check_pc(32'h8,        "load 8");
step(0, 0, 32'hC);          check_pc(32'hC,        "load 12");
step(0, 1, 32'h100);        check_pc(32'hC,        "stall 1");
step(0, 1, 32'h200);        check_pc(32'hC,        "stall 2");
step(0, 0, 32'h10);         check_pc(32'h10,       "resume");
step(1, 0, 32'h50);         check_pc(32'h0,        "mid reset");
step(0, 0, 32'hFFFFFFFC);   check_pc(32'hFFFFFFFC, "big addr");
step(1, 1, 32'h77);         check_pc(32'h0,        "rst+stall");

$display("=====================================");
$display("Passed:%0d    failed:%0d", pass_count, fail_count);
if (fail_count == 0) $display("ALL TESTCASES PASSED");
$finish;
end
endmodule
