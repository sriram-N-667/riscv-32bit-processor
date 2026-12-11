module id_ex_register(
    input      clk,reset,flush,stall,
    input      reg_write_in,alu_src_in,
    input      [3:0] alu_control_in,
    input      mem_read_in,mem_write_in,
    input      [1:0] result_src_in,
    input      branch_in,jump_in,jalr_in,
    input      [2:0] funct3_in,
    input      [31:0] pc_in,rs1_data_in,rs2_data_in,imm_in,
    input      [4:0]  rd_in,
    input      [1:0] alu_a_src_in,
    output reg      reg_write_out,alu_src_out,
    output reg      [3:0] alu_control_out,
    output reg      mem_read_out,mem_write_out,
    output reg      [1:0] result_src_out,
    output reg      branch_out,jump_out,jalr_out,
    output reg      [2:0] funct3_out,
    output reg      [31:0] pc_out,rs1_data_out,rs2_data_out,imm_out,
    output reg      [4:0]  rd_out,
    output reg      [1:0] alu_a_src_out
);


always@(posedge clk)begin
  if     (reset)begin 
  reg_write_out<=0;alu_src_out<=0;alu_control_out<=0;
  mem_read_out<=0;mem_write_out<=0;result_src_out<=0;
  branch_out<=0;jump_out<=0;jalr_out<=0;funct3_out<=0;
  pc_out<=0;rs1_data_out<=0;rs2_data_out<=0;imm_out<=0;rd_out<=0;
  alu_a_src_out<=0;
  end
  else if(stall)begin end
  else if(flush)begin
  reg_write_out<=0;alu_src_out<=0;alu_control_out<=0;
  mem_read_out<=0;mem_write_out<=0;result_src_out<=0;
  branch_out<=0;jump_out<=0;jalr_out<=0;funct3_out<=0;
  pc_out<=0;rs1_data_out<=0;rs2_data_out<=0;imm_out<=0;rd_out<=0;
  alu_a_src_out<=0;
  end
  else begin
  reg_write_out<=reg_write_in;alu_src_out<=alu_src_in;alu_control_out<=alu_control_in;
  mem_read_out<=mem_read_in;mem_write_out<=mem_write_in;result_src_out<=result_src_in;
  branch_out<=branch_in;jump_out<=jump_in;jalr_out<=jalr_in;funct3_out<=funct3_in;
  pc_out<=pc_in;rs1_data_out<=rs1_data_in;rs2_data_out<=rs2_data_in;imm_out<=imm_in;rd_out<=rd_in;
  alu_a_src_out<=alu_a_src_in;
  end
end

endmodule