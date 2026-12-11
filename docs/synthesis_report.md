# Synthesis report: single-cycle vs 3-stage pipeline

Area, maximum clock frequency and critical path for both CPUs, from Gowin EDA synthesis and place-and-route.

## Setup

| Item | Value |
|---|---|
| Tool | Gowin EDA V1.9.11.03 Education (GowinSynthesis + place-and-route) |
| Device | GW2AR-LV18QN88C8/I7 (Tang Nano 20K), 20,736 logic cells |
| Clock constraint | 27 MHz (37.037 ns), from `constraints/tang_nano_20k.sdc` |
| Top level | `rtl/fpga/tang_nano_20k_top.v` with `uart_tx`, running `programs/hello.hex` |
| RTL | the same commit for both builds; only the CPU instance in the board top differs (`riscv_top` or `riscv_pipeline`) |
| Register file | built from flip-flops in both (`syn_ramstyle = "registers"`, see the Bug Log in the README) |

Both builds were run from the Gowin command line (`gw_sh`) with the same settings, so the numbers compare like for like.

## Area

| Resource | Single-cycle | Pipeline | Difference |
|---|---|---|---|
| Logic (LUT + ALU + SSRAM) | 3382 (17%) | 3611 (18%) | +229 |
| LUTs | 2447 | 2630 | +183 |
| ALUs (carry-chain cells) | 167 | 213 | +46 |
| SSRAM (RAM16) | 128 | 128 | 0 |
| Registers (flip-flops) | 1050 (7%) | 1266 (9%) | +216 |
| CLS | 2497 (25%) | 2638 (26%) | +141 |
| Block RAM | 1 pROM (instruction memory) | 1 pROM (instruction memory) | 0 |

- About 1024 of the flip-flops in both designs are the register file (32 registers × 32 bits).
- The pipeline's extra 216 flip-flops are the IF/ID register (64 bits: pc, instruction) and the ID/EX register (about 150 bits: 16 control and data signals).
- Most of the extra 46 ALU cells are the new fetch-stage `pc + 4` adder in `pipeline_control`. `next_pc_unit` still has its own `pc + 4` and branch-target adders, now in the execute stage, so the pipeline has one more 32-bit adder than the single-cycle CPU.
- The 128 SSRAM cells hold the data memory (256 × 32 bits) in both designs.

## Timing

| | Single-cycle | Pipeline |
|---|---|---|
| Fmax | **32.77 MHz** | **39.97 MHz** (+22%) |
| Critical path delay | 30.52 ns | 25.02 ns |
| Logic levels on the critical path | 17 | 16 |
| Slack at 27 MHz | +6.52 ns | +12.02 ns |

Both designs meet the board's 27 MHz clock.

## Critical paths

**Single-cycle:** from the instruction memory (`u_imem`) to the register file (`u_rf`).

That is the whole datapath in one clock: fetch the instruction, decode it, read the registers, ALU, data memory, writeback mux, and back into the register file. This is the path pipelining is meant to break up.

**Pipeline:** from the ID/EX register (`u_idex/rs1_data_out`) back to the same register's input.

That path is the forwarding loop: ALU, data memory read, writeback mux, the forwarding mux in ID, and back into ID/EX. It is shorter than the single-cycle path because fetch and decode are no longer on it. It still includes the data memory, though, because the execute stage also does memory access and writeback (the README's 3-stage split). That is why the gain is 22% and not more.

Ways to raise the pipeline's Fmax further:
- Split memory access and writeback into their own stages (a 5-stage pipeline). This removes the data memory from the forwarding loop.
- Forward only the ALU result, and stall one cycle on a load that is used right away (a load-use stall). This takes the data memory off the forwarding path.

## Performance

Fmax alone does not decide speed: the pipeline needs more cycles, because every taken branch or jump costs 2 extra cycles. Run time = cycles ÷ Fmax:

| Program | Single-cycle | Pipeline | Faster |
|---|---|---|---|
| `test_program.hex` | 8 cycles, 0.24 us | 12 cycles, 0.30 us | single-cycle |
| `fibonacci.s` | 66 cycles, 2.01 us | 90 cycles, 2.25 us | single-cycle |
| `hazards.s` | 19 cycles, 0.58 us | 27 cycles, 0.68 us | single-cycle |
| `upper.s` | 12 cycles, 0.37 us | 14 cycles, 0.35 us | pipeline |

On these short, branch-heavy programs the 2-cycle branch penalty outweighs the 22% faster clock. `upper.s` has only one taken jump, so there the faster clock wins. Resolving branches in the decode stage (a 1-cycle penalty) or adding branch prediction would let the pipeline win on loops too.

## Why Gowin and not Yosys

The project plan named Yosys for synthesis reports. The Yosys build installed with MSYS2 on the development PC would not run ("permission denied"). Gowin's own synthesizer is also the one that builds the bitstream that runs on the board, so its reports describe the real hardware, including FPGA-specific resources such as BSRAM and SSRAM. Yosys remains an option for a technology-independent gate count later.

## Reproducing

For each CPU, put the board top, `uart_tx.v`, all of `rtl/core/*.v` and both constraint files in one folder, with the CPU instance in the board top set to `riscv_top` or `riscv_pipeline`. Then run `gw_sh run.tcl` with:

```tcl
set_device -name GW2AR-18C GW2AR-LV18QN88C8/I7
add_file <each .v, .cst and .sdc file>
set_option -top_module tang_nano_20k_top
set_option -output_base_name <name>
run all
```

The reports are written to `impl/pnr/<name>.rpt.txt` (area) and `impl/pnr/<name>.tr.html` (timing).

Fmax can move by a few percent between place-and-route runs and with small RTL changes. Earlier builds gave 33.33 MHz (single-cycle, register file in RAM) and 43.0 MHz (pipeline, before LUI/AUIPC). The numbers above come from one like-for-like build of the current RTL.
