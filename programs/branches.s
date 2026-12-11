# branches.s - all 6 branches, each taken once and not taken once,
# plus a backward branch (loop)
# Operands: x1 = -1 (0xFFFFFFFF), x2 = 1, x3 = 1
#
# x10 counts correct outcomes: +1 after every one of the 12 cases.
# A wrong taken branch jumps to "bad"; a wrong fall-through runs a
# poison addi. Either way x31 ends up non-zero.
#
# Expected after halt (worked out by hand):
#   x1  = 0xFFFFFFFF
#   x2  = 0x00000001
#   x3  = 0x00000001
#   x10 = 12           all 12 cases correct
#   x11 = 0            loop counter ran down to 0
#   x12 = 5            loop body ran 5 times
#   x31 = 0            no poison, never reached "bad"
#   mem[0] = 12, mem[1] = 5

        addi x1, x0, -1
        addi x2, x0, 1
        addi x3, x0, 1

        beq  x2, x3, t1          # 1 == 1: TAKEN
        addi x31, x0, 99
t1:     addi x10, x10, 1
        beq  x1, x2, bad         # -1 == 1: not taken
        addi x10, x10, 1

        bne  x1, x2, t2          # -1 != 1: TAKEN
        addi x31, x0, 99
t2:     addi x10, x10, 1
        bne  x2, x3, bad         # 1 != 1: not taken
        addi x10, x10, 1

        blt  x1, x2, t3          # -1 < 1 signed: TAKEN
        addi x31, x0, 99
t3:     addi x10, x10, 1
        blt  x2, x1, bad         # 1 < -1 signed: not taken
        addi x10, x10, 1

        bge  x2, x3, t4          # 1 >= 1 (equal): TAKEN
        addi x31, x0, 99
t4:     addi x10, x10, 1
        bge  x1, x2, bad         # -1 >= 1 signed: not taken
        addi x10, x10, 1

        bltu x2, x1, t5          # 1 < 0xFFFFFFFF unsigned: TAKEN
        addi x31, x0, 99
t5:     addi x10, x10, 1
        bltu x1, x2, bad         # 0xFFFFFFFF < 1 unsigned: not taken
        addi x10, x10, 1

        bgeu x1, x2, t6          # 0xFFFFFFFF >= 1 unsigned: TAKEN
        addi x31, x0, 99
t6:     addi x10, x10, 1
        bgeu x2, x1, bad         # 1 >= 0xFFFFFFFF unsigned: not taken
        addi x10, x10, 1

        addi x11, x0, 5          # backward branch: loop 5 times
loop:   addi x12, x12, 1
        addi x11, x11, -1
        bne  x11, x0, loop

        sw   x10, 0(x0)
        sw   x12, 4(x0)
halt:   j    halt

bad:    addi x31, x0, 66
        j    halt
