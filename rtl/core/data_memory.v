module data_memory(
    input clk,
    input mem_write,mem_read,
    input [31:0] addr,
    input [31:0] write_data,
    output [31:0]read_data
);
parameter ADDR_BITS=8;
reg [31:0] mem[0:(1<<ADDR_BITS)-1];
integer i;

initial begin
  for(i=0;i<(1<<ADDR_BITS);i=i+1)begin
        mem[i]=32'b0;
  end
end

always@(posedge clk)begin
if(mem_write)
mem[addr[ADDR_BITS+1:2]]<=write_data;
end

assign read_data = mem_read ? mem[addr[ADDR_BITS+1:2]] : 32'b0;

endmodule


