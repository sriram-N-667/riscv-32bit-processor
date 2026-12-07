# hello.s - prints "Hello RISC-V!\r\n" over the UART, waits ~0.3 s, repeats.
#
# Memory map (anything with address bit 31 set is I/O, not data memory):
#   0xFFFFFF00  UART_TX  - store a byte here to send it. The hardware stalls
#                          the CPU while the UART is busy, so no polling.
# 0xFFFFFF00 = -256, so "sw a0, -256(x0)" reaches it with no LUI needed.

main:   addi a0, x0, 0x48    # 'H'
        jal  ra, putc
        addi a0, x0, 0x65    # 'e'
        jal  ra, putc
        addi a0, x0, 0x6C    # 'l'
        jal  ra, putc
        addi a0, x0, 0x6C    # 'l'
        jal  ra, putc
        addi a0, x0, 0x6F    # 'o'
        jal  ra, putc
        addi a0, x0, 0x20    # ' '
        jal  ra, putc
        addi a0, x0, 0x52    # 'R'
        jal  ra, putc
        addi a0, x0, 0x49    # 'I'
        jal  ra, putc
        addi a0, x0, 0x53    # 'S'
        jal  ra, putc
        addi a0, x0, 0x43    # 'C'
        jal  ra, putc
        addi a0, x0, 0x2D    # '-'
        jal  ra, putc
        addi a0, x0, 0x56    # 'V'
        jal  ra, putc
        addi a0, x0, 0x21    # '!'
        jal  ra, putc
        addi a0, x0, 0x0D    # '\r'
        jal  ra, putc
        addi a0, x0, 0x0A    # '\n'
        jal  ra, putc
        jal  ra, delay
        j    main

putc:   sw   a0, -256(x0)    # send one byte
        ret

delay:  addi t0, x0, 2000    # 2000 x 2000 loops x 2 instr = ~8M cycles
outer:  addi t1, x0, 2000
inner:  addi t1, t1, -1
        bne  t1, x0, inner
        addi t0, t0, -1
        bne  t0, x0, outer
        ret
