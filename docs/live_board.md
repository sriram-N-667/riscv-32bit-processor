# Program viewer and live board debugger

`docs/program_viewer.html` shows a program running on the CPUs cycle by cycle:
the instruction in every pipeline stage, forwarding, branch flushes, register
and memory writes, and the classic pipeline diagram.

It has two data sources for the pipeline:

| Source | Where the data comes from |
|---|---|
| **Simulation** | `testbench/integration/trace_tb.v`, run by `scripts/make_viewer.py` for each test program |
| **Tang Nano board** | the real pipeline on the FPGA, stepped one clock cycle at a time over the USB UART |

In board mode the page compares every cycle from the FPGA with the simulation
and says so: "Board = simulation" or exactly which signal differs.

## How the live mode works

```
 PC: program_viewer.html (Chrome/Edge, Web Serial)       Tang Nano 20K
 ┌─────────────────────────┐   'R' / 'S' / 'P' / 'G'   ┌──────────┐   ┌──────────────────┐
 │ Connect, step, run      │ ────────────────────────► │ uart_rx  │──►│ debug_controller │
 │ same view as simulation │                           └──────────┘   │  holds the CPU   │
 │ board vs sim check      │ ◄──────────────────────── ┌──────────┐   │  with stall_in,  │
 └─────────────────────────┘   42-byte packet / cycle  │ uart_tx  │◄──│  1 step = 1 edge │
                                                       └──────────┘   └────────┬─────────┘
                                                                     trace bus │ (288 bits)
                                                                      ┌────────▼─────────┐
                                                                      │  riscv_pipeline  │
                                                                      └──────────────────┘
```

1. At power-up the board runs normally (run mode). With `hello.hex` it prints "Hello RISC-V!".
2. `R` puts the controller in debug mode. It resets the CPU (which also clears the register
   file) and freezes it through `stall_in`, the same input the UART already used.
3. Each `S` lets exactly one clock edge through, then freezes the CPU again and sends the new
   state. The pipeline's state is read from `riscv_pipeline`'s `trace` output.
4. `G` returns to run mode.

In debug mode the program's own UART stores do not reach the UART: the character travels inside
the packet (flag bit 6), and the page shows it. LED 0 is lit while the board is in debug mode.

## Packet format

42 bytes per cycle, multi-byte fields LSB first:

| Byte | Field | Signal in `riscv_pipeline` |
|---|---|---|
| 0 | `0xA5` sync | |
| 1–4 | cycle number (1 = first cycle after reset) | counted in `debug_controller` |
| 5–8 | IF pc | `pc` |
| 9–12 | fetched instruction word | `instr_f` |
| 13–16 | ID pc | `id_pc` |
| 17–20 | EX pc | `ex_pc` |
| 21 | flags | bit0 `forward_a`, bit1 `forward_b`, bit2 flush (`ex_branch_taken \| ex_jump`), bit3 `ex_reg_write`, bit4 `ex_mem_write`, bit5 `ex_branch`, bit6 store to I/O, bit7 `ex_jump` |
| 22 | `ex_rd` | |
| 23 | `rs1` | |
| 24 | `rs2` | |
| 25–28 | writeback value | `wb_data` |
| 29–32 | ALU result (store address) | `alu_result` |
| 33–36 | store data | `ex_rs2_data` |
| 37–40 | jump target | `ex_target` |
| 41 | checksum: XOR of bytes 1–40 | |

The flush flag is `ex_branch_taken | ex_jump`, not the hazard unit's `flush`, because the hazard
unit holds `flush` low while `stall_in` is high, and the CPU is always frozen while the packet is
read. The simulation trace (`trace_tb.v`) records the same `trace` bus, so board and simulation
are compared field by field.

At 115200 baud a packet takes 3.6 ms, so the page can step the board at about 250 cycles a second.

## Verification

| Test | What it checks | Result |
|---|---|---|
| `testbench/unit/uart_rx_tb.v` | 5 bytes including 0x00/0xFF/0xA5, back-to-back bytes, a glitch, a bad stop bit, recovery, `valid` one clock wide | 17/17 |
| `testbench/unit/debug_controller_tb.v` | run mode, `R`/`S`/`P`/`G`, one edge per step, packet layout and checksum, ignored commands | 53/53 |
| `testbench/integration/board_tb.v` | the whole `tang_nano_20k_top` with a simulated PC on the UART: steps a program to its halt and compares every packet with a free-running reference pipeline | Fibonacci 90, branches 68, jumps 34, array_sum 98 cycles: 0 mismatches. Hello: prints in run mode, 61 cycles stepped, prints again after `G` |

`board_tb.v` uses `CLKS_PER_BIT = 8` so it runs in seconds; the board uses 234 (115200 baud at 27 MHz).

## Cost

Gowin build of the board top with the debugger (GW2AR-18, same settings as `docs/synthesis_report.md`):

| | Pipeline without debugger | Pipeline with debugger |
|---|---|---|
| Logic | 3611 (18%) | 4230 (21%) |
| Registers | 1266 | 1686 |
| Fmax | 39.97 MHz | 32.19 MHz |

The extra registers are mostly the 40-byte packet buffer. The design still meets the board's
27 MHz clock.

## Using it

1. Build: add `rtl/peripherals/uart_rx.v` and `debug_controller.v` to the Gowin project, set
   `INIT_FILE` in `tang_nano_20k_top.v` to the program to show (for example `fibonacci.hex`), and
   run synthesis and place-and-route.
2. Program the board (SRAM mode is enough).
3. Close any serial monitor that has COM6 open: only one program can use the port.
4. Open `docs/program_viewer.html` in **Chrome or Edge**, pick the same program in the list, and
   click **Connect board**. Choose the board's COM port.
5. Press `→` to step one clock cycle, **Play** to step continuously, or **Run to halt**.
   **Let it run** sends `G`, and **Disconnect** also returns the board to run mode.

If the Connect button reports that Web Serial is missing, serve the page from localhost:

```powershell
py -m http.server 8000
```

then open http://localhost:8000/docs/program_viewer.html.

After any RTL or program change, rebuild the page: `py scripts/make_viewer.py`.
