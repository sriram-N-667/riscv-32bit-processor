// Milestone A: UART test on the Tang Nano 20K, no CPU.
// Sends 'U' (0x55) over the UART every 100 ms and blinks led[0]
// (the heartbeat) so you can tell the design is running.
module uart_hello_top #(
    parameter TICK_CLKS = 2_700_000        // 100 ms at 27 MHz; small value in simulation
) (
    input        clk,                       // 27 MHz, pin 4
    input        uart_rx,                   // pin 70, unused for now
    output       uart_tx,                   // pin 69 -> BL616 -> USB COM port
    output [5:0] led                        // pins 15-20, ACTIVE LOW
);

    // ---------------------------------------------------------- power-on reset
    // FPGA registers start at their initial value, so count 15 clocks
    // after power-up and hold everything in reset until then.
    reg  [3:0] por_cnt = 0;
    wire       reset   = (por_cnt != 4'hF);
    always @(posedge clk)
        if (reset) por_cnt <= por_cnt + 1;

    // ---------------------------------------------------------- 100 ms tick
    // Same pattern as baud_cnt in uart_tx, just counting further.
    // 2,699,999 needs 22 bits (2^21 = 2,097,152 is too small, 2^22 = 4,194,304 fits).
    reg  [21:0] tick_cnt = 0;
    wire        tick     = (tick_cnt == TICK_CLKS - 1);   // 1 for exactly one clock

    always @(posedge clk) begin
        if (reset || tick) tick_cnt <= 0;
        else               tick_cnt <= tick_cnt + 1;
    end

    // ---------------------------------------------------------- UART transmitter
    wire busy;

    uart_tx #(.CLKS_PER_BIT(234)) u_tx (    // 27,000,000 / 115,200 = 234
        .clk   (clk),
        .reset (reset),
        .start (tick && !busy),             // only start when it's time AND the UART is free
        .data  (8'h55),                     // 'U' = 01010101
        .busy  (busy),
        .tx    (uart_tx)
    );

    // ---------------------------------------------------------- heartbeat LED
    reg heartbeat = 0;
    always @(posedge clk) begin
        if (reset)     heartbeat <= 0;
        else if (tick) heartbeat <= ~heartbeat;   // flips every 100 ms
    end

    // Active low: 0 = on. led[0] blinks, led[5:1] stay off.
    assign led = {5'b11111, ~heartbeat};

endmodule
