module writeback_unit(
    input [31:0] alu_result,
    input [31:0] mem_data,
    input [31:0] pc_plus4,
    input [1:0] result_src,
    output reg[31:0] write_data
);


always@(*) begin
  case(result_src)
    2'b00:write_data=alu_result;
    2'b01:write_data=mem_data;
    2'b10:write_data=pc_plus4;
    2'b11:write_data=32'b0;
    default:write_data=32'b0; 
  endcase
end
endmodule