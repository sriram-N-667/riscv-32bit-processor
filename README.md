# RISC-V 32-bit Processor (RV32I) with 3-Stage Pipeline

A 32-bit RISC-V (RV32I) processor designed from scratch in Verilog, verified with self-checking testbenches, supported by a Python assembler, and targeted at the **Tang Nano 20K FPGA** (Gowin GW2AR-18C).

**Status:** in progress. Every finished block below has its own testbench and was pushed only after it passed.

**Project report:** [`docs/final_report.md`](docs/final_report.md) covers the design, verification, FPGA results and lessons learned in one document.

---

## Goals

- Design a complete RV32I processor in Verilog, block by block, with each block verified before integration.
- Build a single-cycle version first, then extend it to a 3-stage pipeline with forwarding and hazard handling.
- Write a Python assembler so real programs (Fibonacci, array sum) can run on the processor.
- Take the design through synthesis and place-and-route, and run it on real hardware with UART output.

---

## Architecture

### Pipeline stages

| Stage | Name | Blocks |
|---|---|---|
| 1 | Fetch | Next-PC logic, Program Counter, Instruction Memory |
| 2 | Decode | Instruction Decoder, Control Unit, Register File, Immediate Generator |
| 3 | Execute | ALU, Branch Unit, Data Memory, Writeback |

Two pipeline registers (`IF/ID` and `ID/EX`) separate the stages. A forwarding path sends the writeback result back to the decode stage, and a taken branch flushes both pipeline registers (2-cycle penalty).

```
   +-----------+   +--------------+   +--------------------------------+
   |  FETCH    |   |   DECODE     |   |            EXECUTE             |
   | Next PC   |   | Decoder      |   | ALU -> Data Memory -> Writeback|
   | PC        |-->| Control Unit |-->| Branch Unit                    |
   | Instr Mem |   | Register File|   |                                |
   +-----------+   | Imm Generator|   +--------------------------------+
        IF/ID      +--------------+        ID/EX         |
                                                         v
                                      writeback result -> Register File
                                      branch decision  -> Next PC (flush)
```

![3-stage pipelined datapath](docs/architecture/pipeline.svg)

[`docs/architecture.md`](docs/architecture.md) explains each stage and also has the single-cycle datapath and the board-level diagram (CPU, UART and debugger).

### Hardware blocks

| Block | File | Status |
|---|---|---|
| ALU (10 operations + flags) | `rtl/core/alu.v` | Done |
| Register File (32 x 32-bit, x0 hardwired to 0) | `rtl/core/register_file.v` | Done |
| Program Counter (reset and stall) | `rtl/core/program_counter.v` | Done |
| Immediate Generator (I, S, B, U, J formats) | `rtl/core/immediate_generator.v` | Done |
| Instruction Decoder | `rtl/core/instruction_decoder.v` | Done |
| Control Unit | `rtl/core/control_unit.v` | Done |
| Instruction Memory | `rtl/core/instruction_memory.v` | Done |
| Data Memory | `rtl/core/data_memory.v` | Done | 
| Branch Unit | `rtl/core/branch_unit.v` | Done |
| Next-PC Unit | `rtl/core/next_pc_unit.v` | Don |
| Writeback Unit | `rtl/core/writeback_unit.v` | Done |
| Top level, single-cycle | `rtl/core/riscv_top.v` | Done |
| IF/ID pipeline register (stall, flush to NOP) | `rtl/core/if_id_register.v` | Done |
| ID/EX pipeline register (15 signals, stall, flush to bubble) | `rtl/core/id_ex_register.v` | Done |
| Forwarding Unit (EX result to ID, x0 never forwarded) | `rtl/core/forwarding_unit.v` | Done |
| Hazard Unit (stall, flush, redirect; stall wins) | `rtl/core/hazard_unit.v` | Done |
| Pipeline Control (fetch-PC select: pc+4 or EX target) | `rtl/core/pipeline_control.v` | Done |
| Top level, 3-stage pipeline | `rtl/core/riscv_pipeline.v` | Done |

### Instruction set targeted

| Type | Instructions |
|---|---|
| R-type | `add`, `sub`, `and`, `or`, `xor`, `sll`, `srl`, `sra`, `slt`, `sltu` |
| I-type ALU | `addi` and the other immediate ALU instructions |
| Load / Store | `lw`, `sw` (byte and half-word access staged in later) |
| Branch | `beq`, `bne`, `blt`, `bge`, `bltu`, `bgeu` |
| Jump | `jal`, `jalr` |
| Upper immediate | `lui`, `auipc` |

The base set (`add`, `sub`, `addi`, `lw`, `sw`, `beq`, `bne`, `jal`) is implemented first and the rest are added in stages.

---

## Single-cycle vs pipeline

Both CPUs use the same blocks and run on the Tang Nano 20K, printing "Hello RISC-V!" over the UART. `testbench/integration/compare_tb.v` runs both on the same programs and checks that every register and data-memory word matches.

| | Single-cycle (`riscv_top.v`) | 3-stage pipeline (`riscv_pipeline.v`) |
|---|---|---|
| Fmax (Gowin, GW2AR-18) | 32.77 MHz | 39.97 MHz (+22%) |
| Critical path | instruction memory → register file (30.5 ns) | ID/EX → forwarding loop → ID/EX (25.0 ns) |
| Logic | 3382 (17%) | 3611 (18%) |
| Registers | 1050 | 1266 |
| Block RAM | 1 (instruction ROM) | 1 (instruction ROM) |

Both builds use the same RTL, with the register file built from flip-flops (about 1024 of the registers; see the Bug Log). The two pipeline registers add 216 more. Full details, including the critical paths, are in [`docs/synthesis_report.md`](docs/synthesis_report.md).

| Program | Single-cycle cycles | Pipeline cycles | Time at each CPU's Fmax |
|---|---|---|---|
| `test_program.hex` | 8 | 12 | 0.24 us vs 0.30 us |
| `fibonacci.s` | 66 | 90 | 2.01 us vs 2.25 us |
| `hazards.s` | 19 | 27 | 0.58 us vs 0.68 us |
| `upper.s` | 12 | 14 | 0.37 us vs 0.35 us |

The waveforms in [`docs/waveforms.md`](docs/waveforms.md) show forwarding, a branch flush and a UART stall cycle by cycle.

Every taken branch or jump costs the pipeline 2 extra cycles, because branches resolve in EX and the two instructions behind them are flushed. On the branch-heavy programs that penalty outweighs the 22% faster clock; on `upper.s`, which has only one taken jump, the faster clock wins. Resolving branches in ID, or adding branch prediction, is the next step to make the pipeline win.

---

## Program viewer and live board debugger

[`docs/program_viewer.html`](docs/program_viewer.html) steps through every test program cycle by cycle on both CPUs: the instruction in each pipeline stage, forwarding, branch flushes, register and memory writes, and the pipeline diagram. Open it in a browser; it works offline.

In **live mode** the pipeline data comes from the Tang Nano itself. A debug controller on the FPGA freezes the CPU, lets one clock edge through for each step command from the PC, and sends that cycle's state back over the USB UART. The page reads it with Web Serial (Chrome or Edge) and checks every cycle against the simulation. Details, packet format and test results: [`docs/live_board.md`](docs/live_board.md).

Rebuild the page after any change with `py scripts/make_viewer.py`.

---

## Project Progress

- [x] Understand RV32I architecture — 24/Nov/2026
- [x] Design and verify ALU — 27/Nov/2026 (22 tests passing)
- [x] Implement 32-bit Register File — 28/Nov/2026 (40 checks passing)
- [x] Tang Nano 20K blink test running on the board — 28/Nov/2026
- [x] Develop Program Counter — 29/Nov/2026 (10 checks passing)
- [x] Implement Instruction Decoder — 29/Nov/2026
- [x] Implement Immediate Generator — 29/Nov/2026
- [x] Implement Writeback Unit — 30/Nov/2026 (12 checks passing)
- [x] Develop Control Unit — 1/dec/2026(34 checks passing)
- [x] Implement instruction memory and data memory — 4/12/2026
- [x] Implement Branch Unit, Next-PC Unit and Writeback Unit — 4/12/2026
- [x] Integrate single-cycle datapath (`riscv_top.v`) — 6/12/2026
- [x] Write Python assembler (`scripts/asm.py`) — 5/12/2026
- [x] Processor-level test programs for all instruction types, each with hand-worked expected values, run on both CPUs in `compare_tb.v` (`alu_ops.s`, `branches.s`, `jumps.s`, `array_sum.s`, `upper.s`, `hazards.s`) — 11/12/2026
- [x] Run Fibonacci and array-sum programs in simulation (array sum = 126 over 8 words, both CPUs) — 11/12/2026
- [x] UART "hello" test on the Tang Nano 20K (`uart_tx.v`, 30-check testbench, `UUUU` received on the PC) — 7/12/2026
- [x] Single-cycle CPU running on the Tang Nano 20K with UART output (`tang_nano_20k_top.v`, prints "Hello RISC-V!") — 8/12/2026
- [x] Add 3-stage pipeline: IF/ID and ID/EX registers (8-check and 12-check testbenches) — 9/12/2026
- [x] Add forwarding unit, hazard unit and pipeline control (24, 16 and 8-check testbenches) — 10/12/2026
- [x] Pipelined CPU passes the same programs as the single-cycle CPU (`compare_tb.v`: 8 programs) — 10/12/2026
- [x] Pipelined CPU running on the Tang Nano 20K with UART output — 10/12/2026
- [x] LUI and AUIPC in both CPUs (ALU input-A mux; `upper.s`, 10 checks, added to `compare_tb.v`) — 11/12/2026
- [x] Synthesis report with Gowin: area, Fmax and critical path for both CPUs (`docs/synthesis_report.md`) — 11/12/2026
- [x] Gowin place-and-route report and bitstream for both CPUs (see Single-cycle vs pipeline) — 10/12/2026
- [x] Cycle-by-cycle program viewer for both CPUs (`trace_tb.v`, `scripts/make_viewer.py`, `docs/program_viewer.html`) — 12/12/2026
- [x] Live board debugger: `uart_rx.v` (17 checks), `debug_controller.v` (53 checks), trace bus on the pipeline, whole-board testbench with 0 mismatches over 4 programs, Web Serial live mode in the viewer — 12/12/2026
- [x] Live board debugger demonstrated on the Tang Nano 20K: Fibonacci stepped cycle by cycle from the browser — 12/12/2026
- [x] Pipeline waveforms for forwarding, branch flushes and the UART stall, drawn from simulation (`docs/waveforms.md`, `scripts/make_waveforms.py`) — 12/12/2026
- [x] Architecture diagrams for the pipeline, the single-cycle CPU and the board, labelled with the RTL signal names (`docs/architecture.md`, `scripts/make_diagrams.py`) — 12/12/2026
- [x] Final project report: design, verification results (402 unit checks, 8 programs), synthesis and performance, bug log, future work (`docs/final_report.md`) — 12/12/2026
- [ ] Interview practice — Planned

---

## Development Roadmap

1. **Unit blocks:** each block gets a self-checking testbench and is not connected to the processor until it passes.
2. **Single-cycle CPU:** integrate all blocks, run programs written with the Python assembler in simulation.
3. **FPGA bring-up:** run the single-cycle CPU on the Tang Nano 20K, printing results over UART.
4. **Pipeline:** convert to 3 stages, add forwarding and flush logic, and re-run the same test programs.
5. **Analysis and documentation:** synthesis and timing reports, waveforms, bug log and final report.

Possible future work: interrupts, memory-mapped peripherals, and an RTL-to-GDSII run with an open-source flow.

---

## Verification

- Every block has a self-checking testbench in `testbench/unit/`. The testbench applies inputs, compares every output with the expected value using `===`, and prints `PASS`/`FAIL` with a summary.
- Input changes are made away from the clock edge to avoid simulation races.
- A good testbench was confirmed by breaking the design on purpose and checking that the tests fail.
- Waveforms are saved to `simulation/waveforms/` and viewed in GTKWave.

### Running a simulation

From the repository root (PowerShell):

```
iverilog -g2012 -Wall -Wno-timescale -o simulation/alu_sim.vvp rtl/core/alu.v testbench/unit/alu_tb.v
vvp simulation/alu_sim.vvp
```

The same pattern works for every block, for example:

```
iverilog -g2012 -Wall -Wno-timescale -o simulation/rf_sim.vvp rtl/core/register_file.v testbench/unit/register_file_tb.v
vvp simulation/rf_sim.vvp

iverilog -g2012 -Wall -Wno-timescale -o simulation/pc_sim.vvp rtl/core/program_counter.v testbench/unit/program_counter_tb.v
vvp simulation/pc_sim.vvp

iverilog -g2012 -Wall -Wno-timescale -o simulation/imm_sim.vvp rtl/core/immediate_generator.v testbench/unit/immediate_generator_tb.v
vvp simulation/imm_sim.vvp

iverilog -g2012 -Wall -Wno-timescale -o simulation/dec_sim.vvp rtl/core/instruction_decoder.v testbench/unit/instruction_decoder_tb.v
vvp simulation/dec_sim.vvp
```

A passing run ends with `ALL TESTCASES PASSED`. To view waveforms: `gtkwave simulation/waveforms/<name>.vcd`.

---

## Bug Log

Real bugs found while building the blocks, and how they were fixed:

| Block | Bug | Fix |
|---|---|---|
| Register File | Read ports were written inside the clocked `always` block, so read data arrived one cycle late | Made the reads combinational with `assign` |
| ALU testbench | Expected flag arguments were in a different order from the test table, so 4 tests failed even though the ALU was correct | Matched the task argument order to the table |
| Program Counter testbench | `wire pc = 0;` added a second driver on `pc`, giving `X` in 7 tests | Removed the initial value so only the design drives the wire |
| Program Counter testbench | A task input declared without a width held only 1 bit, silently truncating the expected value | Gave the input an explicit `[31:0]` width |
| Tang Nano 20K bring-up | Place-and-route failed because the default I/O standard (LVCMOS18) conflicted with the board's 3.3 V banks | Set `IO_TYPE=LVCMOS33` and `BANK_VCCIO=3.3` in the constraint file |
| Pipelined CPU on Gowin | Synthesis hung at "Running inference" because Gowin tried to map the register file to RAM while its read addresses came from the IF/ID register (with reset, stall and flush) | Added `/* synthesis syn_ramstyle = "registers" */` to the register file so it is built from flip-flops |

---

## Hardware: Tang Nano 20K

| Item | Detail |
|---|---|
| FPGA | Gowin GW2AR-LV18QN88C8/I7 |
| Clock | 27 MHz on-board oscillator (pin 4) |
| I/O standard | LVCMOS33 (3.3 V banks) |
| Programming | USB-C, SRAM mode while testing |
| Output | LEDs, plus UART over the on-board USB debugger |

The first on-board test was an LED blink design, built with Gowin IDE and loaded in SRAM mode.

---

## Repository Structure

```
riscv-32bit-processor/
├── constraints/        FPGA pin and timing constraints
├── docs/               diagrams, reports, waveform screenshots
├── programs/           assembly test programs
├── rtl/
│   ├── core/           processor blocks (ALU, register file, PC, ...)
│   ├── fpga/           FPGA wrapper and board-specific files
│   └── peripherals/    UART and other peripherals
├── scripts/            helper scripts (assembler, run scripts)
├── simulation/         simulation outputs (logs, waveforms)
├── testbench/
│   ├── unit/           one testbench per block
│   ├── integration/    processor-level testbench
│   └── systemverilog/  advanced verification (planned)
├── verification/       verification plans and notes
├── LICENSE
└── README.md
```

---

## Development Environment

The project is first developed and verified entirely in simulation, then moved onto the FPGA.

| Tool | Purpose |
|---|---|
| Verilog / SystemVerilog | Hardware description |
| Icarus Verilog | RTL simulation |
| GTKWave | Waveform debugging |
| Gowin EDA (Education) | Synthesis, place-and-route, area and timing reports, bitstream generation, FPGA programming |
| Python | Assembler and test helpers |
| Git and GitHub | Version control |
| VS Code | Editor |

---

## Getting Started

```
git clone https://github.com/sriram-N-667/riscv-32bit-processor.git
cd riscv-32bit-processor
```

Install Icarus Verilog and GTKWave, then run any of the simulation commands above.

---

## License

See the `LICENSE` file.

The final objective is to implement a functional 32-bit RISC-V processor, verify its instruction execution through simulation, and demonstrate its operation on an FPGA.

This project is an ongoing exploration of digital design, computer architecture, RTL development, and FPGA implementation.
