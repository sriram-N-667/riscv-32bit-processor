module branch_unit(
    input [31:0] rs1_data,rs2_data,
    input [2:0] funct3,
    input branch,
    output reg branch_taken
);

always@(*)begin
branch_taken=0;
    if(branch)begin  
        case(funct3)
                3'b000:begin if(rs1_data==rs2_data) begin  branch_taken=1; end  end
                3'b001:begin if(rs1_data!=rs2_data) begin  branch_taken=1; end  end
                3'b100:begin if($signed(rs1_data)<$signed(rs2_data)) begin  branch_taken=1; end  end
                3'b101:begin if($signed(rs1_data)>=$signed(rs2_data)) begin  branch_taken=1; end  end
                3'b110:begin if(rs1_data<rs2_data) begin  branch_taken=1; end  end
                3'b111:begin if(rs1_data>=rs2_data) begin  branch_taken=1; end  end
                default:branch_taken=0;
        endcase
    end 
end
endmodule