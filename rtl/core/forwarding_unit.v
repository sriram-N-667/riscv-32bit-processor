module forwarding_unit(
    input [4:0] id_rs1,id_rs2,ex_rd,
    input ex_reg_write,
    output reg forward_a,forward_b 
);

always@(*)begin
forward_a=0;
forward_b=0;
  if(ex_reg_write == 1 && ex_rd !=0 && ex_rd == id_rs1) forward_a=1;
  if(ex_reg_write == 1 && ex_rd !=0 && ex_rd == id_rs2) forward_b=1;
end

endmodule   