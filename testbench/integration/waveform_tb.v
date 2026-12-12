`timescale 1ns/1ps
module waveform_tb;
    parameter VCD = "simulation/waveforms/pipeline_hazards.vcd";

    reg clk = 0;
    always #5 clk = ~clk;

    reg         haz_reset = 1;
    reg  [15:0] haz_cycle = 0;
    riscv_pipeline #(.INIT_FILE("programs/hazards.hex")) u_haz (
        .clk(clk), .reset(haz_reset), .stall_in(1'b0),
        .io_we(), .io_addr(), .io_wdata(), .trace());

    always @(posedge clk) if (!haz_reset) haz_cycle <= haz_cycle + 1;

    wire        uart_line;
    wire [5:0]  led;
    reg  [15:0] board_cycle = 0;
    tang_nano_20k_top #(.INIT_FILE("programs/hello.hex"), .CLKS_PER_BIT(1)) u_board (
        .clk(clk), .uart_rx(1'b1), .uart_tx(uart_line), .led(led));

    always @(posedge clk) begin
        if (u_board.reset) board_cycle <= 1;
        else               board_cycle <= board_cycle + 1;
    end

    initial begin
        $dumpfile(VCD);
        $dumpvars(0, clk, haz_reset, haz_cycle, board_cycle, uart_line);
        $dumpvars(1, u_haz);
        $dumpvars(1, u_board);
        $dumpvars(1, u_board.cpu);
        repeat (2) @(negedge clk);
        haz_reset = 0;
        haz_cycle = 1;
        repeat (400) @(negedge clk);
        $finish;
    end
endmodule
