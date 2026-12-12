module uart_rx #(parameter CLKS_PER_BIT = 234)(
        input            clk, reset,
        input            rx,
        output reg [7:0] data,
        output reg       valid
);
localparam IDLE = 2'd0, START = 2'd1, DATA = 2'd2, STOP = 2'd3;
localparam HALF = CLKS_PER_BIT / 2;

reg [1:0]  state;
reg [15:0] baud_cnt;
reg [2:0]  bit_idx;
reg [7:0]  shift;
reg        rx_meta = 1'b1, rx_sync = 1'b1;

always @(posedge clk) begin
    rx_meta <= rx;
    rx_sync <= rx_meta;
end

always @(posedge clk) begin
    if (reset) begin
        state    <= IDLE;
        baud_cnt <= 0;
        bit_idx  <= 0;
        shift    <= 0;
        data     <= 0;
        valid    <= 0;
    end
    else begin
        valid <= 1'b0;
        case (state)
            IDLE: begin
                baud_cnt <= 0;
                bit_idx  <= 0;
                if (rx_sync == 1'b0)
                    state <= START;
            end
            START: begin
                if (baud_cnt == HALF - 1) begin
                    baud_cnt <= 0;
                    state    <= rx_sync ? IDLE : DATA;
                end
                else
                    baud_cnt <= baud_cnt + 1;
            end
            DATA: begin
                if (baud_cnt == CLKS_PER_BIT - 1) begin
                    baud_cnt <= 0;
                    shift    <= {rx_sync, shift[7:1]};
                    if (bit_idx == 3'd7)
                        state <= STOP;
                    else
                        bit_idx <= bit_idx + 1;
                end
                else
                    baud_cnt <= baud_cnt + 1;
            end
            STOP: begin
                if (baud_cnt == CLKS_PER_BIT - 1) begin
                    baud_cnt <= 0;
                    state    <= IDLE;
                    if (rx_sync) begin
                        data  <= shift;
                        valid <= 1'b1;
                    end
                end
                else
                    baud_cnt <= baud_cnt + 1;
            end
        endcase
    end
end
endmodule
