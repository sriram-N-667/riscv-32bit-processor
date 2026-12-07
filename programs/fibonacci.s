# fibonacci.s - computes F(10) = 55 with a loop
# Expected after halt: x1=55, x2=89, x3=0, x4=89, mem[0]=55, pc=0x28

        addi x1, x0, 0       # a = F(0) = 0
        addi x2, x0, 1       # b = F(1) = 1
        addi x3, x0, 10      # counter = 10
loop:   beq  x3, x0, done    # finished?
        add  x4, x1, x2      # t = a + b
        addi x1, x2, 0       # a = b
        addi x2, x4, 0       # b = t
        addi x3, x3, -1      # counter-- (negative immediate)
        jal  x0, loop        # backward jump
done:   sw   x1, 0(x0)       # mem[0] = F(10)
halt:   jal  x0, halt        # park here forever (0000006F)
