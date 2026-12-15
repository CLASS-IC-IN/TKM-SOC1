/*
 * tkm.h - TKM-SOC1 hardware definitions for C programs.
 *
 * Memory map (see doc/ARCHITECTURE.md):
 *   0x0000_0000  instruction memory (ROM, cs_flash), code + constants
 *   0x0100_0000  data memory (RAM, cs_ram); the first 64 bytes are the result mailbox
 *   0x9100_0000  GPIO output register
 *   0x9200_0000  IR obstacle sensor (rtl/wb_ir/wb_ir.v)
 * Both memories are served by the bring-up FPGA (fpga/spi_mem_emu.v).
 */
#ifndef TKM_H
#define TKM_H

#include <stddef.h>
#include <stdint.h>

/* runtime.c (there is no C library: only these and the compiler's own headers) */
void *memcpy(void *dst, const void *src, size_t n);
void *memmove(void *dst, const void *src, size_t n);
void *memset(void *dst, int c, size_t n);
int   memcmp(const void *a, const void *b, size_t n);

#define TKM_ROM_BASE   0x00000000u
#define TKM_RAM_BASE   0x01000000u
#define TKM_GPIO_BASE  0x91000000u
#define TKM_IR_BASE    0x92000000u

/* GPIO output register: gpio_o[3:0] are the chip pins */
#define TKM_GPIO       (*(volatile uint32_t *)TKM_GPIO_BASE)
#define GPIO_HB        0x1u   /* heartbeat               */
#define GPIO_PASS      0x2u   /* test passed             */
#define GPIO_FAIL      0x4u   /* test failed             */
#define GPIO_RUN       0x8u   /* firmware is running     */

/* IR obstacle sensor (word accesses only) */
#define TKM_IR_STATUS   (*(volatile uint32_t *)(TKM_IR_BASE + 0x0))  /* R / W1C */
#define TKM_IR_COUNT    (*(volatile uint32_t *)(TKM_IR_BASE + 0x4))  /* write: clear */
#define TKM_IR_CTRL     (*(volatile uint32_t *)(TKM_IR_BASE + 0x8))
#define TKM_IR_DEBOUNCE (*(volatile uint32_t *)(TKM_IR_BASE + 0xC))  /* chip clocks */
#define IR_RAW          0x1u   /* STATUS: synchronised pin level           */
#define IR_DETECT       0x2u   /* STATUS: object present (debounced)       */
#define IR_EVENT        0x4u   /* STATUS: new object seen; write 1 to clear */
#define IR_ACTIVE_LOW   0x1u   /* CTRL: pin low = object (reset value)      */

/* Result mailbox in RAM, read by the testbench and by the FPGA host port.
 * The linker script keeps program data out of RAM[0x00..0x3F]. */
#define TKM_SIGNATURE  (*(volatile uint32_t *)(TKM_RAM_BASE + 0))
#define TKM_TESTNUM    (*(volatile uint32_t *)(TKM_RAM_BASE + 4))
#define TKM_SIG_PASS   0x600DC0DEu
#define TKM_SIG_FAIL   0xBAD00000u   /* | failing test number */

/* Busy-wait. One iteration is two instructions, like the delay loop of the assembly
 * self-test: DELAY=5000 gives a heartbeat of about 2 Hz at a 10 MHz chip clock.
 * build_c.sh sets DELAY (5000 for silicon, 3 for simulation). */
#ifndef DELAY
#define DELAY 5000
#endif
static inline void tkm_delay(uint32_t n)
{
    while (n--)
        __asm__ volatile ("");
}

#endif
