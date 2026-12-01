/*
 * crt0.S - start-up code for C programs on TKM-SOC1.
 * The CPU starts at address 0 (reset_pc = 0) in the ROM. Before main() runs:
 *   1. set the stack pointer to the top of the RAM,
 *   2. copy initialised variables (.data) from their ROM image into RAM,
 *   3. clear uninitialised variables (.bss).
 * If main() returns, the CPU waits in a loop.
 */
    .section .text.start, "ax"
    .globl  _start
_start:
    la      sp, __stack_top

    la      a0, __data_load         # ROM image of .data
    la      a1, __data_start
    la      a2, __data_end
1:  bgeu    a1, a2, 2f
    lw      a3, 0(a0)
    sw      a3, 0(a1)
    addi    a0, a0, 4
    addi    a1, a1, 4
    j       1b

2:  la      a1, __bss_start
    la      a2, __bss_end
3:  bgeu    a1, a2, 4f
    sw      zero, 0(a1)
    addi    a1, a1, 4
    j       3b

4:  call    main
5:  j       5b
