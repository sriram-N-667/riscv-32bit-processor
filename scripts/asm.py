"""
Tiny RV32I assembler -> hex file for $readmemh.

Usage:  py scripts/asm.py programs/program.s programs/program.hex

Supports:
  R:  add sub sll slt sltu xor srl sra or and
  I:  addi slti sltiu xori ori andi slli srli srai
      lb lh lw lbu lhu   jalr
  S:  sb sh sw
  B:  beq bne blt bge bltu bgeu
  U:  lui auipc
  J:  jal
  Pseudo: nop, li, mv, not, neg, j, jr, ret, call, beqz, bnez, bgt, ble
Syntax:
  labels end with ':'   comments start with '#' or '//'
  registers: x0..x31 or ABI names (zero, ra, sp, a0, t0, s0 ...)
  memory operands: lw a0, 8(sp)
  numbers: 10, -4, 0x1F, 0b101
"""
import sys
import re

# ---------------------------------------------------------------- registers
ABI = ["zero", "ra", "sp", "gp", "tp", "t0", "t1", "t2",
       "s0", "s1", "a0", "a1", "a2", "a3", "a4", "a5",
       "a6", "a7", "s2", "s3", "s4", "s5", "s6", "s7",
       "s8", "s9", "s10", "s11", "t3", "t4", "t5", "t6"]
REGS = {name: i for i, name in enumerate(ABI)}
REGS.update({f"x{i}": i for i in range(32)})
REGS["fp"] = 8


class AsmError(Exception):
    pass


def reg(s):
    s = s.strip().lower()
    if s not in REGS:
        raise AsmError(f"unknown register '{s}'")
    return REGS[s]


# ---------------------------------------------------------------- opcode table
# mnemonic: (format, opcode, funct3, funct7)
OPS = {
    # R-type
    "add":  ("R", 0b0110011, 0b000, 0b0000000),
    "sub":  ("R", 0b0110011, 0b000, 0b0100000),
    "sll":  ("R", 0b0110011, 0b001, 0b0000000),
    "slt":  ("R", 0b0110011, 0b010, 0b0000000),
    "sltu": ("R", 0b0110011, 0b011, 0b0000000),
    "xor":  ("R", 0b0110011, 0b100, 0b0000000),
    "srl":  ("R", 0b0110011, 0b101, 0b0000000),
    "sra":  ("R", 0b0110011, 0b101, 0b0100000),
    "or":   ("R", 0b0110011, 0b110, 0b0000000),
    "and":  ("R", 0b0110011, 0b111, 0b0000000),
    # I-type ALU
    "addi":  ("I", 0b0010011, 0b000, None),
    "slti":  ("I", 0b0010011, 0b010, None),
    "sltiu": ("I", 0b0010011, 0b011, None),
    "xori":  ("I", 0b0010011, 0b100, None),
    "ori":   ("I", 0b0010011, 0b110, None),
    "andi":  ("I", 0b0010011, 0b111, None),
    # shifts by immediate: funct7 sits in imm[11:5], shamt in imm[4:0]
    "slli": ("SH", 0b0010011, 0b001, 0b0000000),
    "srli": ("SH", 0b0010011, 0b101, 0b0000000),
    "srai": ("SH", 0b0010011, 0b101, 0b0100000),
    # loads (I-type, "rd, off(rs1)")
    "lb":  ("L", 0b0000011, 0b000, None),
    "lh":  ("L", 0b0000011, 0b001, None),
    "lw":  ("L", 0b0000011, 0b010, None),
    "lbu": ("L", 0b0000011, 0b100, None),
    "lhu": ("L", 0b0000011, 0b101, None),
    # stores (S-type, "rs2, off(rs1)")
    "sb": ("S", 0b0100011, 0b000, None),
    "sh": ("S", 0b0100011, 0b001, None),
    "sw": ("S", 0b0100011, 0b010, None),
    # branches
    "beq":  ("B", 0b1100011, 0b000, None),
    "bne":  ("B", 0b1100011, 0b001, None),
    "blt":  ("B", 0b1100011, 0b100, None),
    "bge":  ("B", 0b1100011, 0b101, None),
    "bltu": ("B", 0b1100011, 0b110, None),
    "bgeu": ("B", 0b1100011, 0b111, None),
    # upper immediates / jumps
    "lui":   ("U", 0b0110111, None, None),
    "auipc": ("U", 0b0010111, None, None),
    "jal":   ("J", 0b1101111, None, None),
    "jalr":  ("JR", 0b1100111, 0b000, None),
}


# ---------------------------------------------------------------- helpers
def check_range(val, bits, signed, what):
    if signed:
        lo, hi = -(1 << (bits - 1)), (1 << (bits - 1)) - 1
    else:
        lo, hi = 0, (1 << bits) - 1
    if not lo <= val <= hi:
        raise AsmError(f"{what} {val} does not fit in {bits} bits")


def mem_operand(s):
    """'8(sp)' -> (8, 2)   '(a0)' -> (0, 10)"""
    m = re.fullmatch(r"\s*([^()]*)\(\s*(\w+)\s*\)\s*", s)
    if not m:
        raise AsmError(f"expected offset(reg), got '{s}'")
    off = parse_int(m.group(1)) if m.group(1).strip() else 0
    return off, reg(m.group(2))


def parse_int(s):
    try:
        return int(s.strip(), 0)
    except ValueError:
        raise AsmError(f"bad number '{s}'")


# ---------------------------------------------------------------- encoders
def enc_R(op, f3, f7, rd, rs1, rs2):
    return (f7 << 25) | (rs2 << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | op


def enc_I(op, f3, rd, rs1, imm):
    check_range(imm, 12, True, "I-immediate")
    return ((imm & 0xFFF) << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | op


def enc_S(op, f3, rs1, rs2, imm):
    check_range(imm, 12, True, "S-immediate")
    imm &= 0xFFF
    return (((imm >> 5) & 0x7F) << 25) | (rs2 << 20) | (rs1 << 15) | \
           (f3 << 12) | ((imm & 0x1F) << 7) | op


def enc_B(op, f3, rs1, rs2, off):
    if off % 2:
        raise AsmError(f"branch offset {off} is odd")
    check_range(off, 13, True, "branch offset")
    off &= 0x1FFF
    return (((off >> 12) & 0x1) << 31) | (((off >> 5) & 0x3F) << 25) | \
           (rs2 << 20) | (rs1 << 15) | (f3 << 12) | \
           (((off >> 1) & 0xF) << 8) | (((off >> 11) & 0x1) << 7) | op


def enc_U(op, rd, imm20):
    check_range(imm20, 20, False, "U-immediate")
    return (imm20 << 12) | (rd << 7) | op


def enc_J(op, rd, off):
    if off % 2:
        raise AsmError(f"jump offset {off} is odd")
    check_range(off, 21, True, "jump offset")
    off &= 0x1FFFFF
    return (((off >> 20) & 0x1) << 31) | (((off >> 1) & 0x3FF) << 21) | \
           (((off >> 11) & 0x1) << 20) | (((off >> 12) & 0xFF) << 12) | \
           (rd << 7) | op


# ---------------------------------------------------------------- pseudo-instructions
def li_parts(imm):
    """Split a 32-bit constant into lui + addi (addi sign-extends, hence the +0x800)."""
    imm &= 0xFFFFFFFF
    if imm >= 0x80000000:
        imm -= 1 << 32
    if -2048 <= imm <= 2047:
        return None, imm
    lo = imm & 0xFFF                     # low 12 bits...
    if lo >= 0x800:                      # ...which addi will SIGN-extend
        lo -= 0x1000
    hi = ((imm - lo) >> 12) & 0xFFFFF    # so lui must make up the difference
    return hi, lo


def expand(mn, args):
    """Turn a pseudo-instruction into real ones. Returns list of (mnemonic, args)."""
    if mn == "nop":  return [("addi", ["x0", "x0", "0"])]
    if mn == "mv":   return [("addi", [args[0], args[1], "0"])]
    if mn == "not":  return [("xori", [args[0], args[1], "-1"])]
    if mn == "neg":  return [("sub",  [args[0], "x0", args[1]])]
    if mn == "j":    return [("jal",  ["x0", args[0]])]
    if mn == "jr":   return [("jalr", ["x0", args[0], "0"])]
    if mn == "ret":  return [("jalr", ["x0", "ra", "0"])]
    if mn == "call": return [("jal",  ["ra", args[0]])]
    if mn == "beqz": return [("beq",  [args[0], "x0", args[1]])]
    if mn == "bnez": return [("bne",  [args[0], "x0", args[1]])]
    if mn == "bgt":  return [("blt",  [args[1], args[0], args[2]])]
    if mn == "ble":  return [("bge",  [args[1], args[0], args[2]])]
    if mn == "jal" and len(args) == 1:
        return [("jal", ["ra", args[0]])]
    if mn == "li":
        hi, lo = li_parts(parse_int(args[1]))
        if hi is None:
            return [("addi", [args[0], "x0", str(lo)])]
        out = [("lui", [args[0], str(hi)])]
        if lo:
            out.append(("addi", [args[0], args[0], str(lo)]))
        return out
    return [(mn, args)]


# ---------------------------------------------------------------- assembler
def tokenize(line):
    line = re.split(r"#|//", line)[0].strip()
    labels = []
    while True:
        m = re.match(r"^([A-Za-z_.][\w.]*)\s*:\s*", line)
        if not m:
            break
        labels.append(m.group(1))
        line = line[m.end():]
    if not line:
        return labels, None, []
    parts = line.split(None, 1)
    mn = parts[0].lower()
    args = [a.strip() for a in parts[1].split(",")] if len(parts) > 1 else []
    return labels, mn, args


def target(arg, labels, pc):
    """A branch/jump target is either a label or a raw numeric offset."""
    if arg in labels:
        return labels[arg] - pc
    try:
        return parse_int(arg)
    except AsmError:
        raise AsmError(f"unknown label '{arg}'")


def encode(mn, a, labels, pc):
    if mn not in OPS:
        raise AsmError(f"unknown instruction '{mn}'")
    fmt, op, f3, f7 = OPS[mn]

    def need(n):
        if len(a) != n:
            raise AsmError(f"'{mn}' needs {n} operands, got {len(a)}")

    if fmt == "R":
        need(3); return enc_R(op, f3, f7, reg(a[0]), reg(a[1]), reg(a[2]))
    if fmt == "I":
        need(3); return enc_I(op, f3, reg(a[0]), reg(a[1]), parse_int(a[2]))
    if fmt == "SH":
        need(3)
        sh = parse_int(a[2]); check_range(sh, 5, False, "shift amount")
        return enc_R(op, f3, f7, reg(a[0]), reg(a[1]), sh)  # shamt sits where rs2 would
    if fmt == "L":
        need(2); off, rs1 = mem_operand(a[1])
        return enc_I(op, f3, reg(a[0]), rs1, off)
    if fmt == "S":
        need(2); off, rs1 = mem_operand(a[1])
        return enc_S(op, f3, rs1, reg(a[0]), off)
    if fmt == "B":
        need(3); return enc_B(op, f3, reg(a[0]), reg(a[1]), target(a[2], labels, pc))
    if fmt == "U":
        need(2); return enc_U(op, reg(a[0]), parse_int(a[1]))
    if fmt == "J":
        need(2); return enc_J(op, reg(a[0]), target(a[1], labels, pc))
    if fmt == "JR":
        if len(a) == 2 and "(" in a[1]:            # jalr rd, off(rs1)
            off, rs1 = mem_operand(a[1])
        elif len(a) == 1:                          # jalr rs1
            return enc_I(op, f3, 1, reg(a[0]), 0)
        else:                                      # jalr rd, rs1, off
            need(3); rs1, off = reg(a[1]), parse_int(a[2])
        return enc_I(op, f3, reg(a[0]), rs1, off)
    raise AsmError(f"internal: unhandled format {fmt}")


def assemble(text):
    # Pass 1: expand pseudo-ops and assign an address to every label
    labels, prog, pc = {}, [], 0
    for lineno, raw in enumerate(text.splitlines(), 1):
        try:
            labs, mn, args = tokenize(raw)
            for lab in labs:
                if lab in labels:
                    raise AsmError(f"label '{lab}' defined twice")
                labels[lab] = pc
            if mn is None:
                continue
            for real_mn, real_args in expand(mn, args):
                prog.append((pc, real_mn, real_args, lineno, raw.strip()))
                pc += 4
        except AsmError as e:
            sys.exit(f"line {lineno}: {e}\n    {raw.strip()}")

    # Pass 2: encode, now that every label is known
    words = []
    for pc, mn, args, lineno, src in prog:
        try:
            words.append((pc, encode(mn, args, labels, pc), src))
        except AsmError as e:
            sys.exit(f"line {lineno}: {e}\n    {src}")
    return words


def main():
    if len(sys.argv) != 3:
        sys.exit("usage: py scripts/asm.py input.s output.hex")
    with open(sys.argv[1]) as f:
        words = assemble(f.read())
    with open(sys.argv[2], "w") as f:
        for _, w, _ in words:
            f.write(f"{w:08X}\n")
    for pc, w, src in words:                       # listing for debugging
        print(f"{pc:04X}: {w:08X}   {src}")


if __name__ == "__main__":
    main()
