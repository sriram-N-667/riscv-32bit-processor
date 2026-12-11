# jumps.s - jal with and without a link, jalr with an offset,
# call/ret, a function calling another function, and jalr to an odd
# address (bit 0 must be cleared)
#
# Every link value = the jump's own address + 4. Skipped code writes
# poison into x31.
#
# Expected after halt (worked out by hand):
#   x9  = 0x00000008   jal x9 at 0x04
#   x6  = 0x00000014   auipc x6, 0 at 0x14
#   x7  = 0x0000001C   jalr x7 at 0x18 (target 0x14 + 12 = 0x20)
#   x1  = 0x00000024   ra from "call func_a" at 0x20, restored after func_b
#   x20 = 0x00000024   func_a's saved copy of ra
#   x21 = 0x00000040   ra seen inside func_b ("call func_b" at 0x3C)
#   x5  = 111          func_a +1, func_b +100, func_a +10
#   x31 = 0            no poison
#   mem[0] = 111, mem[1] = 0x1C

        addi x5, x0, 0           # 0x00
        jal  x9, skip            # 0x04  forward jal with a link
        addi x31, x0, 99         # 0x08  skipped
skip:   jal  x0, over            # 0x0C  jal without a link
        addi x31, x0, 98         # 0x10  skipped
over:   auipc x6, 0              # 0x14  x6 = 0x14
        jalr x7, 12(x6)          # 0x18  jump to 0x20, link 0x1C
        addi x31, x0, 97         # 0x1C  skipped
        call func_a              # 0x20  ra = 0x24
        sw   x5, 0(x0)           # 0x24
        sw   x7, 4(x0)           # 0x28
halt:   j    halt                # 0x2C
        addi x31, x0, 96         # 0x30  never runs

func_a: addi x5, x5, 1           # 0x34
        mv   x20, ra             # 0x38  save ra (0x24)
        call func_b              # 0x3C  ra = 0x40
        mv   ra, x20             # 0x40  restore ra
        addi x5, x5, 10          # 0x44
        ret                      # 0x48  back to 0x24

func_b: addi x5, x5, 100         # 0x4C
        mv   x21, ra             # 0x50  x21 = 0x40
        jalr x0, 1(ra)           # 0x54  target 0x41, bit 0 cleared -> 0x40
        addi x31, x0, 95         # 0x58  never runs
