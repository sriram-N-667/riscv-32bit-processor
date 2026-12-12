module riscv_top(
    input clk,
    input reset,
    input stall_in,
    output io_we,
    output [31:0] io_addr,
    output [31:0] io_wdata
    );
parameter INIT_FILE ="programs/test_program.hex";

wire [31:0] pc, next_pc, pc_plus4, instruction, imm;
wire [31:0] read_data1, read_data2, alu_b, alu_result, mem_data, wb_data;
wire [6:0] opcode,funct7;
wire [4:0] rd, rs1, rs2;
wire [2:0] funct3;
wire [3:0] alu_control;
wire [1:0] result_src;
wire reg_write, alu_src, mem_write, mem_read, branch, jump, jalr, branch_taken;
wire ze_fg, ng_fg, ov_fg, ca_fg;
wire [1:0] alu_a_src;
wire [31:0] alu_a;

program_counter u_pc(.clk(clk),.reset(reset),.stall(stall_in),.next_pc(next_pc),.pc(pc));
instruction_memory #(.INIT_FILE(INIT_FILE)) u_imem (.addr(pc),.instruction(instruction));
instruction_decoder u_dec(.instruction(instruction),.opcode(opcode),.rd(rd),.funct3(funct3),.rs1(rs1),.rs2(rs2),.funct7(funct7));
control_unit u_ctrl(.opcode(opcode),.funct3(funct3),.funct7(funct7),.reg_write(reg_write),.alu_src(alu_src),.alu_control(alu_control),
                    .mem_read(mem_read),.mem_write(mem_write),.result_src(result_src),.branch(branch),.jump(jump),.jalr(jalr),.alu_a_src(alu_a_src));
register_file u_rf(.clk(clk),.clear(1'b0),.reg_write(reg_write),.rd(rd),.rs1(rs1),.rs2(rs2),.write_data(wb_data),.read_data1(read_data1),
                   .read_data2(read_data2));
immediate_generator u_imm(.instruction(instruction),.imm(imm));
assign alu_b = alu_src ? imm : read_data2;
alu u_alu(.a(alu_a),.b(alu_b),.operator(alu_control),.ze_fg(ze_fg),.ng_fg(ng_fg),.ov_fg(ov_fg),.ca_fg(ca_fg),.y(alu_result));
branch_unit u_br(.rs1_data(read_data1),.rs2_data(read_data2),.funct3(funct3),.branch(branch),.branch_taken(branch_taken));
next_pc_unit u_npc (.pc(pc),.imm(imm),.rs1_data(read_data1),.branch_taken(branch_taken),.jump(jump),.jalr(jalr),.next_pc(next_pc),.
                    pc_plus4(pc_plus4));
data_memory u_dmem(.clk(clk),.mem_read(mem_read),.mem_write(mem_write & ~alu_result[31]),.addr(alu_result),.write_data(read_data2),.read_data(mem_data));
writeback_unit u_wb(.alu_result(alu_result),.mem_data(mem_data),.pc_plus4(pc_plus4),.result_src(result_src),.write_data(wb_data));

assign io_we=(mem_write & alu_result[31]);
assign io_addr=alu_result;
assign io_wdata=read_data2;
assign alu_a = (alu_a_src == 2'b01) ? pc :(alu_a_src == 2'b10) ? 32'b0 :read_data1;

endmodule 