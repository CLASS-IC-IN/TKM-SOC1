/*
 * blink.c - smallest useful C program for the board: counts in binary on the four GPIO
 * LEDs (gpio_o[3:0]), about two steps per second at a 10 MHz chip clock.
 *
 *   bash scripts/build_c.sh blink     ->  build/c/blink.hex / blink.bin for the FPGA loader
 *
 * Not used by the testbench (it never reports PASS); use ctest.c for simulation.
 */
#include "tkm.h"

int main(void)
{
    uint32_t n = 0;
    for (;;) {
        TKM_GPIO = n++ & 0xF;
        tkm_delay(DELAY);
    }
}
