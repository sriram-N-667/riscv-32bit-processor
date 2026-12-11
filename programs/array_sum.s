# array_sum.s - store an 8-word array with sw, then sum it in a lw loop
# The array starts at byte address 0x40 (data memory word 16), so every
# load and store uses a non-zero base address.
#
# Array: 10, -3, 25, 7, -12, 100, 0, -1
# Sum:   10 - 3 + 25 + 7 - 12 + 100 + 0 - 1 = 126 (0x7E)
# Negative values: -3, -12, -1 = 3
#
# Expected after halt (worked out by hand):
#   x1  = 0x00000040   array base
#   x3  = 0            loop counter ran down to 0
#   x4  = 0x0000007E   sum = 126
#   x5  = 3            number of negative values
#   x6  = 0x00000060   pointer: 0x40 + 8 * 4
#   x7  = 0xFFFFFFFF   last element loaded (-1)
#   x8  = 1            last element was negative
#   x9  = 0x0000007E   lw straight after sw of the sum
#   x10 = 3            lw straight after sw of the count
#   mem[16..23] = 10, -3, 25, 7, -12, 100, 0, -1
#   mem[24] = 126, mem[25] = 3

        addi x1, x0, 0x40        # array base address

        addi x2, x0, 10          # fill the array
        sw   x2, 0(x1)
        addi x2, x0, -3
        sw   x2, 4(x1)
        addi x2, x0, 25
        sw   x2, 8(x1)
        addi x2, x0, 7
        sw   x2, 12(x1)
        addi x2, x0, -12
        sw   x2, 16(x1)
        addi x2, x0, 100
        sw   x2, 20(x1)
        addi x2, x0, 0
        sw   x2, 24(x1)
        addi x2, x0, -1
        sw   x2, 28(x1)

        addi x3, x0, 8           # elements left
        addi x4, x0, 0           # sum
        addi x5, x0, 0           # negative count
        addi x6, x1, 0           # pointer

loop:   lw   x7, 0(x6)           # load element
        add  x4, x4, x7          # sum += element (uses the load at once)
        slt  x8, x7, x0          # 1 if element < 0
        add  x5, x5, x8
        addi x6, x6, 4           # next word
        addi x3, x3, -1
        bne  x3, x0, loop

        sw   x4, 32(x1)          # mem[24] = sum
        lw   x9, 32(x1)          # read it straight back
        sw   x5, 36(x1)          # mem[25] = negative count
        lw   x10, 36(x1)         # read it straight back
halt:   j    halt
