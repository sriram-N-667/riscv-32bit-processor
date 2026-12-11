# upper.s - tests LUI and AUIPC (U-type instructions)
#
# Expected after halt (worked out by hand, not by running the CPU):
#   x1 = 0x12345000   lui puts imm in bits 31:12, low 12 bits = 0
#   x2 = 0x00000004   auipc 0 at address 0x04 -> pc + 0
#   x3 = 0x00001008   auipc 1 at address 0x08 -> 0x08 + 0x1000
#   x4 = 0xFFFFF000   lui with the top bit set (negative)
#   x5 = 0x12345678   li = lui 0x12345 + addi 0x678
#   x6 = 0x7FFFF800   li = lui 0x80000 + addi -2048 (addi sign-extends)
#   x7 = 0x12345345   addi on top of a lui result
#   x0 = 0            lui x0 must be ignored
#   mem[0] = 0x12345678
#   final pc = 0x2C (the halt loop)

        lui   x1, 0x12345        # 0x00
        auipc x2, 0              # 0x04
        auipc x3, 1              # 0x08
        lui   x4, 0xFFFFF        # 0x0C
        li    x5, 0x12345678     # 0x10, 0x14
        li    x6, 0x7FFFF800     # 0x18, 0x1C
        lui   x0, 1              # 0x20
        addi  x7, x1, 0x345      # 0x24
        sw    x5, 0(x0)          # 0x28
halt:   j     halt               # 0x2C
