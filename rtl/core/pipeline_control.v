module pipeline_control(
    input [31:0] pc,ex_target,
    input redirect,
    output [31:0] pc_next
);

assign pc_next=redirect?ex_target:pc+32'd4;

endmodule

