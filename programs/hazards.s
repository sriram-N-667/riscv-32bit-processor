# hazards.s - every hazard a 3-stage pipeline has to handle
        addi x1, x0, 5        # 0x00 x1 = 5
        addi x2, x1, 3        # 0x04 uses x1 right away        -> 8
        add  x3, x1, x2       # 0x08 uses x2 right away (rs2)  -> 13
        add  x4, x3, x3       # 0x0C both sources from previous -> 26
        addi x0, x0, 7        # 0x10 write to x0: must be ignored
        add  x5, x0, x4       # 0x14 x0 must NOT be forwarded  -> 26
        sw   x5, 4(x0)        # 0x18 store data from previous  -> mem[1] = 26
        lw   x6, 4(x0)        # 0x1C x6 = 26
        addi x7, x6, 1        # 0x20 uses a load right away    -> 27
        addi x8, x0, 27       # 0x24 x8 = 27
        beq  x7, x8, taken    # 0x28 compare uses x8 from previous, TAKEN
        addi x9, x0, 99       # 0x2C fetched, must be flushed
        addi x9, x0, 98       # 0x30 fetched, must be flushed
taken:  bne  x7, x8, bad      # 0x34 NOT taken
        addi x10, x0, 1       # 0x38 x10 = 1
        jal  x11, func        # 0x3C x11 = 0x40
        addi x12, x0, 55      # 0x40 runs after the return     -> 55
        sw   x12, 8(x0)       # 0x44 mem[2] = 55
halt:   j    halt             # 0x48
bad:    addi x9, x0, 66       # 0x4C never runs
        j    halt             # 0x50
func:   addi x13, x11, 0      # 0x54 x13 = 0x40
        jalr x0, 0(x13)       # 0x58 jump target uses x13 from previous
        addi x9, x0, 77       # 0x5C fetched, must be flushed
