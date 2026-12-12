# Pipeline waveforms

Three waveforms of the 3-stage pipeline, each showing one thing the pipeline has to handle.
They come from a real simulation of the RTL: `testbench/integration/waveform_tb.v` writes a VCD,
and `scripts/make_waveforms.py` samples it once per clock cycle and draws it, writing the
instruction in each stage as assembly instead of a hex PC.

Rebuild them after any RTL change:

```powershell
py scripts/make_waveforms.py
```

The same signals can be opened in GTKWave (the script writes the save file):

```powershell
gtkwave simulation/waveforms/pipeline_hazards.vcd simulation/waveforms/pipeline_hazards.gtkw
```

How to read them:
- Cycle numbers match the program viewer (`docs/program_viewer.html`) and `compare_tb.v`.
- **IF / ID / EX** show the instruction in each stage. A hatched box is a bubble (empty slot).
- A red dashed box with **✕** is an instruction that was fetched and is being thrown away by a flush.
- Highlighted columns are explained by the numbered notes under each figure.

## 1. Forwarding

![Forwarding waveform](waveforms/forwarding.svg)

`hazards.s` makes every instruction depend on the one just before it. The register file is
written at the end of EX, so the instruction in ID would read the old value. The forwarding
unit compares ID's source registers with EX's destination (`ex_reg_write && ex_rd != 0 &&
ex_rd == rs`) and passes `wb_data` straight into ID instead. Because data memory is read in EX,
even a load result can be forwarded (cycle 10), so this pipeline never stalls on a load.

## 2. Branch and jump flushes

![Branch flush waveform](waveforms/branch_flush.svg)

Branches and jumps are resolved in EX. By then the next two instructions have already been
fetched, so a taken branch or a jump asserts `flush`: IF/ID and ID/EX are cleared to bubbles and
`pipeline_control` loads `ex_target` into the PC. Each taken branch or jump costs 2 cycles, which
is why the pipeline needs more cycles than the single-cycle CPU (see the README's
"Single-cycle vs pipeline" section). A branch that is not taken (cycle 16) costs nothing.

## 3. UART stall

![UART stall waveform](waveforms/uart_stall.svg)

On the board, `sw` to `0xFFFFFF00` sends a byte through `uart_tx`. If the transmitter is still
busy with the previous byte, the board top raises `stall_in`, which holds the PC, IF/ID and
ID/EX and blocks the register-file and data-memory writes. Every stage keeps its instruction
until `busy` drops, then the stalled store sends its byte and the pipeline continues. For the
picture the UART runs at 1 clock per bit; on the board it is 234 clocks per bit (115200 baud).
