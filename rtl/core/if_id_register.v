module if_id_register(
    input  clk,reset,stall,flush,
    input [31:0] pc_in,instr_in,
    output reg [31:0] pc_out,instr_out
);

always@(posedge clk)begin
  if     (reset)begin instr_out<=32'h00000013;pc_out<=32'h00000000; end
  else if(stall)begin instr_out<=instr_out;pc_out<=pc_out; end
  else if(flush)begin instr_out<=32'h00000013;pc_out<=32'h00000000; end
  else          begin pc_out<=pc_in ;instr_out<=instr_in; end
end

endmodule