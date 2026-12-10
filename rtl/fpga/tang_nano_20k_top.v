module tang_nano_20k_top (      
    input        clk,                       
    input        uart_rx,                   
    output       uart_tx,                   
    output [5:0] led                        
);

 
    reg  [3:0] por_cnt = 0;
    wire       reset   = (por_cnt != 4'hF);
    always @(posedge clk)
        if (reset) por_cnt <= por_cnt + 1;



    wire io_we,busy;
    wire [31:0] io_addr,io_wdata;
    wire uart_store= io_we &&(io_addr ==32'hFFFFFF00);

    riscv_pipeline #(.INIT_FILE("D:/verilog codes/riscv-32bit-processor/programs/hello.hex")) cpu (
        .clk(clk),
        .reset(reset),
        .stall_in(uart_store && busy),
        .io_we(io_we),
        .io_addr(io_addr),
        .io_wdata(io_wdata)
    );

    uart_tx #(.CLKS_PER_BIT(234)) u_tx (    
        .clk   (clk),
        .reset (reset),
        .start (uart_store && !busy),             
        .data  (io_wdata[7:0]),                   
        .busy  (busy),
        .tx    (uart_tx)
    );

    assign led = 6'b111111;


endmodule
