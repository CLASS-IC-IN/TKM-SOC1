/*
 * runtime.c - the few library routines a C compiler may call on TKM-SOC1.
 *
 * SERV is built without the M extension, so the compiler turns '*', '/' and '%' into
 * calls to __mulsi3, __divsi3, ... These are provided here (instead of libgcc, which is
 * often not shipped for the rv32e/ilp32e ABI), together with memcpy/memset/memmove/memcmp,
 * which the compiler may emit for structure copies and initialisation.
 * Built with -fno-builtin so these loops are not turned back into calls to themselves.
 */
#include <stddef.h>
#include <stdint.h>

uint32_t __mulsi3(uint32_t a, uint32_t b)
{
    uint32_t r = 0;
    while (b) {
        if (b & 1)
            r += a;
        a <<= 1;
        b >>= 1;
    }
    return r;
}

/* restoring division; d == 0 gives q = 0xFFFFFFFF, r = n, as the RISC-V M extension */
static uint32_t udivmod(uint32_t n, uint32_t d, uint32_t *rem)
{
    uint32_t q = 0, r = 0;
    for (int i = 31; i >= 0; i--) {
        r = (r << 1) | ((n >> i) & 1);
        if (r >= d) {
            r -= d;
            q |= 1u << i;
        }
    }
    if (rem)
        *rem = r;
    return q;
}

uint32_t __udivsi3(uint32_t a, uint32_t b) { return udivmod(a, b, NULL); }

uint32_t __umodsi3(uint32_t a, uint32_t b)
{
    uint32_t r;
    udivmod(a, b, &r);
    return r;
}

int32_t __divsi3(int32_t a, int32_t b)
{
    uint32_t q = udivmod(a < 0 ? -(uint32_t)a : (uint32_t)a,
                         b < 0 ? -(uint32_t)b : (uint32_t)b, NULL);
    return ((a < 0) != (b < 0)) ? -(int32_t)q : (int32_t)q;
}

int32_t __modsi3(int32_t a, int32_t b)
{
    uint32_t r;
    udivmod(a < 0 ? -(uint32_t)a : (uint32_t)a, b < 0 ? -(uint32_t)b : (uint32_t)b, &r);
    return a < 0 ? -(int32_t)r : (int32_t)r;   /* remainder has the sign of the dividend */
}

void *memcpy(void *dst, const void *src, size_t n)
{
    uint8_t *d = dst;
    const uint8_t *s = src;
    while (n--)
        *d++ = *s++;
    return dst;
}

void *memmove(void *dst, const void *src, size_t n)
{
    uint8_t *d = dst;
    const uint8_t *s = src;
    if (d < s) {
        while (n--)
            *d++ = *s++;
    } else {
        while (n--)
            d[n] = s[n];
    }
    return dst;
}

void *memset(void *dst, int c, size_t n)
{
    uint8_t *d = dst;
    while (n--)
        *d++ = (uint8_t)c;
    return dst;
}

int memcmp(const void *a, const void *b, size_t n)
{
    const uint8_t *x = a, *y = b;
    for (; n; n--, x++, y++)
        if (*x != *y)
            return *x - *y;
    return 0;
}
