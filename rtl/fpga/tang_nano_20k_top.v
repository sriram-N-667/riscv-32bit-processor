module tang_nano_20k_top #(
    parameter INIT_FILE    = "D:/verilog codes/riscv-32bit-processor/programs/hello.hex",
    parameter CLKS_PER_BIT = 234
)(
    input        clk,
    input        uart_rx,
    output       uart_tx,
    output [5:0] led
);

    reg  [3:0] por_cnt = 0;
    wire       reset   = (por_cnt != 4'hF);
    always @(posedge clk)
        if (reset) por_cnt <= por_cnt + 1;

    wire        io_we, busy;
    wire [31:0] io_addr, io_wdata;
    wire [287:0] trace;
    wire        uart_store = io_we && (io_addr == 32'hFFFFFF00);

    wire [7:0]  rx_data;
    wire        rx_valid;
    wire        debug_mode, cpu_freeze, cpu_reset, dbg_start;
    wire [7:0]  dbg_data;

    riscv_pipeline #(.INIT_FILE(INIT_FILE)) cpu (
        .clk(clk),
        .reset(reset | cpu_reset),
        .stall_in(debug_mode ? cpu_freeze : (uart_store && busy)),
        .io_we(io_we),
        .io_addr(io_addr),
        .io_wdata(io_wdata),
        .trace(trace)
    );

    uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_rx (
        .clk   (clk),
        .reset (reset),
        .rx    (uart_rx),
        .data  (rx_data),
        .valid (rx_valid)
    );

    debug_controller u_dbg (
        .clk        (clk),
        .reset      (reset),
        .rx_data    (rx_data),
        .rx_valid   (rx_valid),
        .tx_busy    (busy),
        .trace      (trace),
        .debug_mode (debug_mode),
        .cpu_freeze (cpu_freeze),
        .cpu_reset  (cpu_reset),
        .tx_start   (dbg_start),
        .tx_data    (dbg_data)
    );

    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_tx (
        .clk   (clk),
        .reset (reset),
        .start (debug_mode ? dbg_start : (uart_store && !busy)),
        .data  (debug_mode ? dbg_data  : io_wdata[7:0]),
        .busy  (busy),
        .tx    (uart_tx)
    );

    assign led = {5'b11111, ~debug_mode};

endmodule
