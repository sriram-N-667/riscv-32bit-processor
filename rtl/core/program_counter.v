module program_counter #(parameter RESET_ADDR = 32'h0000_0000)(
    input clk,reset,stall,
    input  [31:0] next_pc,
    output reg [31:0] pc
);

always@(posedge clk)
begin 
    if(reset)begin
        pc<=RESET_ADDR;
    end

    else if(stall) begin
        pc<=pc;
    end

    else begin
        pc<=next_pc;
    end

end
endmodule
