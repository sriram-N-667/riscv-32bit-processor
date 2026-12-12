# Design and FPGA Implementation of a 32-bit RISC-V (RV32I) Processor with a 3-Stage Pipeline

**Project report**

| | |
|---|---|
| Submitted by | Sriram N, 2116250801462|
| Programme | ECE, II year |
| Institution | Rajalakshmi engineering college|
| Period | 24 November 2026 – 12 December 2026 |
| Source code | https://github.com/sriram-N-667/riscv-32bit-processor |

---

## Abstract

This project designs a 32-bit RISC-V processor for the RV32I base instruction set in Verilog, verifies
it in simulation, and runs it on a Tang Nano 20K FPGA board (Gowin GW2AR-18). Two versions were
built from the same Verilog blocks: a single-cycle CPU, and a 3-stage pipelined CPU
(fetch, decode, execute) with data forwarding, branch flushing and an external stall input.

Every block was checked by its own self-checking testbench before it was connected: 19 unit
testbenches with 402 checks, all passing. At the processor level, a comparison testbench runs
8 assembly programs on both CPUs and checks that every register and data-memory word matches the
hand-worked expected values. The programs cover every instruction type, data hazards, Fibonacci and
an array sum. A small Python assembler turns the programs into memory images.

On the FPGA the single-cycle CPU closes timing at 32.77 MHz and the pipeline at 39.97 MHz (22%
faster), using 17% and 18% of the device's logic. Both run at the board's 27 MHz clock and print
"Hello RISC-V!" through a memory-mapped UART. A hardware debugger was added on the FPGA: it lets a
web page freeze the processor, step it one clock cycle at a time, and read back the state of every
pipeline stage. Fibonacci was stepped cycle by cycle on the real board and matched the simulation
on every cycle.

**Keywords:** RISC-V, RV32I, pipelining, data hazards, forwarding, Verilog, FPGA, UART, hardware debugging.

---

## Contents

1. [Introduction](#1-introduction)
2. [Background](#2-background)
3. [System design](#3-system-design)
4. [Implementation](#4-implementation)
5. [Verification](#5-verification)
6. [Results](#6-results)
7. [Problems found and how they were solved](#7-problems-found-and-how-they-were-solved)
8. [Conclusion and future work](#8-conclusion-and-future-work)
9. [References](#9-references)
10. [Appendix: reproducing the results](#appendix-reproducing-the-results)

---

## 1. Introduction

### 1.1 Motivation

A processor is the clearest example of how digital design, computer architecture and verification
fit together. RISC-V is an open instruction set: its specification is free, its base integer set
is small enough to implement completely, and it is now used in industry, from microcontrollers to
data-centre chips. Building a RISC-V core from scratch, instead of using an existing one, means
every design decision has to be understood: how instructions are encoded, how the datapath executes
them, and what goes wrong when instructions overlap in a pipeline.

### 1.2 Objectives

1. Design a complete RV32I processor in Verilog, one block at a time, verifying each block before
   integration.
2. Build a single-cycle version first, then convert it to a 3-stage pipeline with forwarding and
   hazard handling.
3. Write a Python assembler so that real programs (Fibonacci, array sum) can run on the processor.
4. Take both designs through synthesis and place-and-route, compare their area and speed, and run
   them on real hardware with UART output.
5. Document the design with diagrams, waveforms and reports.

### 1.3 Scope

| Included | Not included |
|---|---|
| RV32I integer instructions: arithmetic, logic, shifts, compares, loads and stores, branches, jumps, `lui`, `auipc` | `fence`, `ecall`, `ebreak`, CSRs, interrupts and exceptions |
| Word (32-bit) loads and stores | Byte and half-word memory access: `lb`, `lh`, `lbu`, `lhu`, `sb`, `sh` are decoded but access a whole word |
| 256 × 32-bit instruction ROM and 256 × 32-bit data RAM on the FPGA | Caches, external memory |
| Memory-mapped UART output, on-chip debugger | Operating system support, privilege modes |

### 1.4 Tools and hardware

| Tool / item | Use |
|---|---|
| Verilog (IEEE 1364-2005) | Hardware description |
| Icarus Verilog 12 | Simulation (`iverilog`, `vvp`) |
| GTKWave | Waveform debugging |
| Gowin EDA V1.9.11.03 Education | Synthesis, place-and-route, timing reports, bitstream, programming |
| Python 3 | Assembler, waveform, diagram and viewer generators |
| Git and GitHub | Version control (53 commits, one branch and pull request per feature) |
| Sipeed Tang Nano 20K | Gowin GW2AR-LV18QN88C8/I7 FPGA (20,736 logic cells), 27 MHz oscillator, on-board USB-UART (BL616) |

---

## 2. Background

### 2.1 The RV32I instruction set

RV32I is the 32-bit base integer instruction set of RISC-V. It has 32 general-purpose registers
`x0`–`x31`, each 32 bits wide; `x0` always reads as zero. All instructions are 32 bits long, and
there are six encoding formats. The source registers `rs1` and `rs2` and the destination `rd` are
always in the same bit positions, which keeps the decoder simple.

| Format | Used for | Fields (bit 31 → bit 0) |
|---|---|---|
| R | register–register ALU | funct7 · rs2 · rs1 · funct3 · rd · opcode |
| I | ALU with immediate, loads, `jalr` | imm[11:0] · rs1 · funct3 · rd · opcode |
| S | stores | imm[11:5] · rs2 · rs1 · funct3 · imm[4:0] · opcode |
| B | conditional branches | imm[12,10:5] · rs2 · rs1 · funct3 · imm[4:1,11] · opcode |
| U | `lui`, `auipc` | imm[31:12] · rd · opcode |
| J | `jal` | imm[20,10:1,11,19:12] · rd · opcode |

The immediate bits are scattered in the S, B and J formats so that the sign bit is always bit 31
and most bits stay in the same place across formats. The immediate generator undoes this
scattering.

### 2.2 Single-cycle and pipelined processors

In a **single-cycle** processor, each instruction is fetched, decoded, executed and written back in
one clock cycle. The design is simple, but the clock period must cover the slowest instruction's
whole path, from instruction memory through the ALU and data memory and back to the register file.

A **pipelined** processor splits that path into stages separated by registers, and works on several
instructions at once, one per stage. The clock period only has to cover the slowest stage, so the
clock can be faster. The cost is that instructions now overlap, which creates **hazards**:

- **Data hazard:** an instruction needs a register that an earlier instruction, still in the
  pipeline, has not written yet. It is solved by **forwarding**, which sends the new value straight
  to the instruction that needs it, or by stalling.
- **Control hazard:** by the time a branch is resolved, the instructions after it have already been
  fetched. If the branch is taken they are wrong, and they must be **flushed** (discarded).
- **Structural hazard:** two stages need the same hardware at once. This design avoids them by
  using separate instruction and data memories.

### 2.3 FPGAs

A field-programmable gate array contains lookup tables (LUTs), flip-flops, carry chains, block
RAM and programmable routing. A synthesis tool maps the Verilog design onto these resources;
place-and-route assigns them to physical locations and reports the maximum clock frequency (Fmax)
from the slowest path, the *critical path*. The Tang Nano 20K's GW2AR-18 has 20,736 logic cells,
which is plenty for an RV32I core with room for debug logic.

---

## 3. System design

### 3.1 Hardware blocks

Both processors are built from the same blocks, each in its own file in `rtl/core/`:

| Block | Function |
|---|---|
| `alu.v` | 10 operations (add, sub, and, or, xor, sll, srl, sra, slt, sltu) and zero, negative, overflow and carry flags |
| `register_file.v` | 32 × 32-bit registers, two combinational read ports, one write port, `x0` always zero, clear input for the debugger |
| `program_counter.v` | PC register with reset and stall |
| `instruction_memory.v` | 256-word instruction ROM loaded from a hex file |
| `instruction_decoder.v` | splits an instruction into opcode, rd, funct3, rs1, rs2, funct7 |
| `immediate_generator.v` | builds the sign-extended immediate for the I, S, B, U and J formats |
| `control_unit.v` | decodes the opcode and function fields into 10 control signals |
| `branch_unit.v` | evaluates `beq`, `bne`, `blt`, `bge`, `bltu`, `bgeu` |
| `next_pc_unit.v` | computes `pc + 4`, the branch / `jal` target `pc + imm`, and the `jalr` target `(rs1 + imm) & ~1` |
| `data_memory.v` | 256-word data RAM, synchronous write, combinational read |
| `writeback_unit.v` | picks the value written to `rd`: ALU result, memory data or `pc + 4` |
| `if_id_register.v` | IF/ID pipeline register (pc, instruction); stall holds it, flush loads a NOP |
| `id_ex_register.v` | ID/EX pipeline register (16 fields, 151 bits); stall holds it, flush loads a bubble |
| `forwarding_unit.v` | detects when ID needs a register EX is writing |
| `hazard_unit.v` | combines branch, jump and stall into stall, flush and redirect; stall wins over flush |
| `pipeline_control.v` | chooses the fetch PC: `pc + 4` or the EX target |
| `riscv_top.v` | single-cycle top level |
| `riscv_pipeline.v` | 3-stage pipeline top level |

The control unit drives the datapath with these signals:

| Signal | Meaning |
|---|---|
| `reg_write` | write `rd` |
| `alu_src` | ALU input B: `rs2` (0) or immediate (1) |
| `alu_a_src` | ALU input A: `rs1`, `pc` (`auipc`) or 0 (`lui`) |
| `alu_control` | ALU operation (4 bits) |
| `mem_read`, `mem_write` | load, store |
| `result_src` | writeback: ALU, memory or `pc + 4` |
| `branch`, `jump`, `jalr` | instruction class for next-PC selection |

### 3.2 Single-cycle datapath

![Single-cycle datapath](architecture/single_cycle.svg)

The PC addresses the instruction ROM; the instruction is decoded, both registers are read, and the
ALU, data memory and writeback mux all work within the same clock cycle. `next_pc_unit` picks the
next PC (`pc + 4`, branch target or jump target), which is loaded at the next clock edge together
with the register-file write.

### 3.3 3-stage pipeline

![3-stage pipelined datapath](architecture/pipeline.svg)

| Stage | Work done |
|---|---|
| **IF** (fetch) | Read the instruction at the PC; `pipeline_control` selects `pc + 4` or the redirect target |
| **ID** (decode) | Decode, generate control signals and the immediate, read registers, apply forwarding |
| **EX** (execute) | ALU, branch decision, data memory access, writeback to the register file |

Three stages were chosen instead of the textbook five because the memories on the FPGA are small
and fast. Doing memory access and writeback in EX keeps the hazard logic simple: there is only one
instruction ahead of ID that can be writing a register.

**Data hazards: forwarding.** The register file is written at the end of EX, so an instruction in
ID that reads the register being written would get the old value. The forwarding unit compares ID's
`rs1` and `rs2` with EX's destination:

```
forward_a = ex_reg_write && (ex_rd != 0) && (ex_rd == id_rs1)
forward_b = ex_reg_write && (ex_rd != 0) && (ex_rd == id_rs2)
```

When a condition is true, the mux in front of ID/EX takes `wb_data`, the value EX is about to write,
instead of the register-file output. `x0` is never forwarded. Because data memory is read inside EX,
`wb_data` already holds a load's result, so this pipeline needs **no load-use stall**.

**Control hazards: flushing.** Branches and jumps resolve in EX. By then the next two instructions
are already in IF and ID. On a taken branch or a jump, the hazard unit:
1. redirects fetch to `ex_target`;
2. flushes IF/ID to a NOP and ID/EX to a bubble.

This costs 2 cycles per taken branch or jump. A branch that is not taken costs nothing, because the
pipeline already fetched the correct next instruction.

**External stall.** `stall_in` holds the PC, IF/ID and ID/EX, and blocks the register-file and
data-memory writes, so the instruction in EX repeats without side effects. It is used when the UART
is busy, and by the debugger. If a stall and a flush occur together the stall wins, so the branch
is not lost.

### 3.4 Memory map

| Address | Use |
|---|---|
| Instruction ROM, word index `pc[9:2]` | program (256 instructions) |
| `0x00000000`–`0x000003FF` | data RAM (256 words) |
| any address with bit 31 = 1 | I/O: the store does not write data RAM and raises `io_we` instead |
| `0xFFFFFF00` | UART transmit: a store sends the low byte |

Programs end with a jump to itself (`j .`). The testbenches and the debugger detect this halt
loop as a jump whose target equals its own address.

### 3.5 Board-level design

![Board-level design](architecture/board.svg)

`rtl/fpga/tang_nano_20k_top.v` connects the pipelined CPU to the board:
- **Power-on reset:** a 4-bit counter holds the CPU in reset for the first 15 clocks after configuration.
- **UART output:** a store to `0xFFFFFF00` starts `uart_tx` (115200 baud, 8N1, 234 clocks per bit
  at 27 MHz). If the transmitter is still busy, `stall_in` freezes the CPU until it is free, so
  programs can print strings without polling.
- **Debugger:** `uart_rx` receives commands from the PC and `debug_controller` acts on them, as
  described in section 4.4. LED 0 lights in debug mode.

---

## 4. Implementation

### 4.1 Design method

The project followed a bottom-up flow: write one block, write its self-checking testbench, fix it
until every check passes, commit it, and only then connect it to the rest. The single-cycle CPU was
integrated and run on the FPGA first. The pipeline reused the same blocks and added the pipeline
registers, the forwarding and hazard units and pipeline control. Each feature was developed on its
own Git branch and merged through a pull request.

Coding rules used throughout:
- combinational logic in `always @(*)` or `assign`, sequential logic in `always @(posedge clk)` with
  non-blocking assignments;
- every case statement has a default, so no latches are inferred;
- the design compiles warning-free with `iverilog -Wall`.

### 4.2 Python assembler

`scripts/asm.py` (314 lines) converts assembly to the hex format read by `$readmemh`. It is a
two-pass assembler: the first pass collects labels, the second encodes the instructions. It
supports:
- all RV32I R, I, S, B, U and J instructions;
- ABI register names (`zero`, `ra`, `sp`, `a0`, `t0`, …);
- the pseudo-instructions `nop`, `li`, `mv`, `not`, `neg`, `j`, `jr`, `ret`, `call`, `beqz`,
  `bnez`, `bgt` and `ble`.

`li` with a large constant expands to `lui` + `addi`, with the carry correction for a negative low
part.

### 4.3 FPGA flow

The Verilog, the pin constraints (`constraints/tang_nano_20k.cst`: clock on pin 4, UART TX/RX on
pins 69/70, LEDs, all LVCMOS33) and a 27 MHz timing constraint (`tang_nano_20k.sdc`) are built
with Gowin EDA. The bitstream is loaded into the FPGA's SRAM over USB-C. Output is read with a
serial terminal at 115200 baud, or with the project's web page.

### 4.4 Program viewer and live board debugger

To make the pipeline's behaviour visible, two tools were added:

- **Program viewer** (`docs/program_viewer.html`, built by `scripts/make_viewer.py` from a
  simulation trace). It steps any test program cycle by cycle on both CPUs and shows:
  - the instruction in each stage;
  - forwarding and flushes;
  - register and memory writes;
  - a pipeline diagram.
- **Live board debugger.** The pipeline exports a 288-bit *trace bus* (PCs and instructions of all
  stages, forwarding and flush flags, register numbers, ALU and writeback values, branch target).
  `debug_controller.v` accepts four one-byte commands over the UART:

  | Command | Action |
  |---|---|
  | `R` | reset the CPU into debug mode, frozen |
  | `S` | let exactly one clock edge through to the CPU |
  | `P` | send a 42-byte packet: header `0xA5`, 4-byte cycle count, 36-byte trace, XOR checksum |
  | `G` | leave debug mode and run freely |

  The viewer's *Live board* mode talks to the board through the browser's Web Serial API. It
  checks every received cycle against the simulation trace and marks any cycle that differs.

---

## 5. Verification

### 5.1 Method

- **Self-checking testbenches.** Every testbench applies inputs, compares each output with the
  expected value using `===` (so `X` and `Z` fail), and prints a PASS/FAIL count. A passing run
  ends with `ALL TESTCASES PASSED`.
- **No race conditions.** Inputs change away from the clock edge.
- **Testing the tests.** Testbenches were checked by breaking the design on purpose and confirming
  that the tests fail.
- **Hand-worked expected values.** Processor-level expected values were worked out by hand from the
  assembly source, not copied from the simulator's output.

### 5.2 Unit testbenches

All 19 unit testbenches were re-run for this report (Icarus Verilog, 12 December 2026):

| Testbench | Checks | Result |
|---|---|---|
| `alu_tb` | 22 | pass |
| `register_file_tb` | 40 | pass |
| `program_counter_tb` | 10 | pass |
| `instruction_decoder_tb` | 26 | pass |
| `immediate_generator_tb` | 14 | pass |
| `control_unit_tb` | 34 | pass |
| `instruction_memory_tb` | 10 | pass |
| `data_memory_tb` | 12 | pass |
| `branch_unit_tb` | 33 | pass |
| `next_pc_unit_tb` | 21 | pass |
| `writeback_unit_tb` | 12 | pass |
| `if_id_register_tb` | 8 | pass |
| `id_ex_register_tb` | 12 | pass |
| `forwarding_unit_tb` | 24 | pass |
| `hazard_unit_tb` | 16 | pass |
| `pipeline_control_tb` | 8 | pass |
| `uart_tx_tb` | 30 | pass |
| `uart_rx_tb` | 17 | pass |
| `debug_controller_tb` | 53 | pass |
| **Total** | **402** | **all pass** |

### 5.3 Processor-level testing

`testbench/integration/compare_tb.v` runs each program on the single-cycle and the pipelined CPU
side by side. It checks every register and data-memory word against the expected values and reports
the cycle count until the halt loop.

| Program | What it tests | Single-cycle cycles | Pipeline cycles | Result |
|---|---|---|---|---|
| `test_program.hex` | first integration test: ALU, load, store, branch | 8 | 12 | match |
| `fibonacci.s` | loop computing Fibonacci numbers into memory | 66 | 90 | match |
| `hazards.s` | back-to-back dependencies, forwarding on both operands, `x0`, load result, store data | 19 | 27 | match |
| `upper.s` | `lui`, `auipc`, `li` with large constants (10 checks) | 12 | 14 | match |
| `alu_ops.s` | every R-type and I-type ALU instruction, including signed vs unsigned edge cases | 24 | 26 | match |
| `branches.s` | all six branch types, taken and not taken, signed and unsigned | 46 | 68 | match |
| `jumps.s` | `jal`, `jalr`, function call and return, return address | 18 | 34 | match |
| `array_sum.s` | stores an 8-word array then sums it in a loop (result 126) | 82 | 98 | match |

Result: **ALL PROGRAMS MATCH**. `riscv_top_tb.v` also passes its 9 checks on the single-cycle CPU.
The pipeline always needs more cycles. The extra cycles come from the 2-cycle penalty of every
taken branch or jump, plus the cycles needed to fill the pipeline at the start. That is why the
branch-heavy programs (`branches.s`, `jumps.s`, `fibonacci.s`) show the largest differences.

### 5.4 Waveforms

`testbench/integration/waveform_tb.v` records the pipeline running `hazards.s` and the board top
running `hello.s`, and `scripts/make_waveforms.py` draws annotated waveforms from the VCD.

**Forwarding** (cycles 1–12 of `hazards.s`): `forward_a` and `forward_b` fire whenever ID reads
the register EX is writing, including both operands at once, store data, and a load result with no
stall:

![Forwarding waveform](waveforms/forwarding.svg)

**Branch flush:** a taken `beq` in EX raises `flush`, the two instructions behind it are discarded
(✕) and two bubbles pass through ID and EX. The not-taken `bne` in cycle 16 costs nothing:

![Branch flush waveform](waveforms/branch_flush.svg)

**UART stall:** the second store to the UART arrives while the transmitter is busy, so `stall_in`
freezes every stage until the byte is sent:

![UART stall waveform](waveforms/uart_stall.svg)

### 5.5 Board-level verification

`testbench/integration/board_tb.v` simulates the complete FPGA top level with a simulated PC on the
UART lines. It drives the debugger exactly as the web page does and compares every received packet
with a free-running reference copy of the pipeline:

| Program | Cycles stepped | Mismatches |
|---|---|---|
| `fibonacci.s` | 90 | 0 |
| `branches.s` | 68 | 0 |
| `jumps.s` | 34 | 0 |
| `array_sum.s` | 98 | 0 |
| `hello.s` | prints in run mode, 61 cycles stepped in debug mode, prints again after `G` | pass |

### 5.6 Hardware tests

| Date | Test on the Tang Nano 20K | Result |
|---|---|---|
| 28 Nov 2026 | LED blink (board, toolchain and constraints) | working |
| 7 Dec 2026 | UART transmitter alone, sending `UUUU` | received on the PC |
| 8 Dec 2026 | Single-cycle CPU running `hello.s` | prints "Hello RISC-V!" |
| 10 Dec 2026 | Pipelined CPU running `hello.s` | prints "Hello RISC-V!" |
| 12 Dec 2026 | Live debugger: Fibonacci stepped from the browser | every cycle matched the simulation |

---

## 6. Results

### 6.1 Area and timing

Both CPUs were built with the same tool settings, on the same commit, inside the same board top
level (`docs/synthesis_report.md`):

| | Single-cycle | 3-stage pipeline | Pipeline + debugger |
|---|---|---|---|
| Logic cells (LUT + ALU + SSRAM) | 3382 (17%) | 3611 (18%) | 4230 (21%) |
| Registers | 1050 | 1266 | 1686 |
| Block RAM | 1 pROM | 1 pROM | 1 pROM |
| Fmax | 32.77 MHz | **39.97 MHz** | 32.19 MHz |
| Critical path | 30.52 ns, 17 logic levels | 25.02 ns, 16 logic levels | — |
| Slack at 27 MHz | +6.52 ns | +12.02 ns | positive |

Notes:
- About 1024 of the flip-flops in every build are the register file itself (32 × 32 bits).
- The pipeline adds 216 flip-flops for its two pipeline registers.
- The debugger adds about 420 more, mostly its 40-byte packet buffer.

**Critical paths.**
- **Single-cycle:** the path runs from the instruction ROM through decode, register read, ALU, data
  memory and the writeback mux back into the register file. That is the whole datapath.
- **Pipeline:** the path is the forwarding loop: ID/EX → ALU → data memory → writeback mux →
  forwarding mux → ID/EX. Fetch and decode are no longer on it, which gives the 22% gain. The data
  memory still is, because the execute stage also does memory access.

### 6.2 Performance

Run time is cycles ÷ Fmax:

| Program | Single-cycle | Pipeline | Faster |
|---|---|---|---|
| `test_program.hex` | 8 cycles, 0.24 µs | 12 cycles, 0.30 µs | single-cycle |
| `fibonacci.s` | 66 cycles, 2.01 µs | 90 cycles, 2.25 µs | single-cycle |
| `hazards.s` | 19 cycles, 0.58 µs | 27 cycles, 0.68 µs | single-cycle |
| `upper.s` | 12 cycles, 0.37 µs | 14 cycles, 0.35 µs | pipeline |

The pipeline has the faster clock but loses on the short, loop-heavy programs, because each taken
branch costs 2 cycles. It wins on `upper.s`, which has only one taken jump.

The break-even point follows from the clock ratio: 39.97 / 32.77 = 1.22, so the pipeline is faster
only if it needs fewer than 1.22 times as many cycles as the single-cycle CPU. On `upper.s` the
ratio is 14 / 12 = 1.17, so the pipeline wins. On `fibonacci.s` it is 90 / 66 = 1.36, so it loses.
A taken branch every few instructions pushes the ratio above 1.22.

This is the central trade-off of the design. Pipelining raised the clock frequency as expected,
but resolving branches late (in EX) costs more than it saves on branch-heavy code. Section 8 lists
the improvements that address this.

### 6.3 Summary against the objectives

| Objective | Outcome |
|---|---|
| Complete RV32I processor, verified block by block | Done: 18 RTL blocks, 19 unit testbenches, 402 checks, all passing |
| Single-cycle then 3-stage pipeline with forwarding and hazards | Done: both CPUs produce identical results on 8 programs |
| Python assembler and real programs | Done: `asm.py` with labels and pseudo-instructions; Fibonacci and array sum run |
| Synthesis, place-and-route, run on hardware with UART | Done: 32.77 / 39.97 MHz, both print on the Tang Nano 20K |
| Documentation | Done: architecture diagrams, waveforms, synthesis report, program viewer, this report |
| Extra: hardware debugger | Done: single-step and full pipeline trace from a web browser, verified on the board |

---

## 7. Problems found and how they were solved

| Area | Problem | Cause | Fix |
|---|---|---|---|
| Register file | Read data arrived one cycle late | Reads were inside the clocked `always` block | Made the read ports combinational (`assign`) |
| ALU testbench | 4 tests failed on a correct ALU | Expected-flag arguments in a different order from the test table | Matched the task's argument order to the table |
| PC testbench | `X` on the PC in 7 tests | `wire pc = 0;` created a second driver | Removed the initial value from the wire |
| PC testbench | Wrong expected values passed silently | A task input without a width held only 1 bit | Declared the input `[31:0]` |
| Board bring-up | Place-and-route failed | Default I/O standard LVCMOS18 conflicts with the 3.3 V banks | `IO_TYPE=LVCMOS33`, `BANK_VCCIO=3.3` in the constraints |
| Pipeline on Gowin | Synthesis hung at "Running inference" | Gowin tried to map the register file to RAM, with read addresses coming from a register that has reset, stall and flush | `syn_ramstyle = "registers"`: register file built from flip-flops |
| `uart_rx` | Multiple drivers on the input synchroniser | Synchroniser assigned in two `always` blocks | Single `always` block with initial values |
| `uart_rx_tb` | Compile error | `before` is a SystemVerilog keyword under `-g2012` | Renamed the variable |
| `board_tb` | Simulation hung | The simulated PC's UART had its reset tied low, so `busy` stayed `X` and `wait` never returned | Added a reset pulse for the PC-side UART |
| Debugger | Trace showed no flush during a stalled branch | The hazard unit holds `flush` low while `stall_in` is high (stall wins) | Trace flag uses `ex_branch_taken \| ex_jump` |
| Debugger | Second run showed register values from the first | Register file kept its contents across a CPU reset | Added a `clear` input to the register file, driven by the CPU reset |

**Lessons learned.**
- A testbench is code too. Three of the bugs above were in testbenches, not in the design, which
  is why each testbench was checked against a deliberately broken design.
- Simulation and synthesis can disagree on style. The register file was correct in simulation but
  could not be synthesised until its implementation style was fixed.
- Comparing two implementations of the same ISA is a strong check. Any difference between the
  single-cycle and pipelined CPU points straight to a pipeline bug.
- Seeing the pipeline cycle by cycle, first in the viewer and then from the real board, made
  forwarding and flushing concrete in a way that reading the RTL did not.

---

## 8. Conclusion and future work

A working RV32I processor was designed, verified and demonstrated on an FPGA, in both single-cycle
and 3-stage pipelined forms:
- **Verification:** both CPUs pass 402 unit checks and produce identical results on 8 test programs.
- **Hardware:** both run on the Tang Nano 20K with UART output.
- **Speed:** pipelining raised Fmax by 22%, from 32.77 to 39.97 MHz, at a cost of 7% more logic
  and 216 more flip-flops.
- **Visibility:** the on-chip debugger lets the processor be stepped one clock cycle at a time
  from a browser, with the full pipeline state shown and checked against simulation.

The results also show the limit of this design: with branches resolved in the third stage, the
2-cycle branch penalty cancels the faster clock on loop-heavy programs. The next improvements are:

1. **Resolve branches in ID.** Comparing registers in decode cuts the penalty to 1 cycle.
2. **Branch prediction.** A static backward-taken rule, or a small branch target buffer, would
   make most loop branches free.
3. **5-stage pipeline.** Separate MEM and WB stages take the data memory off the forwarding loop
   and raise Fmax further, at the cost of a load-use stall.
4. **Byte and half-word memory access**, so that `lb`, `lh`, `lbu`, `lhu`, `sb` and `sh` behave
   as specified.
5. **Complete RV32I.** Add `ecall`, `ebreak`, `fence`, CSRs and traps, and run the official
   RISC-V architectural tests (riscv-arch-test).
6. **More peripherals:** timer, GPIO and UART receive for programs, using the existing
   memory-mapped I/O decode.

---

## 9. References

1. A. Waterman and K. Asanović (eds.), *The RISC-V Instruction Set Manual, Volume I: Unprivileged
   ISA*, RISC-V International.
2. D. A. Patterson and J. L. Hennessy, *Computer Organization and Design RISC-V Edition: The
   Hardware/Software Interface*, Morgan Kaufmann.
3. S. Harris and D. Harris, *Digital Design and Computer Architecture, RISC-V Edition*, Morgan
   Kaufmann.
4. Gowin Semiconductor, *GW2AR series FPGA products data sheet* and *Gowin Software User Guide*.
5. Sipeed, *Tang Nano 20K documentation and examples*, https://wiki.sipeed.com/hardware/en/tang/tang-nano-20k/nano-20k.html
6. S. Williams, *Icarus Verilog*, https://steveicarus.github.io/iverilog/
7. W3C Web Incubator Community Group, *Web Serial API*, https://wicg.github.io/serial/

---

## Appendix: reproducing the results

**Repository layout**

```
rtl/core/          18 processor blocks and the two top levels
rtl/peripherals/   uart_tx, uart_rx, debug_controller
rtl/fpga/          tang_nano_20k_top (CPU + UART + debugger)
constraints/       pin (.cst) and timing (.sdc) constraints
programs/          assembly test programs and their hex images
scripts/           asm.py, make_viewer.py, make_waveforms.py, make_diagrams.py
testbench/unit/    one self-checking testbench per block
testbench/integration/  compare_tb, riscv_top_tb, board_tb, trace_tb, waveform_tb
docs/              architecture, waveforms, synthesis report, live board, program viewer
```

**Run a unit testbench**

```powershell
iverilog -g2012 -Wall -Wno-timescale -o simulation/alu_sim.vvp rtl/core/alu.v testbench/unit/alu_tb.v
vvp simulation/alu_sim.vvp
```

**Run both CPUs on all programs**

```powershell
iverilog -g2012 -Wno-timescale -o simulation/compare.vvp rtl/core/*.v testbench/integration/compare_tb.v
vvp simulation/compare.vvp
```

**Assemble a program**

```powershell
py scripts/asm.py programs/fibonacci.s programs/fibonacci.hex
```

**Rebuild the documentation figures**

```powershell
py scripts/make_waveforms.py
py scripts/make_diagrams.py
py scripts/make_viewer.py
```

**Build for the board:** see the "Reproducing" section of `docs/synthesis_report.md` and the
"Using it" section of `docs/live_board.md`.
