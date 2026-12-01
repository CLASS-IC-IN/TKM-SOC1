/*
 * ctest.c - checks that compiled C runs on TKM-SOC1: start-up code, memory layout and the
 * runtime library. It reports like the assembly self-test, so the same testbench checks it:
 *   pass: RAM[0] = 0x600DC0DE, GPIO = RUN + PASS, then the heartbeat toggles
 *   fail: RAM[0] = 0xBAD000nn (nn = failing test), GPIO = RUN + FAIL
 * The CPU instructions themselves are tested by sw/selftest/selftest.S.
 *
 *   bash scripts/rtl_sim.sh ctest
 */
#include "tkm.h"

/* Inputs are read through volatile variables so the compiler cannot work the results
 * out at compile time: the computation must really run on the chip. */
static volatile int32_t v_seven = 7, v_minus_100 = -100, v_twelve = 12;

static int32_t initialised = 0x1234567;   /* .data: copied from ROM by crt0      */
static uint32_t zeroed[8];                /* .bss : cleared by crt0              */
static const uint8_t table[8] = {         /* .rodata: read from ROM over SPI     */
    3, 1, 4, 1, 5, 9, 2, 6
};

struct packet {                           /* byte / halfword / word fields       */
    uint8_t  tag;
    int8_t   delta;
    uint16_t len;
    int16_t  offset;
    uint32_t crc;
};

static void fail(uint32_t n)
{
    TKM_SIGNATURE = TKM_SIG_FAIL | n;
    TKM_GPIO = GPIO_RUN | GPIO_FAIL;
    for (;;)
        ;
}

#define CHECK(n, cond)  do { TKM_TESTNUM = (n); if (!(cond)) fail(n); } while (0)

static int fib(int n)                     /* recursion: stack in RAM             */
{
    return n < 2 ? n : fib(n - 1) + fib(n - 2);
}

static int32_t add(int32_t a, int32_t b) { return a + b; }
static int32_t sub(int32_t a, int32_t b) { return a - b; }

static uint32_t checksum(const uint8_t *p, int n)
{
    uint32_t s = 0;
    for (int i = 0; i < n; i++)
        s = (s << 3) ^ (s >> 29) ^ p[i];
    return s;
}

int main(void)
{
    TKM_GPIO = GPIO_RUN;

    /* 1: crt0 copied .data and cleared .bss */
    int z = 0;
    for (int i = 0; i < 8; i++)
        z |= zeroed[i];
    CHECK(1, initialised == 0x1234567 && z == 0);

    /* 2: constant table in ROM, globals writable in RAM */
    uint32_t sum = 0;
    for (int i = 0; i < 8; i++)
        sum += table[i];
    initialised += (int32_t)sum;
    CHECK(2, sum == 31 && initialised == 0x1234567 + 31);

    /* 3: multiply / divide / remainder through runtime.c (no hardware multiplier) */
    int32_t a = v_seven, b = v_minus_100, c = v_twelve;
    CHECK(3, a * b == -700 && b / a == -14 && b % a == -2 &&
             (uint32_t)b / (uint32_t)c == 357913933u && a * c == 84);

    /* 4: byte, halfword and word fields, sign extension */
    struct packet p = { 0xA5, -3, 0xBEEF, -1234, 0xCAFEF00D };
    struct packet q;
    memcpy(&q, &p, sizeof p);
    CHECK(4, q.tag == 0xA5 && q.delta + 3 == 0 && q.len == 0xBEEF &&
             q.offset == -1234 && q.crc == 0xCAFEF00D && memcmp(&p, &q, sizeof p) == 0);

    /* 5: recursion and function pointers */
    int32_t (*op[2])(int32_t, int32_t) = { add, sub };
    CHECK(5, fib(v_seven) == 13 && op[0](a, c) == 19 && op[1](a, c) == -5);

    /* 6: array in RAM, memset, a small checksum loop */
    uint8_t buf[16];
    memset(buf, 0x5A, sizeof buf);
    for (int i = 0; i < 8; i++)
        buf[i] = table[i] * (uint8_t)a;
    CHECK(6, buf[15] == 0x5A && buf[5] == 63 && checksum(buf, 16) == 0x9002B233u);

    /* all passed: signature, PASS, heartbeat */
    TKM_SIGNATURE = TKM_SIG_PASS;
    uint32_t g = GPIO_RUN | GPIO_PASS;
    for (;;) {
        g ^= GPIO_HB;
        TKM_GPIO = g;
        tkm_delay(DELAY);
    }
}
