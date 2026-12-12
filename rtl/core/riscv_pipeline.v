module riscv_pipeline(
    input clk,
    input reset,
    input stall_in,
    output io_we,
    output [31:0] io_addr,
    output [31:0] io_wdata,
    output [287:0] trace
    );

parameter INIT_FILE ="programs/test_program.hex";

wire stall, flush, redirect;

wire [31:0] pc, pc_next, instr_f;

wire [31:0] id_pc, id_instr;
wire [6:0]  opcode, funct7;
wire [4:0]  rd, rs1, rs2;
wire [2:0]  funct3;
wire [3:0]  alu_control;
wire [1:0]  result_src;
wire reg_write, alu_src, mem_read, mem_write, branch, jump, jalr;
wire [31:0] imm, rf_rd1, rf_rd2, id_rs1_data, id_rs2_data;
wire forward_a, forward_b;
wire [1:0] alu_a_src, ex_alu_a_src;
wire ex_reg_write, ex_alu_src, ex_mem_read, ex_mem_write, ex_branch, ex_jump, ex_jalr;
wire [3:0]  ex_alu_control;
wire [1:0]  ex_result_src;
wire [2:0]  ex_funct3;
wire [31:0] ex_pc, ex_rs1_data, ex_rs2_data, ex_imm;
wire [4:0]  ex_rd;
wire [31:0] alu_a,alu_b, alu_result, mem_data, wb_data, ex_target, ex_pc_plus4;
wire ex_branch_taken;
wire ze_fg, ng_fg, ov_fg, ca_fg;

pipeline_control u_pctl(.pc(pc),.ex_target(ex_target),.redirect(redirect),.pc_next(pc_next));
program_counter u_pc(.clk(clk),.reset(reset),.stall(stall),.next_pc(pc_next),.pc(pc));
instruction_memory #(.INIT_FILE(INIT_FILE)) u_imem (.addr(pc),.instruction(instr_f));

if_id_register u_ifid(.clk(clk),.reset(reset),.stall(stall),.flush(flush),
                      .pc_in(pc),.instr_in(instr_f),.pc_out(id_pc),.instr_out(id_instr));

instruction_decoder u_dec(.instruction(id_instr),.opcode(opcode),.rd(rd),.funct3(funct3),.rs1(rs1),.rs2(rs2),.funct7(funct7));
control_unit u_ctrl(.opcode(opcode),.funct3(funct3),.funct7(funct7),.reg_write(reg_write),.alu_src(alu_src),.alu_control(alu_control),
                    .mem_read(mem_read),.mem_write(mem_write),.result_src(result_src),.branch(branch),.jump(jump),.jalr(jalr),
                    .alu_a_src(alu_a_src));
immediate_generator u_imm(.instruction(id_instr),.imm(imm));
register_file u_rf(.clk(clk),.clear(reset),.reg_write(ex_reg_write & ~stall),.rd(ex_rd),.rs1(rs1),.rs2(rs2),.write_data(wb_data),
                   .read_data1(rf_rd1),.read_data2(rf_rd2));
forwarding_unit u_fwd(.id_rs1(rs1),.id_rs2(rs2),.ex_rd(ex_rd),.ex_reg_write(ex_reg_write),
                      .forward_a(forward_a),.forward_b(forward_b));
assign id_rs1_data = forward_a ? wb_data : rf_rd1;
assign id_rs2_data = forward_b ? wb_data : rf_rd2;

id_ex_register u_idex(.clk(clk),.reset(reset),.stall(stall),.flush(flush),
    .reg_write_in(reg_write),.alu_src_in(alu_src),.alu_control_in(alu_control),
    .mem_read_in(mem_read),.mem_write_in(mem_write),.result_src_in(result_src),
    .branch_in(branch),.jump_in(jump),.jalr_in(jalr),.funct3_in(funct3),
    .pc_in(id_pc),.rs1_data_in(id_rs1_data),.rs2_data_in(id_rs2_data),.imm_in(imm),.rd_in(rd),
    .reg_write_out(ex_reg_write),.alu_src_out(ex_alu_src),.alu_control_out(ex_alu_control),
    .mem_read_out(ex_mem_read),.mem_write_out(ex_mem_write),.result_src_out(ex_result_src),
    .branch_out(ex_branch),.jump_out(ex_jump),.jalr_out(ex_jalr),.funct3_out(ex_funct3),
    .pc_out(ex_pc),.rs1_data_out(ex_rs1_data),.rs2_data_out(ex_rs2_data),.imm_out(ex_imm),.rd_out(ex_rd),
    .alu_a_src_in(alu_a_src),.alu_a_src_out(ex_alu_a_src));
assign alu_b = ex_alu_src ? ex_imm : ex_rs2_data;
assign alu_a = (ex_alu_a_src == 2'b01) ? ex_pc :
               (ex_alu_a_src == 2'b10) ? 32'b0 :
                                         ex_rs1_data;
alu u_alu(.a(alu_a),.b(alu_b),.operator(ex_alu_control),.ze_fg(ze_fg),.ng_fg(ng_fg),.ov_fg(ov_fg),.ca_fg(ca_fg),.y(alu_result));
branch_unit u_br(.rs1_data(ex_rs1_data),.rs2_data(ex_rs2_data),.funct3(ex_funct3),.branch(ex_branch),.branch_taken(ex_branch_taken));
next_pc_unit u_npc(.pc(ex_pc),.imm(ex_imm),.rs1_data(ex_rs1_data),.branch_taken(ex_branch_taken),.jump(ex_jump),.jalr(ex_jalr),
                   .next_pc(ex_target),.pc_plus4(ex_pc_plus4));
data_memory u_dmem(.clk(clk),.mem_read(ex_mem_read),.mem_write(ex_mem_write & ~alu_result[31] & ~stall),
                   .addr(alu_result),.write_data(ex_rs2_data),.read_data(mem_data));
writeback_unit u_wb(.alu_result(alu_result),.mem_data(mem_data),.pc_plus4(ex_pc_plus4),.result_src(ex_result_src),.write_data(wb_data));

hazard_unit u_haz(.stall_in(stall_in),.ex_branch_taken(ex_branch_taken),.ex_jump(ex_jump),
                  .stall(stall),.flush(flush),.redirect(redirect));

assign io_we    = ex_mem_write & alu_result[31];
assign io_addr  = alu_result;
assign io_wdata = ex_rs2_data;

wire [7:0] trace_flags = {ex_jump, ex_mem_write & alu_result[31], ex_branch, ex_mem_write, ex_reg_write,
                          ex_branch_taken | ex_jump, forward_b, forward_a};
assign trace = {ex_target, ex_rs2_data, alu_result, wb_data,
                3'b0, rs2, 3'b0, rs1, 3'b0, ex_rd, trace_flags,
                ex_pc, id_pc, instr_f, pc};

endmodule