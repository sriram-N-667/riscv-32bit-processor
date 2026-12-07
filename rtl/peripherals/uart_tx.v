module uart_tx #(parameter CLKS_PER_BIT = 234)(
        input        clk, reset,
        input        start,
        input  [7:0] data,
        output       busy,      
        output       tx         
);
localparam IDLE = 2'd0, START = 2'd1, DATA = 2'd2, STOP = 2'd3;
reg [1:0]  state;
reg [7:0] baud_cnt,shift;
reg [2:0] bit_idx;
reg tx_reg;
assign tx   = tx_reg;
assign busy = (state != IDLE);

always@(posedge clk)begin
  if(reset)begin
        state<=IDLE;
        tx_reg<=1'b1;
        baud_cnt<=0;
        bit_idx<=0;
  end
  else begin
        case(state)
                IDLE:begin
                    tx_reg<=1'b1;
                        if(start)begin
                            shift<=data;
                            baud_cnt<=0;
                            state<=START;
                        end
                end
                START:begin
                tx_reg<=1'b0;
                    if(baud_cnt==CLKS_PER_BIT-1)begin
                        baud_cnt<=0;
                        bit_idx<=0;
                        state<=DATA;
                    end
                    else begin
                        baud_cnt<=baud_cnt+1;
                    end
                end
                DATA:begin
                tx_reg<=shift[0];
                    if(baud_cnt==CLKS_PER_BIT-1)begin
                        shift<=shift>>1;
                        baud_cnt <= 0;
                        if (bit_idx == 7) begin
                            bit_idx <= 0;
                            state   <= STOP;          
                        end else begin
                            bit_idx <= bit_idx + 1; 
                        end
                    end
                    else begin
                        baud_cnt<=baud_cnt+1;
                    end
                end
                STOP:begin
                tx_reg<=1'b1;
                if(baud_cnt==CLKS_PER_BIT-1)begin
                    baud_cnt<=0;
                        bit_idx<=0;
                        state<=IDLE;
                end
                else begin
                baud_cnt<=baud_cnt+1;
                end
                end
endcase
end
end
endmodule