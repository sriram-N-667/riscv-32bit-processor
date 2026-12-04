module instruction_memory(
input [31:0]addr,
output [31:0]instruction
);
parameter ADDR_BITS=8;
parameter INIT_FILE="programs/program.hex";
reg [31:0] mem [0:(1<<ADDR_BITS)-1];
integer i;

assign instruction=mem[addr[ADDR_BITS+1:2]];

initial begin
for(i=0;i < (1 << ADDR_BITS);i=i+1)begin
     mem[i] = 32'h00000013;
end
$readmemh(INIT_FILE, mem);
end
endmodule
