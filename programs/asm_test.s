# test program
start:  addi x1, x0, 10
        add  x3, x1, x2
        addi x1, x0, -1
        sw   x2, 8(x1)
        lw   a0, -4(sp)
        srai t0, t1, 3
loop:   beq  x0, x0, loop
        jal  x0, loop
        li   a0, 0x12345678
        li   a1, 0x12345FFF
        li   a2, 0x80000000
        li   a3, -1
        ret
        beq  x0, x0, end
end:    jal  x0, 0
