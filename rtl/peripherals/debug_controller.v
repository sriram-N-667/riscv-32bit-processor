// Debug controller: lets a PC step the CPU one clock cycle at a time over
// the UART and sends the pipeline's state after every step.
//
// Commands (one byte each):
//   'R'  enter debug mode, reset the CPU, send the packet for cycle 1
//   'S'  step: let exactly one clock edge through, then send the new packet
//   'P'  send the current packet again
//   'G'  leave debug mode: the CPU runs freely (power-up mode)
//
// Packet, 42 bytes, multi-byte fields LSB first:
//   0      0xA5 sync
//   1-4    cycle number (1 = first cycle after reset)
//   5-40   the CPU's 288-bit trace bus, byte 0 first
//   41     checksum: XOR of bytes 1-40
module debug_controller #(parameter TRACE_BYTES = 36)(
        input                      clk, reset,
        input      [7:0]           rx_data,
        input                      rx_valid,
        input                      tx_busy,
        input      [TRACE_BYTES*8-1:0] trace,
        output reg                 debug_mode,
        output                     cpu_freeze,
        output reg                 cpu_reset,
        output reg                 tx_start,
        output reg [7:0]           tx_data
);
localparam PAYLOAD = TRACE_BYTES + 4;
localparam LAST    = PAYLOAD + 1;

localparam IDLE = 3'd0, HOLD_RESET = 3'd1, STEP = 3'd2, LATCH = 3'd3,
           SEND = 3'd4, SEND_WAIT = 3'd5;

reg [2:0]  state;
reg [31:0] cycle;
reg [PAYLOAD*8-1:0] buffer;
reg [7:0]  checksum;
reg [7:0]  index;
reg [1:0]  reset_cnt;
reg        step_en;

assign cpu_freeze = debug_mode & ~step_en;

always @(posedge clk) begin
    if (reset) begin
        state      <= IDLE;
        debug_mode <= 1'b0;
        cpu_reset  <= 1'b0;
        step_en    <= 1'b0;
        tx_start   <= 1'b0;
        tx_data    <= 8'h00;
        cycle      <= 0;
        buffer     <= 0;
        checksum   <= 0;
        index      <= 0;
        reset_cnt  <= 0;
    end
    else begin
        tx_start <= 1'b0;
        step_en  <= 1'b0;
        case (state)
            IDLE: begin
                if (rx_valid) begin
                    case (rx_data)
                        "R": begin
                            debug_mode <= 1'b1;
                            cpu_reset  <= 1'b1;
                            reset_cnt  <= 2'd3;
                            state      <= HOLD_RESET;
                        end
                        "S": if (debug_mode) begin
                            step_en <= 1'b1;
                            state   <= STEP;
                        end
                        "P": if (debug_mode) state <= LATCH;
                        "G": debug_mode <= 1'b0;
                        default: ;
                    endcase
                end
            end
            HOLD_RESET: begin
                if (reset_cnt == 0) begin
                    cpu_reset <= 1'b0;
                    cycle     <= 1;
                    state     <= LATCH;
                end
                else
                    reset_cnt <= reset_cnt - 1;
            end
            STEP: begin
                cycle <= cycle + 1;
                state <= LATCH;
            end
            LATCH: begin
                buffer   <= {trace, cycle};
                checksum <= xor_bytes({trace, cycle});
                index    <= 0;
                state    <= SEND;
            end
            SEND: begin
                if (!tx_busy) begin
                    tx_start <= 1'b1;
                    if (index == 0)
                        tx_data <= 8'hA5;
                    else if (index == LAST)
                        tx_data <= checksum;
                    else begin
                        tx_data <= buffer[7:0];
                        buffer  <= buffer >> 8;
                    end
                    state <= SEND_WAIT;
                end
            end
            SEND_WAIT: begin
                if (index == LAST)
                    state <= IDLE;
                else begin
                    index <= index + 1;
                    state <= SEND;
                end
            end
            default: state <= IDLE;
        endcase
    end
end

function [7:0] xor_bytes(input [PAYLOAD*8-1:0] v);
    integer i;
    begin
        xor_bytes = 8'h00;
        for (i = 0; i < PAYLOAD; i = i + 1)
            xor_bytes = xor_bytes ^ v[i*8 +: 8];
    end
endfunction
endmodule
