"""
Draw the architecture diagrams in docs/architecture/.

Usage:  py scripts/make_diagrams.py

Writes:
  docs/architecture/pipeline.svg      3-stage pipelined datapath (riscv_pipeline.v)
  docs/architecture/single_cycle.svg  single-cycle datapath (riscv_top.v)
  docs/architecture/board.svg         the FPGA top level (tang_nano_20k_top.v)

Every block is labelled with its Verilog module, and every wire with the
signal name used in the RTL, so the pictures can be checked against the code.
"""
import html
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "docs", "architecture")

INK = "#1b2230"
MUTED = "#697282"
WIRE = "#39414f"
CTRL = "#6a4bc4"
FWD = "#c0367f"
FLUSH = "#d03f3f"
STALL = "#c2410c"
IFC, IDC, EXC = ("#2c6bd9", "#eef4fe"), ("#b57a0c", "#fdf6e7"), ("#18925a", "#ecf8f1")
MONO = "Cascadia Mono, Consolas, monospace"


class Svg:
    def __init__(self, w, h, title, subtitle):
        self.w, self.h = w, h
        self.s = [
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}" '
            f'font-family="Segoe UI, system-ui, sans-serif" font-size="12">',
            "<defs>" + "".join(
                f'<marker id="a{n}" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">'
                f'<path d="M0,0 L10,5 L0,10 z" fill="{c}"/></marker>'
                for n, c in (("w", WIRE), ("c", CTRL), ("f", FWD), ("r", FLUSH), ("s", STALL))) + "</defs>",
            f'<rect width="{w}" height="{h}" fill="#ffffff"/>',
            f'<text x="24" y="30" font-size="17" font-weight="700" fill="{INK}">{html.escape(title)}</text>',
            f'<text x="24" y="50" font-size="12.5" fill="{MUTED}">{html.escape(subtitle)}</text>',
        ]

    def add(self, x):
        self.s.append(x)

    def text(self, x, y, t, size=11.5, color=MUTED, anchor="start", weight=400, mono=False):
        fam = f' font-family="{MONO}"' if mono else ""
        self.add(f'<text x="{x}" y="{y}" font-size="{size}" fill="{color}" text-anchor="{anchor}" '
                 f'font-weight="{weight}"{fam}>{html.escape(t)}</text>')

    def band(self, x, y, w, h, label, color, outline=False):
        line, fill = color
        stroke = f' stroke="{line}" stroke-width="1.4"' if outline else ""
        self.add(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="14" fill="{fill}"{stroke}/>')
        self.text(x + 14, y + 22, label, 13, line, weight=700)

    def box(self, x, y, w, h, title, module=None, color=(WIRE, "#ffffff"), title_size=13):
        line, fill = color
        self.add(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="8" fill="{fill}" stroke="{line}" stroke-width="1.6"/>')
        cy = y + h / 2 + (0 if module else 4)
        self.text(x + w / 2, cy - (2 if module else 0), title, title_size, INK, "middle", 650)
        if module:
            size = min(10.5, (w - 10) / (0.61 * len(module)))
            self.text(x + w / 2, cy + 14, module, round(size, 2), MUTED, "middle", mono=True)

    def mux(self, x, y, w, h, label=None, inputs=()):
        self.add(f'<path d="M{x},{y} L{x + w},{y + 10} L{x + w},{y + h - 10} L{x},{y + h} Z" fill="#ffffff" '
                 f'stroke="{WIRE}" stroke-width="1.5"/>')
        for yy, t in inputs:
            self.text(x + 3, yy + 3.5, t, 8.5, MUTED)
        if label:
            self.text(x + w / 2, y - 6, label, 10, CTRL, "middle", mono=True)

    def preg(self, x, y1, y2, label):
        self.add(f'<rect x="{x}" y="{y1}" width="26" height="{y2 - y1}" rx="5" fill="#ffffff" stroke="{INK}" stroke-width="2"/>')
        for k in range(y1 + 14, y2 - 6, 16):
            self.add(f'<line x1="{x + 5}" y1="{k}" x2="{x + 21}" y2="{k}" stroke="#e2e5ea"/>')
        my = (y1 + y2) / 2
        self.add(f'<text x="{x + 13}" y="{my}" font-size="13" font-weight="700" fill="{INK}" text-anchor="middle" '
                 f'transform="rotate(-90 {x + 13} {my})" dy="4" style="paint-order:stroke" stroke="#ffffff" '
                 f'stroke-width="6">{label}</text>')
        self.add(f'<path d="M{x + 7},{y2 - 2} L{x + 13},{y2 - 10} L{x + 19},{y2 - 2}" fill="none" stroke="{INK}" stroke-width="1.4"/>')

    def wire(self, pts, color=WIRE, dash=False, arrow=True, width=1.6, label=None, at=None, anchor="start", lcolor=None):
        d = "M" + " L".join(f"{x},{y}" for x, y in pts)
        m = {WIRE: "w", CTRL: "c", FWD: "f", FLUSH: "r", STALL: "s"}[color]
        da = ' stroke-dasharray="6 4"' if dash else ""
        mk = f' marker-end="url(#a{m})"' if arrow else ""
        self.add(f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{width}"{da}{mk} stroke-linejoin="round"/>')
        if label:
            x, y = at if at else (pts[0][0] + 6, pts[0][1] - 5)
            self.text(x, y, label, 10.5, lcolor or (color if color != WIRE else MUTED), anchor, mono=True)

    def dot(self, x, y, color=WIRE):
        self.add(f'<circle cx="{x}" cy="{y}" r="3.2" fill="{color}"/>')

    def legend(self, x, y, items):
        for i, (color, dash, t) in enumerate(items):
            yy = y + i * 20
            self.wire([(x, yy), (x + 34, yy)], color, dash)
            self.text(x + 44, yy + 4, t, 11.5, INK)

    def save(self, name):
        self.add("</svg>")
        os.makedirs(OUT, exist_ok=True)
        with open(os.path.join(OUT, name), "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(self.s))


def alu_shape(g, x, y, w, h, label="ALU", module="alu"):
    n = h * 0.18
    g.add(f'<path d="M{x},{y} L{x + w},{y + h * 0.28} L{x + w},{y + h * 0.72} L{x},{y + h} '
          f'L{x},{y + h / 2 + n} L{x + w * 0.28},{y + h / 2} L{x},{y + h / 2 - n} Z" fill="#ffffff" stroke="{WIRE}" stroke-width="1.6"/>')
    g.text(x + w * 0.62, y + h / 2 + 1, label, 14, INK, "middle", 700)
    g.text(x + w * 0.62, y + h / 2 + 16, module, 10, MUTED, "middle", mono=True)


def plus4(g, x, y):
    g.add(f'<circle cx="{x}" cy="{y}" r="17" fill="#ffffff" stroke="{WIRE}" stroke-width="1.5"/>')
    g.text(x, y + 4, "+4", 12, INK, "middle", 700)


# --------------------------------------------------------------------------
def pipeline():
    g = Svg(1510, 900, "3-stage pipelined RV32I datapath  (riscv_pipeline.v)",
            "IF fetches, ID decodes and reads registers, EX does ALU, memory and writeback. "
            "Forwarding (pink) feeds EX results back to ID; a taken branch or jump (red) redirects fetch and flushes both pipeline registers.")
    T, B = 108, 770
    g.band(16, T, 352, B - T, "IF  ·  fetch", IFC)
    g.band(404, T, 426, B - T, "ID  ·  decode, read registers", IDC)
    g.band(866, T, 588, B - T, "EX  ·  execute, memory, writeback", EXC)
    g.preg(372, 128, 752, "IF/ID  (if_id_register)")
    g.preg(836, 128, 752, "ID/EX  (id_ex_register)")

    # ---------------- IF
    g.mux(64, 330, 26, 90, None, [(350, "+4"), (400, "tgt")])
    g.text(77, 438, "pipeline_control", 9.5, MUTED, "middle", mono=True)
    g.box(108, 345, 84, 60, "PC", "program_counter")
    g.box(232, 315, 112, 120, "Instruction", "instruction_memory", title_size=12.5)
    g.text(288, 408, "memory (pROM)", 11, INK, "middle")
    g.wire([(90, 375), (108, 375)])
    g.wire([(192, 375), (232, 375)], label="pc", at=(196, 369))
    g.dot(212, 375)
    plus4(g, 212, 490)
    g.wire([(212, 375), (212, 473)])
    g.wire([(195, 490), (44, 490), (44, 350), (64, 350)], label="pc + 4", at=(96, 484))
    g.wire([(212, 375), (212, 250), (372, 250)])
    g.wire([(344, 375), (372, 375)])

    # ---------------- ID
    g.wire([(398, 250), (836, 250)], label="id_pc", at=(700, 244))
    g.box(434, 140, 130, 58, "Control unit", "control_unit")
    g.box(434, 345, 130, 62, "Decoder", "instruction_decoder")
    g.wire([(398, 375), (434, 375)], label="id_instr", at=(400, 368))
    g.dot(414, 375)
    g.wire([(414, 375), (414, 499), (434, 499)])
    g.wire([(499, 345), (499, 198)], label="opcode, funct3/7", at=(505, 300))
    g.wire([(564, 169), (836, 169)], CTRL, label="10 control signals + funct3", at=(640, 163))
    g.box(604, 300, 132, 150, "Register file", "register_file")
    g.text(670, 400, "32 × 32-bit", 11, INK, "middle")
    g.text(608, 334, "rs1", 9, MUTED)
    g.text(608, 364, "rs2", 9, MUTED)
    g.text(642, 444, "rd", 9, MUTED, "middle")
    g.text(706, 444, "wd", 9, MUTED, "middle")
    g.wire([(564, 360), (582, 360), (582, 330), (604, 330)], label="rs1", at=(566, 324))
    g.wire([(564, 390), (592, 390), (592, 360), (604, 360)], label="rs2", at=(566, 404))
    g.box(434, 470, 130, 58, "Immediate gen.", "immediate_generator", title_size=12.5)
    g.wire([(564, 499), (836, 499)], label="imm", at=(800, 493))
    g.mux(764, 315, 24, 54, None, [(330, "rf"), (356, "wb")])
    g.mux(764, 385, 24, 54, None, [(400, "rf"), (426, "wb")])
    g.wire([(736, 330), (764, 330)])
    g.wire([(736, 400), (764, 400)])
    g.wire([(788, 342), (836, 342)])
    g.wire([(788, 412), (836, 412)])
    g.wire([(552, 407), (552, 455), (574, 455), (574, 560), (836, 560)], label="rd", at=(800, 554))
    g.box(434, 590, 130, 58, "Forwarding unit", "forwarding_unit", color=(FWD, "#fdf2f8"), title_size=12.5)
    g.wire([(582, 360), (582, 607), (564, 607)])
    g.wire([(592, 390), (592, 631), (564, 631)])
    g.dot(582, 360)
    g.dot(592, 390)
    g.wire([(499, 648), (499, 686), (776, 686), (776, 439)], FWD, label="forward_b", at=(680, 680))
    g.wire([(524, 648), (524, 672), (806, 672), (806, 300), (776, 300), (776, 317)], FWD, label="forward_a", at=(560, 666))

    # ---------------- EX
    g.mux(892, 292, 24, 90, "alu_a_src", [(310, "pc"), (342, "rs1"), (368, "0")])
    g.mux(892, 400, 24, 60, "alu_src", [(414, "rs2"), (446, "imm")])
    g.wire([(862, 250), (880, 250), (880, 310), (892, 310)], label="ex_pc", at=(866, 244))
    g.wire([(862, 342), (892, 342)])
    g.wire([(862, 412), (892, 412)])
    g.wire([(862, 499), (874, 499), (874, 446), (892, 446)], label="ex_imm", at=(866, 514))
    g.dot(880, 412)
    g.wire([(880, 412), (880, 472), (1052, 472), (1052, 430), (1076, 430)], label="store data", at=(960, 466))
    alu_shape(g, 950, 300, 84, 160)
    g.wire([(916, 337), (950, 337)])
    g.wire([(916, 430), (950, 430)])
    g.wire([(1034, 380), (1076, 380)])
    g.dot(1056, 380)
    g.box(1076, 340, 112, 116, "Data memory", "data_memory")
    g.text(1132, 436, "256 × 32-bit", 11, INK, "middle")
    g.text(1080, 384, "addr", 8.5, MUTED)
    g.text(1080, 434, "wd", 8.5, MUTED)
    g.mux(1242, 330, 26, 110, "result_src", [(350, "alu"), (386, "mem"), (424, "pc+4")])
    g.wire([(1056, 380), (1056, 312), (1226, 312), (1226, 350), (1242, 350)], label="alu_result", at=(1100, 306))
    g.wire([(1188, 386), (1242, 386)])
    g.wire([(1268, 385), (1300, 385)])
    g.dot(1300, 385)
    g.text(1308, 380, "wb_data", 11.5, FWD, weight=700, mono=True)

    g.box(950, 552, 118, 58, "Branch unit", "branch_unit")
    g.wire([(896, 472), (896, 581), (950, 581)], label="rs1, rs2", at=(902, 548))
    g.dot(896, 472)
    g.box(1112, 552, 128, 76, "Next-PC unit", "next_pc_unit")
    g.text(1176, 618, "pc+imm · rs1+imm", 9.5, MUTED, "middle")
    g.wire([(1068, 581), (1112, 581)], label="taken", at=(1072, 575))
    g.wire([(1206, 552), (1206, 424), (1242, 424)], label="ex_pc_plus4", at=(1212, 516))
    g.box(1318, 640, 128, 70, "Hazard unit", "hazard_unit", color=(FLUSH, "#fff5f5"))
    g.dot(1090, 581)
    g.wire([(1090, 581), (1090, 690), (1318, 690)], label="ex_branch_taken", at=(1100, 684))
    g.wire([(1258, 660), (1318, 660)], label="ex_jump", at=(1252, 664), anchor="end")
    g.wire([(1500, 675), (1446, 675)], STALL)
    g.text(1452, 667, "stall_in", 10.5, STALL, mono=True)

    # wb_data feedback: register file write port and forwarding muxes
    g.wire([(1300, 385), (1300, 792), (706, 792), (706, 450)], FWD, width=2.2)
    g.wire([(752, 792), (752, 356), (764, 356)], FWD, width=2.2)
    g.wire([(752, 426), (764, 426)], FWD, width=2.2)
    g.dot(752, 426, FWD)
    g.dot(752, 792, FWD)
    g.text(900, 786, "wb_data → register file write port and both forwarding muxes", 11, FWD, weight=600)
    # ex_rd / ex_reg_write back to the register file and forwarding unit
    g.wire([(862, 560), (870, 560), (870, 742), (642, 742), (642, 450)], label="ex_rd, ex_reg_write & ~stall", at=(660, 736))
    g.dot(660, 742)
    g.wire([(660, 742), (420, 742), (420, 630), (434, 630)])

    # redirect / flush / stall
    g.wire([(1240, 572), (1270, 572), (1270, 70), (30, 70), (30, 400), (64, 400)], FLUSH, width=2,
           label="ex_target", at=(1100, 64))
    g.wire([(1352, 640), (1352, 84), (77, 84), (77, 333)], FLUSH, dash=True, label="redirect", at=(600, 80))
    g.wire([(1384, 640), (1384, 98), (385, 98), (385, 128)], FLUSH, dash=True, label="flush", at=(960, 94))
    g.wire([(849, 98), (849, 128)], FLUSH, dash=True)
    g.dot(849, 98, FLUSH)
    g.wire([(1420, 710), (1420, 828), (150, 828), (150, 405)], STALL, dash=True,
           label="stall  (stall_in: UART busy, or the debugger freezing the CPU)", at=(470, 822))
    g.wire([(385, 828), (385, 752)], STALL, dash=True)
    g.wire([(849, 828), (849, 752)], STALL, dash=True)
    g.dot(385, 828, STALL)
    g.dot(849, 828, STALL)

    g.legend(30, 852, [(WIRE, False, "data"), (CTRL, False, "control (decoded in ID, carried by ID/EX)")])
    g.legend(470, 852, [(FWD, False, "forwarding / writeback"), (FLUSH, False, "branch / jump target")])
    g.legend(830, 852, [(FLUSH, True, "redirect and flush"), (STALL, True, "stall: freeze PC, IF/ID, ID/EX")])
    g.save("pipeline.svg")


# --------------------------------------------------------------------------
def single_cycle():
    g = Svg(1240, 760, "Single-cycle RV32I datapath  (riscv_top.v)",
            "Every instruction is fetched, decoded, executed and written back in one clock cycle. "
            "Same blocks as the pipeline, without pipeline registers, forwarding or flushes.")
    g.band(16, 72, 1208, 620, "one clock cycle per instruction", (MUTED, "#f6f7f9"))

    g.box(76, 330, 88, 60, "PC", "program_counter")
    g.box(204, 300, 120, 120, "Instruction", "instruction_memory", title_size=12.5)
    g.text(264, 394, "memory (pROM)", 11, INK, "middle")
    g.wire([(164, 360), (204, 360)])
    g.dot(184, 360)
    g.box(374, 330, 130, 60, "Decoder", "instruction_decoder")
    g.wire([(324, 360), (374, 360)], label="instr", at=(328, 354))
    g.dot(350, 360)
    g.box(374, 130, 130, 58, "Control unit", "control_unit")
    g.wire([(439, 330), (439, 188)], label="opcode, funct3/7", at=(445, 290))
    g.wire([(504, 159), (1120, 159)], CTRL,
           label="reg_write · alu_src · alu_a_src · alu_control · mem_read/write · result_src · branch · jump · jalr",
           at=(526, 153))
    g.box(374, 470, 130, 58, "Immediate gen.", "immediate_generator", title_size=12.5)
    g.wire([(350, 360), (350, 499), (374, 499)])
    g.box(560, 290, 132, 150, "Register file", "register_file")
    g.text(626, 390, "32 × 32-bit", 11, INK, "middle")
    g.text(564, 324, "rs1", 9, MUTED)
    g.text(564, 354, "rs2", 9, MUTED)
    g.text(662, 434, "wd", 9, MUTED, "middle")
    g.wire([(504, 350), (530, 350), (530, 320), (560, 320)], label="rs1", at=(508, 314))
    g.wire([(504, 372), (540, 372), (540, 350), (560, 350)], label="rs2", at=(508, 386))

    g.mux(740, 280, 24, 90, "alu_a_src", [(298, "pc"), (330, "rs1"), (356, "0")])
    g.mux(740, 390, 24, 60, "alu_src", [(404, "rs2"), (436, "imm")])
    g.wire([(184, 360), (184, 240), (720, 240), (720, 298), (740, 298)], label="pc", at=(600, 234))
    g.wire([(692, 330), (740, 330)])
    g.dot(712, 330)
    g.wire([(692, 404), (740, 404)])
    g.dot(704, 404)
    g.wire([(504, 499), (726, 499), (726, 436), (740, 436)], label="imm", at=(600, 493))
    g.dot(660, 499)
    alu_shape(g, 800, 290, 84, 160)
    g.wire([(764, 325), (800, 325)])
    g.wire([(764, 420), (800, 420)])
    g.box(924, 330, 112, 116, "Data memory", "data_memory")
    g.text(980, 426, "256 × 32-bit", 11, INK, "middle")
    g.text(928, 374, "addr", 8.5, MUTED)
    g.text(928, 424, "wd", 8.5, MUTED)
    g.wire([(884, 370), (924, 370)])
    g.dot(904, 370)
    g.wire([(704, 404), (704, 466), (906, 466), (906, 420), (924, 420)], label="store data", at=(790, 460))
    g.mux(1090, 320, 26, 110, "result_src", [(340, "alu"), (376, "mem"), (414, "pc+4")])
    g.wire([(904, 370), (904, 300), (1074, 300), (1074, 340), (1090, 340)], label="alu_result", at=(950, 294))
    g.wire([(1036, 376), (1090, 376)])
    g.wire([(1116, 375), (1150, 375)])
    g.dot(1150, 375, FWD)
    g.text(1156, 370, "wb_data", 11.5, FWD, weight=700, mono=True)
    g.wire([(1150, 375), (1150, 640), (662, 640), (662, 440)], FWD, width=2.2,
           label="wb_data → register file write port", at=(760, 634))

    g.box(800, 540, 118, 58, "Branch unit", "branch_unit")
    g.wire([(712, 330), (712, 560), (800, 560)], label="rs1, rs2", at=(718, 554))
    g.wire([(704, 466), (704, 580), (800, 580)])
    g.dot(704, 466)
    g.box(966, 530, 128, 76, "Next-PC unit", "next_pc_unit")
    g.text(1030, 596, "pc+4 · pc+imm · rs1+imm", 9.5, MUTED, "middle")
    g.wire([(918, 569), (966, 569)], label="taken", at=(922, 563))
    g.wire([(660, 499), (660, 616), (950, 616), (950, 592), (966, 592)], label="pc, imm, rs1", at=(830, 610))
    g.wire([(1060, 530), (1060, 414), (1090, 414)], label="pc_plus4", at=(1000, 500))
    g.wire([(1094, 560), (1190, 560), (1190, 668), (40, 668), (40, 360), (76, 360)], FLUSH, width=2,
           label="next_pc  (loaded into the PC on the next clock edge)", at=(400, 662))
    g.wire([(120, 640), (120, 390)], STALL, dash=True, label="stall_in", at=(126, 630))
    g.text(1052, 490, "addr[31] = 1  →  io_we (UART)", 10.5, MUTED, "end")
    g.legend(300, 724, [(WIRE, False, "data")])
    g.legend(460, 724, [(CTRL, False, "control")])
    g.legend(620, 724, [(FWD, False, "writeback")])
    g.legend(800, 724, [(FLUSH, False, "next PC")])
    g.save("single_cycle.svg")


# --------------------------------------------------------------------------
def board():
    g = Svg(1480, 610, "On the board  (tang_nano_20k_top.v)",
            "The CPU, the UART that prints its output, and the debugger that can reset, freeze, step and read the CPU from a browser.")
    g.band(16, 72, 1228, 490, "Tang Nano 20K", ("#5b6472", "#f6f7f9"))
    g.band(36, 108, 940, 438, "GW2AR-18 FPGA", (IFC[0], "#ffffff"), outline=True)

    g.box(60, 150, 160, 60, "Power-on reset", "por_cnt (15 clocks)", title_size=12.5)
    g.text(60, 250, "27 MHz clock", 11.5, INK, weight=600)
    g.text(60, 266, "drives every block", 10.5, MUTED)
    g.box(260, 140, 280, 200, "RV32I CPU", "riscv_pipeline", color=(IFC[0], IFC[1]), title_size=15)
    g.text(400, 290, "3-stage pipeline", 11.5, INK, "middle")
    g.text(400, 308, "program ROM: hello.hex / fibonacci.hex", 10.5, MUTED, "middle")
    g.wire([(220, 180), (260, 180)], label="reset", at=(222, 174))

    g.box(596, 150, 170, 64, "IO decode", "addr == 0xFFFFFF00", title_size=12.5)
    g.wire([(540, 182), (596, 182)], label="io_we", at=(546, 176))
    g.mux(806, 140, 24, 84, "debug_mode", [(160, "cpu"), (206, "dbg")])
    g.wire([(766, 160), (806, 160)], label="byte", at=(770, 154))
    g.box(866, 150, 92, 64, "UART TX", "uart_tx")
    g.wire([(830, 182), (866, 182)])
    g.wire([(958, 182), (1070, 182)], label="uart_tx  (pin 69)", at=(966, 176))

    g.box(866, 430, 92, 64, "UART RX", "uart_rx")
    g.wire([(1070, 462), (958, 462)], label="uart_rx  (pin 70)", at=(966, 456))
    g.box(570, 400, 230, 110, "Debug controller", "debug_controller", color=(CTRL, "#f5f2fd"))
    g.text(685, 490, "R reset · S step · P packet · G go", 10.5, INK, "middle")
    g.wire([(866, 462), (800, 462)], label="rx byte", at=(806, 456))
    g.wire([(750, 400), (750, 206), (806, 206)], CTRL, label="42-byte packet", at=(756, 320))

    g.wire([(912, 214), (912, 296), (556, 296), (556, 420)], STALL, dash=True, arrow=False)
    g.dot(556, 420, STALL)
    g.wire([(912, 296), (912, 370), (780, 370), (780, 400)], STALL, dash=True)
    g.dot(912, 296, STALL)
    g.text(918, 262, "busy", 10.5, STALL, mono=True)
    g.text(786, 388, "tx_busy", 10, STALL, mono=True)
    g.wire([(570, 420), (480, 420), (480, 340)], STALL, dash=True,
           label="stall_in = debug_mode ? cpu_freeze : (UART store && busy)", at=(232, 384))
    g.wire([(570, 446), (330, 446), (330, 340)], CTRL, label="cpu_reset", at=(340, 440))
    g.wire([(400, 340), (400, 490), (570, 490)], CTRL)
    g.text(232, 530, "trace: 288 bits of pipeline state (PCs, instructions, forwarding, flush, results)", 10.5, CTRL, mono=True)

    g.box(60, 420, 150, 56, "LED 0", "on = debug mode", color=("#b57a0c", "#fdf6e7"))
    g.wire([(570, 470), (250, 470), (250, 448), (210, 448)], CTRL, label="debug_mode", at=(256, 464))

    g.box(1070, 140, 150, 360, "USB-UART", "BL616 chip on the board", title_size=13)
    g.text(1145, 360, "115200 baud, 8N1", 11, INK, "middle")
    g.wire([(1220, 320), (1290, 320)], width=3, label="USB-C", at=(1230, 312))
    g.box(1290, 160, 170, 320, "Computer", None, color=(INK, "#ffffff"))
    lines = (("program_viewer.html", INK, True), ("Live board mode", MUTED, False), ("(Web Serial, Chrome or Edge)", MUTED, False),
             ("", MUTED, False), ("or any serial terminal", INK, False), ("for the hello.s output", MUTED, False))
    for k, (t, c, mono) in enumerate(lines):
        g.text(1375, 350 + 18 * k, t, 10.5 if mono else 11, c, "middle", mono=mono)

    g.legend(40, 584, [(WIRE, False, "data")])
    g.legend(200, 584, [(CTRL, False, "debugger")])
    g.legend(380, 584, [(STALL, True, "stall")])
    g.save("board.svg")


def main():
    pipeline()
    single_cycle()
    board()
    print("wrote docs/architecture/pipeline.svg, single_cycle.svg, board.svg")


if __name__ == "__main__":
    main()
