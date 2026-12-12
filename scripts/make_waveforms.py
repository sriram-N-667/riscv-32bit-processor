"""
Draw the pipeline waveforms in docs/waveforms/ from a real simulation.

Usage:  py scripts/make_waveforms.py

1. Runs testbench/integration/waveform_tb.v with Icarus Verilog, which
   writes simulation/waveforms/pipeline_hazards.vcd (hazards.s on the
   pipeline, and hello.s on the whole board top so the UART stall shows).
2. Reads the VCD, samples every signal once per clock cycle (just after
   the falling edge, when all signals have settled), and draws one SVG per
   figure, with the instruction in each stage written out in assembly.
3. Writes a GTKWave save file next to the VCD, so the same signals can be
   opened in GTKWave:  gtkwave simulation/waveforms/pipeline_hazards.gtkw
"""
import bisect
import html
import importlib.util
import os
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VCD = "simulation/waveforms/pipeline_hazards.vcd"
OUT_DIR = os.path.join(ROOT, "docs", "waveforms")

spec = importlib.util.spec_from_file_location("asm", os.path.join(ROOT, "scripts", "asm.py"))
asm = importlib.util.module_from_spec(spec)
spec.loader.exec_module(asm)


# ------------------------------------------------------------------ simulate
def run_sim():
    files = []
    for d in ("rtl/core", "rtl/peripherals"):
        files += [os.path.join(ROOT, d, f) for f in sorted(os.listdir(os.path.join(ROOT, d))) if f.endswith(".v")]
    files.append(os.path.join(ROOT, "rtl", "fpga", "tang_nano_20k_top.v"))
    os.makedirs(os.path.join(ROOT, "simulation", "waveforms"), exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        vvp = os.path.join(tmp, "wave.vvp")
        subprocess.run(["iverilog", "-g2012", "-o", vvp,
                        os.path.join(ROOT, "testbench", "integration", "waveform_tb.v")] + files,
                       check=True, cwd=ROOT)
        subprocess.run(["vvp", "-n", vvp], check=True, cwd=ROOT,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


# ------------------------------------------------------------------ VCD
class Vcd:
    def __init__(self, path):
        self.ids = {}            # full name -> id code
        self.width = {}          # id code -> bits
        self.times = {}          # id code -> [t...]
        self.vals = {}           # id code -> [value...]
        scope = []
        t = 0
        with open(path) as f:
            for line in f:
                tok = line.split()
                if not tok:
                    continue
                if tok[0] == "$scope":
                    scope.append(tok[2])
                elif tok[0] == "$upscope":
                    scope.pop()
                elif tok[0] == "$var":
                    width, code, name = int(tok[2]), tok[3], tok[4]
                    full = ".".join(scope + [name])
                    self.ids.setdefault(full, code)
                    self.width[code] = width
                    self.times.setdefault(code, [])
                    self.vals.setdefault(code, [])
                elif tok[0][0] == "#":
                    t = int(tok[0][1:])
                elif tok[0][0] in "bB":
                    self._set(tok[1], t, tok[0][1:])
                elif tok[0][0] in "01xXzZ" and len(tok) == 1:
                    self._set(tok[0][1:], t, tok[0][0])

    def _set(self, code, t, bits):
        if code not in self.times:
            return
        ts, vs = self.times[code], self.vals[code]
        v = None if any(c in "xXzZ" for c in bits) else int(bits, 2)
        if ts and ts[-1] == t:
            vs[-1] = v
        else:
            ts.append(t)
            vs.append(v)

    def at(self, name, t):
        code = self.ids[name]
        ts = self.times[code]
        i = bisect.bisect_right(ts, t) - 1
        return self.vals[code][i] if i >= 0 else None


# ------------------------------------------------------------------ cycles
PERIOD = 10_000            # ps
SAMPLE_OFFSET = 1_000      # sample 1 ns after the falling edge


def cycles_of(vcd, counter, upto):
    """Map cycle number -> sample time, using the testbench's cycle counter."""
    out = {}
    t = PERIOD + SAMPLE_OFFSET
    while len(out) < upto and t < 5_000_000:
        c = vcd.at(counter, t)
        if c and c not in out:
            out[c] = t
        t += PERIOD
    return out


def stage_validity(vcd, cpu, times, stall_sig=None):
    """Which of ID and EX hold a real instruction, following the hardware:
    a flush empties both, a stall holds both, otherwise they shift on."""
    valid = {}
    id_v = ex_v = False
    prev = None
    for c in sorted(times):
        t = times[c]
        if prev is None:
            id_v = ex_v = False
        else:
            pt = times[prev]
            stalled = stall_sig and vcd.at(stall_sig, pt)
            flushed = vcd.at(cpu + ".flush", pt)
            if stalled:
                pass
            elif flushed:
                id_v = ex_v = False
            else:
                ex_v, id_v = id_v, True
        valid[c] = (id_v, ex_v)
        prev = c
    return valid


def listing(name):
    with open(os.path.join(ROOT, "programs", name + ".s")) as f:
        words = asm.assemble(f.read())
    out = {}
    for pc, _, src in words:
        code = src.split("#")[0]
        if ":" in code:
            code = code.split(":", 1)[1]
        out[pc] = " ".join(code.split()).replace(", ", ",")
    return out


# ------------------------------------------------------------------ drawing
COL = {
    "IF": ("#2c6bd9", "#e7effc"), "ID": ("#b57a0c", "#fbf1dc"), "EX": ("#18925a", "#e2f4ea"),
    "fw": ("#c0367f", "#fbe8f2"), "flush": ("#d03f3f", "#fce9e9"), "bus": ("#4a5466", "#f3f5f8"),
    "stall": ("#c2410c", "#fdeee6"),
}
NAME_W = 200
TOP = 82
ROW_H = 30


def draw(fig, rows, cycles, notes, path, cw):
    width = NAME_W + cw * len(cycles) + 20
    height = TOP + ROW_H * len(rows) + 26 + 22 * len(notes) + 16
    s = []
    a = s.append
    a(f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}" '
      f'font-family="Segoe UI, system-ui, sans-serif" font-size="12">')
    a('<defs><pattern id="hatch" width="6" height="6" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">'
      '<rect width="6" height="6" fill="#f4f5f7"/><line x1="0" y1="0" x2="0" y2="6" stroke="#dfe2e7" stroke-width="3"/></pattern></defs>')
    a(f'<rect width="{width}" height="{height}" fill="#ffffff"/>')
    a(f'<text x="16" y="22" font-size="15" font-weight="650" fill="#1b2230">{html.escape(fig["title"])}</text>')
    a(f'<text x="16" y="40" font-size="12" fill="#697282">{html.escape(fig["subtitle"])}</text>')

    x0 = NAME_W
    ybot = TOP + ROW_H * len(rows)
    for n in notes:
        k = cycles.index(n[0])
        a(f'<rect x="{x0 + k * cw}" y="{TOP - 14}" width="{cw}" height="{ybot - TOP + 14}" fill="#fff7d6"/>')
    for k, c in enumerate(cycles):
        x = x0 + k * cw
        a(f'<line x1="{x}" y1="{TOP - 14}" x2="{x}" y2="{ybot}" stroke="#eef0f3"/>')
        a(f'<text x="{x + cw / 2}" y="{TOP - 3}" text-anchor="middle" fill="#9aa1ad" font-size="11">{c}</text>')
    for i, n in enumerate(notes, 1):
        k = cycles.index(n[0])
        cx = x0 + k * cw + cw - 10
        a(f'<circle cx="{cx}" cy="{TOP - 22}" r="8" fill="#1b2230"/>'
          f'<text x="{cx}" y="{TOP - 18}" text-anchor="middle" fill="#fff" font-size="10" font-weight="700">{i}</text>')
    a(f'<text x="16" y="{TOP - 3}" fill="#9aa1ad" font-size="11">cycle</text>')

    for r, row in enumerate(rows):
        y = TOP + r * ROW_H
        mid = y + ROW_H / 2
        a(f'<line x1="16" y1="{y + ROW_H}" x2="{width - 10}" y2="{y + ROW_H}" stroke="#f1f2f5"/>')
        a(f'<text x="16" y="{mid + 4}" fill="#39414f" font-weight="600">{html.escape(row["name"])}</text>')
        if row.get("hint"):
            a(f'<text x="{NAME_W - 10}" y="{mid + 4}" text-anchor="end" fill="#9aa1ad" font-size="10.5">{html.escape(row["hint"])}</text>')
        kind = row["kind"]
        vals = row["vals"]
        hi, lo = y + 7, y + ROW_H - 7
        if kind == "clk":
            d = []
            for k in range(len(cycles)):
                x = x0 + k * cw
                d.append(f"M{x},{lo} L{x},{hi} L{x + cw / 2},{hi} L{x + cw / 2},{lo} L{x + cw},{lo}")
            a(f'<path d="{" ".join(d)}" fill="none" stroke="#697282" stroke-width="1.3"/>')
        elif kind == "bit":
            line, fill = COL[row.get("color", "bus")]
            pts = []
            for k, v in enumerate(vals):
                x = x0 + k * cw
                yy = hi if v else lo
                pts += [(x, yy), (x + cw, yy)]
                if v:
                    a(f'<rect x="{x}" y="{hi}" width="{cw}" height="{lo - hi}" fill="{fill}"/>')
            d = "M" + " L".join(f"{px},{py}" for px, py in pts)
            a(f'<path d="{d}" fill="none" stroke="{line}" stroke-width="1.8"/>')
        else:
            line, fill = COL[row.get("color", "bus")]
            k = 0
            while k < len(vals):
                j = k
                while j + 1 < len(vals) and vals[j + 1] == vals[k]:
                    j += 1
                x1, x2 = x0 + k * cw + 1.5, x0 + (j + 1) * cw - 1.5
                v = vals[k]
                bubble = v is None or v == "bubble"
                p = f"M{x1},{mid} L{x1 + 5},{hi} L{x2 - 5},{hi} L{x2},{mid} L{x2 - 5},{lo} L{x1 + 5},{lo} Z"
                if bubble:
                    a(f'<path d="{p}" fill="url(#hatch)" stroke="#c8ccd4" stroke-width="1"/>')
                    label = "bubble" if v == "bubble" else ""
                    color = "#9aa1ad"
                    font = ""
                elif str(v).startswith("✕"):
                    a(f'<path d="{p}" fill="#fce9e9" stroke="#d03f3f" stroke-width="1.2" stroke-dasharray="4 2"/>')
                    label, color = str(v), "#d03f3f"
                    font = ' font-family="Cascadia Mono, Consolas, monospace" font-size="11" text-decoration="line-through"'
                else:
                    a(f'<path d="{p}" fill="{fill}" stroke="{line}" stroke-width="1.2"/>')
                    label, color = str(v), "#1b2230"
                    font = ' font-family="Cascadia Mono, Consolas, monospace" font-size="11"'
                room = int((x2 - x1 - 10) / 6.6)
                if len(label) > room:
                    label = label[:max(room - 1, 0)] + "…" if room > 1 else ""
                a(f'<text x="{(x1 + x2) / 2}" y="{mid + 4}" text-anchor="middle" fill="{color}"{font}>{html.escape(label)}</text>')
                k = j + 1

    y = ybot + 26
    for i, n in enumerate(notes, 1):
        a(f'<circle cx="24" cy="{y - 4}" r="8" fill="#1b2230"/>'
          f'<text x="24" y="{y}" text-anchor="middle" fill="#fff" font-size="10" font-weight="700">{i}</text>')
        a(f'<text x="40" y="{y}" fill="#39414f"><tspan font-weight="650">Cycle {n[0]}: </tspan>{html.escape(n[1])}</text>')
        y += 22
    a('</svg>')
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(s))


# ------------------------------------------------------------------ figures
def hx(v):
    return "x" if v is None else f"0x{v:X}"


def main():
    run_sim()
    vcd = Vcd(os.path.join(ROOT, VCD))
    os.makedirs(OUT_DIR, exist_ok=True)

    H = "waveform_tb.u_haz"
    haz_t = cycles_of(vcd, "waveform_tb.haz_cycle", 40)
    haz_ok = stage_validity(vcd, H, haz_t)
    haz_asm = listing("hazards")

    def stages(times, ok, cpu, lst):
        def get(c, sig):
            return vcd.at(f"{cpu}.{sig}", times[c])
        def killed(c, text):
            return "✕ " + text if get(c, "flush") else text
        return {
            "IF": lambda c: killed(c, lst.get(get(c, "pc"), "past end")),
            "ID": lambda c: killed(c, lst.get(get(c, "id_pc"), "past end")) if ok[c][0] else "bubble",
            "EX": lambda c: lst.get(get(c, "ex_pc"), "nop") if ok[c][1] else "bubble",
            "get": get,
        }

    st = stages(haz_t, haz_ok, H, haz_asm)
    g = st["get"]

    def reg(v):
        return "x" if v is None else f"x{v}"

    def uses(c):
        op = (g(c, "id_instr") or 0) & 0x7F
        if op in (0x33, 0x63, 0x23):
            return True, True
        if op in (0x13, 0x03, 0x67):
            return True, False
        return False, False

    def src(c, k):
        if not haz_ok[c][0]:
            return "bubble"
        return reg(g(c, ("rs1", "rs2")[k])) if uses(c)[k] else "—"

    def wb(c):
        if not haz_ok[c][1] or not g(c, "ex_reg_write") or g(c, "ex_rd") == 0:
            return "bubble" if not haz_ok[c][1] else "—"
        v = g(c, "wb_data")
        return f"x{g(c, 'ex_rd')} ← {v}"

    def stage_rows(st, cyc):
        return [
            {"name": "IF  fetch", "kind": "bus", "color": "IF", "vals": [st["IF"](c) for c in cyc]},
            {"name": "ID  decode", "kind": "bus", "color": "ID", "vals": [st["ID"](c) for c in cyc]},
            {"name": "EX  execute", "kind": "bus", "color": "EX", "vals": [st["EX"](c) for c in cyc]},
        ]

    # Figure 1: forwarding
    cyc = list(range(1, 13))
    rows = [{"name": "clk", "kind": "clk", "vals": cyc}] + stage_rows(st, cyc) + [
        {"name": "rs1", "hint": "read in ID", "kind": "bus", "vals": [src(c, 0) for c in cyc]},
        {"name": "rs2", "hint": "read in ID", "kind": "bus", "vals": [src(c, 1) for c in cyc]},
        {"name": "ex_rd", "hint": "written by EX", "kind": "bus", "vals": [reg(g(c, "ex_rd")) if haz_ok[c][1] else "bubble" for c in cyc]},
        {"name": "forward_a", "kind": "bit", "color": "fw", "vals": [g(c, "forward_a") for c in cyc]},
        {"name": "forward_b", "kind": "bit", "color": "fw", "vals": [g(c, "forward_b") for c in cyc]},
        {"name": "writeback", "hint": "EX result", "kind": "bus", "color": "EX", "vals": [wb(c) for c in cyc]},
    ]
    notes = [
        (3, "addi x2, x1, 3 needs x1 while addi x1 is still in EX: forward_a passes 5 straight into ID."),
        (4, "add x3, x1, x2 needs x2 (rs2) from EX: forward_b. x1 was already written, so it comes from the register file."),
        (5, "add x4, x3, x3: both sources come from EX at once (forward_a and forward_b)."),
        (7, "add x5, x0, x4 reads x0 while EX writes x0: no forwarding, x0 stays 0."),
        (8, "sw x5 needs its store data x5 from EX: forward_b feeds the value to be stored."),
        (10, "addi x7, x6, 1 uses a load result at once: lw reads data memory in EX, so it is forwarded, no stall."),
    ]
    draw({"title": "Forwarding: results go from EX straight back to ID",
          "subtitle": "hazards.s on riscv_pipeline, cycles 1–12. Every instruction reads a register the instruction just ahead of it is still computing."},
         rows, cyc, notes, os.path.join(OUT_DIR, "forwarding.svg"), 112)

    # Figure 2: branch and jump flushes
    cyc = list(range(11, 25))
    rows = [{"name": "clk", "kind": "clk", "vals": cyc}] + stage_rows(st, cyc) + [
        {"name": "ex_branch_taken", "kind": "bit", "color": "flush", "vals": [g(c, "ex_branch_taken") for c in cyc]},
        {"name": "ex_jump", "kind": "bit", "color": "flush", "vals": [g(c, "ex_jump") for c in cyc]},
        {"name": "flush / redirect", "kind": "bit", "color": "flush", "vals": [g(c, "flush") for c in cyc]},
        {"name": "ex_target", "hint": "next_pc_unit", "kind": "bus",
         "vals": [hx(g(c, "ex_target")) if haz_ok[c][1] and (g(c, "ex_branch") or g(c, "ex_jump")) else "—" for c in cyc]},
        {"name": "pc_next", "hint": "pipeline_control", "kind": "bus", "color": "IF", "vals": [hx(g(c, "pc_next")) for c in cyc]},
    ]
    notes = [
        (13, "beq x7, x8 is taken in EX. The two instructions behind it (✕, at 0x2C and 0x30) are flushed, and fetch jumps to 0x34."),
        (14, "Two bubbles move through ID and EX: the 2-cycle branch penalty."),
        (16, "bne x7, x8 is not taken: no flush, the pipeline carries on."),
        (18, "jal x11, func jumps in EX: flush again, fetch restarts at 0x54, and x11 gets the return address 0x40."),
        (22, "jalr x0, 0(x13) returns to 0x40 using x13, forwarded one cycle earlier."),
    ]
    draw({"title": "Branch and jump flushes: the 2-cycle penalty",
          "subtitle": "hazards.s on riscv_pipeline, cycles 11–24. Branches and jumps resolve in EX, so the two instructions already fetched behind them are thrown away."},
         rows, cyc, notes, os.path.join(OUT_DIR, "branch_flush.svg"), 104)

    # Figure 3: UART stall on the whole board top
    B = "waveform_tb.u_board"
    C = B + ".cpu"
    b_t = cycles_of(vcd, "waveform_tb.board_cycle", 400)
    b_ok = stage_validity(vcd, C, b_t, stall_sig=C + ".stall")
    hello = listing("hello")
    bst = stages(b_t, b_ok, C, hello)
    stall_cycles = [c for c in sorted(b_t) if vcd.at(C + ".stall", b_t[c])]
    first = stall_cycles[0]
    bg = bst["get"]
    stall_end = next(c for c in sorted(b_t) if c > first and not bg(c, "stall"))
    first_store = max(c for c in sorted(b_t) if c < first and vcd.at(B + ".uart_store", b_t[c]))
    cyc = list(range(first_store - 2, stall_end + 4))
    rows = [{"name": "clk", "kind": "clk", "vals": cyc}] + stage_rows(bst, cyc) + [
        {"name": "uart_store", "hint": "sw to 0xFFFFFF00", "kind": "bit", "color": "stall",
         "vals": [vcd.at(B + ".uart_store", b_t[c]) for c in cyc]},
        {"name": "busy", "hint": "uart_tx", "kind": "bit", "color": "stall", "vals": [vcd.at(B + ".busy", b_t[c]) for c in cyc]},
        {"name": "stall_in", "hint": "store while busy", "kind": "bit", "color": "stall",
         "vals": [bg(c, "stall") for c in cyc]},
        {"name": "uart_tx line", "kind": "bit", "vals": [vcd.at("waveform_tb.uart_line", b_t[c]) for c in cyc]},
        {"name": "pc", "kind": "bus", "color": "IF", "vals": [hx(bg(c, "pc")) for c in cyc]},
    ]
    notes = [
        (first_store, "The first sw to the UART reaches EX while the UART is idle: the byte starts sending and the CPU carries on."),
        (first, "The next sw reaches EX while the UART is still busy: stall_in freezes the PC, IF/ID and ID/EX."),
        (stall_end, "The UART finishes the byte, busy drops, the stalled sw sends its byte and the pipeline moves again."),
    ]
    draw({"title": "UART stall: the CPU waits for the transmitter",
          "subtitle": f"hello.s on tang_nano_20k_top (UART shortened to 1 clock per bit so a whole byte fits in the picture), cycles {cyc[0]}–{cyc[-1]}."},
         rows, cyc, notes, os.path.join(OUT_DIR, "uart_stall.svg"), 112)

    write_gtkw()
    print("wrote docs/waveforms/forwarding.svg, branch_flush.svg, uart_stall.svg")
    print("wrote simulation/waveforms/pipeline_hazards.gtkw")


def write_gtkw():
    sigs = ["clk", "haz_cycle[15:0]"] + [f"u_haz.{s}" for s in (
        "pc[31:0]", "id_pc[31:0]", "id_instr[31:0]", "ex_pc[31:0]", "rs1[4:0]", "rs2[4:0]", "ex_rd[4:0]",
        "forward_a", "forward_b", "wb_data[31:0]", "ex_branch_taken", "ex_jump", "flush", "ex_target[31:0]", "pc_next[31:0]")]
    lines = ['[dumpfile] "pipeline_hazards.vcd"', "[timestart] 0", '@28']
    for s in sigs:
        lines.append(("@22\n" if "[" in s else "@28\n") + "waveform_tb." + s)
    with open(os.path.join(ROOT, "simulation", "waveforms", "pipeline_hazards.gtkw"), "w", newline="\n") as f:
        f.write("\n".join(lines) + "\n")


if __name__ == "__main__":
    sys.exit(main())
