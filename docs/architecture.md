# Architecture

Three diagrams of the design, drawn by `scripts/make_diagrams.py`. Every block is labelled with its
Verilog module and every wire with the signal name used in the RTL, so you can check each picture
against the code. Rebuild them after changing the design:

```powershell
py scripts/make_diagrams.py
```

## 3-stage pipeline (`rtl/core/riscv_pipeline.v`)

![3-stage pipelined datapath](architecture/pipeline.svg)

| Stage | What happens | Blocks |
|---|---|---|
| IF | The PC reads the instruction ROM. `pipeline_control` picks `pc + 4` or, after a taken branch or jump, `ex_target`. | `program_counter`, `instruction_memory`, `pipeline_control` |
| ID | The instruction is decoded and both source registers are read. The forwarding muxes replace a stale register value with `wb_data` when EX is about to write that register. | `instruction_decoder`, `control_unit`, `register_file`, `immediate_generator`, `forwarding_unit` |
| EX | The ALU runs, data memory is read or written, the writeback value is chosen and written to the register file at the clock edge. Branches and jumps resolve here. | `alu`, `data_memory`, `writeback_unit`, `branch_unit`, `next_pc_unit`, `hazard_unit` |

What the coloured paths do:
- **Forwarding (pink).** The register file is written at the end of EX, so the instruction in ID
  would read the old value. `forwarding_unit` checks `ex_reg_write && ex_rd != 0 && ex_rd == rs`
  and selects `wb_data` instead. Data memory is read in EX, so a load result can be forwarded too
  and the pipeline never stalls on a load.
- **Redirect and flush (red).** A taken branch or a jump in EX sends `ex_target` to the fetch mux.
  `hazard_unit` clears IF/ID to a NOP and ID/EX to a bubble, throwing away the two instructions
  fetched after it. That costs 2 cycles per taken branch or jump.
- **Stall (orange).** `stall_in` holds the PC, IF/ID and ID/EX and blocks the register-file and
  data-memory writes. On the board it is raised while the UART is busy, or by the debugger. Stall
  wins over flush.

The [waveforms](waveforms.md) show these three cases cycle by cycle.

## Single-cycle (`rtl/core/riscv_top.v`)

![Single-cycle datapath](architecture/single_cycle.svg)

The same blocks without pipeline registers: each instruction goes from the PC through the ALU and
memory and back to the register file in one clock cycle. `next_pc_unit` picks the next PC directly,
so there is nothing to forward or flush. The cost is one long critical path. The single-cycle CPU
closes at 32.77 MHz against 39.97 MHz for the pipeline (see the [synthesis report](synthesis_report.md)).

## On the board (`rtl/fpga/tang_nano_20k_top.v`)

![Board top level](architecture/board.svg)

- A store to `0xFFFFFF00` sends the low byte through `uart_tx` to the board's USB-UART chip. If the
  transmitter is busy, the CPU is stalled until it is free.
- `uart_rx` and `debug_controller` let a computer take control. `R` resets the CPU into debug mode,
  `S` runs exactly one clock cycle, `P` sends a 42-byte packet with the 288-bit trace of the
  pipeline's state, and `G` returns to normal running. In debug mode the transmitter is used for the
  packets, and LED 0 lights.
- See [live_board.md](live_board.md) for the packet format and how to use it from
  `program_viewer.html`.
