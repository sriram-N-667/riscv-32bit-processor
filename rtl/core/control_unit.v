module control_unit(
    input [6:0]opcode,
    input [2:0]funct3,
    input [6:0]funct7,
    output reg reg_write,
    output reg alu_src,
    output reg [3:0]alu_control,
    output reg mem_read,
    output reg mem_write,
    output reg [1:0] result_src,
    output reg branch,jump,jalr
);

always@(*) begin
  reg_write=0;alu_src=0;alu_control=0;mem_read=0;mem_write=0;
  result_src=0;branch=0;jump=0;jalr=0;

    case(opcode)
        7'b0110011:begin reg_write=1; 
                    case(funct3)
                    3'b000:alu_control=funct7[5]?4'b0001:4'b0000;
                    3'b001:alu_control=4'b0101;
                    3'b010:alu_control=4'b1000;
                    3'b011:alu_control=4'b1001;
                    3'b100:alu_control=4'b0100;
                    3'b101:alu_control=funct7[5]?4'b0111:4'b0110;
                    3'b110:alu_control=4'b0011;
                    3'b111:alu_control=4'b0010;
                    default:alu_control=4'b0;
                    endcase
                    end
        7'b0010011:begin reg_write=1;alu_src=1;
                    case(funct3)
                    3'b000:alu_control=4'b0000;
                    3'b001:alu_control=4'b0101;
                    3'b010:alu_control=4'b1000;
                    3'b011:alu_control=4'b1001;
                    3'b100:alu_control=4'b0100;
                    3'b101:alu_control=funct7[5]?4'b0111:4'b0110;
                    3'b110:alu_control=4'b0011;
                    3'b111:alu_control=4'b0010;
                    default:alu_control=4'b0;
                    endcase
                   end
        7'b0000011:begin reg_write=1;alu_src=1;result_src=2'b01;mem_read=1;end
        7'b0100011:begin alu_src=1;mem_write=1;end
        7'b1100011:begin branch=1;
                    case(funct3)
                        3'b000:alu_control=4'b0001;
                        3'b001:alu_control=4'b0001;
                        3'b100:alu_control=4'b1000;
                        3'b101:alu_control=4'b1000;
                        3'b110:alu_control=4'b1001;
                        3'b111:alu_control=4'b1001;
                        default:alu_control=4'b0000;
                    endcase
                    end
        7'b1101111:begin reg_write=1;result_src=2'b10;jump=1;end
        7'b1100111:begin reg_write=1;alu_src=1;result_src=2'b10;jump=1;jalr=1; end
        default:begin  reg_write=0;alu_src=0;alu_control=0;mem_read=0;mem_write=0;
                       result_src=0;branch=0;jump=0;jalr=0;end
    endcase
end
endmodule
