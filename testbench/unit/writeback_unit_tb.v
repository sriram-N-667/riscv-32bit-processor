module writeback_unit_tb;
reg [31:0]alu_result;
reg [31:0]mem_data;
reg [31:0]pc_plus4;
reg [1:0]result_src;
wire [31:0]write_data;
integer passcount=0;
integer failcount=0;
writeback_unit uut(.alu_result(alu_result),.mem_data(mem_data),.pc_plus4(pc_plus4),.result_src(result_src),.write_data(write_data));


task check_wb(
    input [31:0]a,
    input [31:0]m,
    input [31:0]p,
    input [1:0]r,
    input [31:0] exp_writedata,
    input [12*8-1:0]name
);
begin
alu_result=a;mem_data=m;pc_plus4=p;result_src=r;
#1;
if(write_data===exp_writedata)
passcount=passcount+1;
else begin
failcount=failcount+1;
        $display("FAIL %0s", name);
        $display("  got  %h", write_data);
        $display("  want %h", exp_writedata);
     end
end
endtask

initial begin
    $dumpfile("simulation/waveforms/writeback_unit.vcd");
    $dumpvars(0, writeback_unit_tb);
    

    check_wb(32'h11111111, 32'h22222222, 32'h33333333, 2'd0, 32'h11111111, "sel alu");
    check_wb(32'h11111111, 32'h22222222, 32'h33333333, 2'd1, 32'h22222222, "sel mem");
    check_wb(32'h11111111, 32'h22222222, 32'h33333333, 2'd2, 32'h33333333, "sel pc+4");
    check_wb(32'h11111111, 32'h22222222, 32'h33333333, 2'd3, 32'h00000000, "unused code");
    check_wb(32'hDEADBEEF, 32'hCAFEBABE, 32'h00000004, 2'd0, 32'hDEADBEEF, "alu 2");
    check_wb(32'hDEADBEEF, 32'hCAFEBABE, 32'h00000004, 2'd1, 32'hCAFEBABE, "mem 2");
    check_wb(32'hDEADBEEF, 32'hCAFEBABE, 32'h00000004, 2'd2, 32'h00000004, "pc+4 2");
    check_wb(32'h00000000, 32'h00000000, 32'h00000000, 2'd0, 32'h00000000, "all zero");
    check_wb(32'hFFFFFFFF, 32'h00000000, 32'h00000000, 2'd0, 32'hFFFFFFFF, "alu ones");
    check_wb(32'h00000000, 32'hFFFFFFFF, 32'h00000000, 2'd1, 32'hFFFFFFFF, "mem ones");
    check_wb(32'h00000000, 32'h00000000, 32'hFFFFFFFF, 2'd2, 32'hFFFFFFFF, "pc+4 ones");
    check_wb(32'hFFFFFFFF, 32'hFFFFFFFF, 32'hFFFFFFFF, 2'd3, 32'h00000000, "unused ones");

    $display("Passed:%0d    failed:%0d", passcount, failcount);
    if (failcount == 0) $display("ALL TESTCASES PASSED");
    $finish;
end
endmodule
