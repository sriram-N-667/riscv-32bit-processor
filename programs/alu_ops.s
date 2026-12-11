# alu_ops.s - every R-type and I-type ALU instruction once
# Operands: x1 = 13 (0x0000000D), x2 = -6 (0xFFFFFFFA), x3 = 3
#
# Expected after halt (worked out by hand):
#   x4  = 0x00000007   add   13 + -6
#   x5  = 0x00000013   sub   13 - -6 = 19
#   x6  = 0x00000008   and   ...1101 & ...1010
#   x7  = 0xFFFFFFFF   or    ...1101 | ...1010
#   x8  = 0xFFFFFFF7   xor   ...1101 ^ ...1010
#   x9  = 0x00000068   sll   13 << 3 = 104
#   x10 = 0x1FFFFFFF   srl   0xFFFFFFFA >> 3, zeros shifted in
#   x11 = 0xFFFFFFFF   sra   -6 >> 3, sign shifted in = -1
#   x12 = 0x00000001   slt   -6 < 13 signed
#   x13 = 0x00000000   sltu  0xFFFFFFFA < 13 unsigned is false
#   x14 = 0xFFFFFFF9   addi  13 + -20 = -7
#   x15 = 0x0000000A   andi  -6 & 0xF
#   x16 = 0x0000003D   ori   13 | 0x30
#   x17 = 0xFFFFFFF2   xori  13 ^ -1 = ~13
#   x18 = 0xD0000000   slli  13 << 28
#   x19 = 0x0000000F   srli  0xFFFFFFFA >> 28
#   x20 = 0xFFFFFFFD   srai  -6 >> 1 = -3
#   x21 = 0x00000001   slti  -6 < -5
#   x22 = 0x00000001   sltiu 13 < 14
#   mem[0] = 0x00000013  (x5 stored)

        addi  x1, x0, 13         # 0x00
        addi  x2, x0, -6         # 0x04
        addi  x3, x0, 3          # 0x08
        add   x4, x1, x2         # 0x0C
        sub   x5, x1, x2         # 0x10
        and   x6, x1, x2         # 0x14
        or    x7, x1, x2         # 0x18
        xor   x8, x1, x2         # 0x1C
        sll   x9, x1, x3         # 0x20
        srl   x10, x2, x3        # 0x24
        sra   x11, x2, x3        # 0x28
        slt   x12, x2, x1        # 0x2C
        sltu  x13, x2, x1        # 0x30
        addi  x14, x1, -20       # 0x34
        andi  x15, x2, 0xF       # 0x38
        ori   x16, x1, 0x30      # 0x3C
        xori  x17, x1, -1        # 0x40
        slli  x18, x1, 28        # 0x44
        srli  x19, x2, 28        # 0x48
        srai  x20, x2, 1         # 0x4C
        slti  x21, x2, -5        # 0x50
        sltiu x22, x1, 14        # 0x54
        sw    x5, 0(x0)          # 0x58
halt:   j     halt               # 0x5C
