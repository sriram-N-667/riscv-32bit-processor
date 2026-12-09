module hazard_unit(
    input stall_in,ex_branch_taken,ex_jump,
    output reg stall,flush,redirect
);

always@(*)begin
stall=0;flush=0;redirect=0;
stall=stall_in;
if ((ex_branch_taken || ex_jump) && !stall_in) begin redirect=1; flush=1; end
end
endmodule