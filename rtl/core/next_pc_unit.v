module next_pc_unit(
    input [31:0] pc,imm,rs1_data,
    input branch_taken,jump,jalr,
    output reg [31:0] next_pc,
    output wire [31:0] pc_plus4
);

assign pc_plus4=pc+32'd4;

always@(*)
begin
    if     (jump && jalr)   begin next_pc=(rs1_data + imm) & 32'hFFFFFFFE; end 
    else if(jump)           begin next_pc=pc+imm;                          end
    else if(branch_taken)   begin next_pc=pc+imm;                          end
    else                    begin next_pc=pc_plus4;                        end
end
endmodule 