"""
Build docs/program_viewer.html: a step-by-step view of each test program
running on both CPUs, cycle by cycle.

Usage:  py scripts/make_viewer.py

For every program it runs testbench/integration/trace_tb.v (both CPUs
side by side) with Icarus Verilog, reads the per-cycle trace, pairs it
with the assembler listing, and writes everything into one HTML page
that works offline.
"""
import importlib.util
import json
import os
import re
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROGRAMS = ["alu_ops", "branches", "jumps", "array_sum",
            "upper", "hazards", "fibonacci"]
TEMPLATE = os.path.join(ROOT, "scripts", "viewer_template.html")
OUTPUT = os.path.join(ROOT, "docs", "program_viewer.html")

spec = importlib.util.spec_from_file_location(
    "asm", os.path.join(ROOT, "scripts", "asm.py"))
asm = importlib.util.module_from_spec(spec)
spec.loader.exec_module(asm)


def split_comment(src):
    for mark in ("#", "//"):
        i = src.find(mark)
        if i >= 0:
            return src[:i].rstrip(), src[i + len(mark):].strip()
    return src.rstrip(), ""


def read_program(name):
    path = os.path.join(ROOT, "programs", name + ".s")
    with open(path) as f:
        text = f.read()
    header = []
    for line in text.splitlines():
        if line.startswith("#"):
            header.append(line[1:].rstrip()[1:] if line[1:2] == " " else line[1:].rstrip())
        else:
            break
    words = asm.assemble(text)
    with open(os.path.join(ROOT, "programs", name + ".hex")) as f:
        hex_words = [int(w, 16) for w in f.read().split()]
    if hex_words != [w for _, w, _ in words]:
        sys.exit(f"programs/{name}.hex is out of date: run scripts/asm.py on {name}.s")
    listing = []
    for pc, w, src in words:
        code, comment = split_comment(src)
        comment = re.sub(r"^0x[0-9A-Fa-f]+\b\s*", "", comment)
        listing.append({"pc": pc, "word": f"{w:08X}", "code": code, "note": comment})
    return header, listing


def run_trace(name, tmp):
    hex_path = f"programs/{name}.hex"
    out = os.path.join(tmp, name + ".txt").replace("\\", "/")
    vvp = os.path.join(tmp, name + ".vvp")
    core = [os.path.join(ROOT, "rtl", "core", f)
            for f in sorted(os.listdir(os.path.join(ROOT, "rtl", "core")))
            if f.endswith(".v")]
    subprocess.run(["iverilog", "-g2012",
                    f'-Ptrace_tb.HEX="{hex_path}"', f'-Ptrace_tb.OUT="{out}"',
                    "-o", vvp, os.path.join(ROOT, "testbench", "integration", "trace_tb.v")]
                   + core, check=True, cwd=ROOT)
    subprocess.run(["vvp", "-n", vvp], check=True, cwd=ROOT,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    with open(out) as f:
        return [line.split() for line in f if line.strip()]


TRACE_FIELDS = [32, 32, 32, 32, 8, 8, 8, 8, 32, 32, 32, 32]


def decode_trace(t):
    """Split riscv_pipeline's 288-bit trace bus into its fields, in the same
    order as the board's packet: pc, instr, id_pc, ex_pc, flags, ex_rd,
    rs1, rs2, wb_data, alu_result, store data, ex_target."""
    out = []
    for width in TRACE_FIELDS:
        out.append(t & ((1 << width) - 1))
        t >>= width
    return out


def build(name, tmp):
    header, listing = read_program(name)
    word_at = {row["pc"]: int(row["word"], 16) for row in listing}
    rows = run_trace(name, tmp)

    sc, pl = [], []
    halts = None
    for r in rows:
        if r[0] == "S":
            (_, cyc, pc, instr, rw, rd, wb, mw, addr, wdata,
             taken, jump, nxt, io) = r
            pc = int(pc, 16)
            e = {"pc": pc}
            if rw == "1" and int(rd) != 0:
                e["w"] = [int(rd), int(wb, 16)]
            if mw == "1":
                e["m"] = [int(addr, 16), int(wdata, 16), int(io)]
            if taken == "1" or jump == "1":
                e["t"] = int(nxt, 16)
            elif (word_at.get(pc, 0) & 0x7F) == 0x63:
                e["nt"] = 1
            sc.append(e)
        elif r[0] == "P":
            t = int(r[2], 16)
            pl.append(decode_trace(t))
        elif r[0] == "H":
            halts = [int(r[1]), int(r[2])]

    return {
        "name": name,
        "header": header,
        "listing": listing,
        "sc": sc,
        "plraw": pl,
        "halts": halts,
    }


def main():
    data = []
    with tempfile.TemporaryDirectory() as tmp:
        for name in PROGRAMS:
            prog = build(name, tmp)
            print(f"{name:10s} single-cycle {prog['halts'][0]:3d} cycles, "
                  f"pipeline {prog['halts'][1]:3d} cycles")
            data.append(prog)
    with open(TEMPLATE, encoding="utf-8") as f:
        page = f.read()
    page = page.replace("/*__DATA__*/null", json.dumps(data, separators=(",", ":")))
    with open(OUTPUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(page)
    print("wrote", os.path.relpath(OUTPUT, ROOT))


if __name__ == "__main__":
    main()
