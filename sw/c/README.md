# C programs for TKM-SOC1

Write firmware for the chip in C. The CPU test stays in assembly
(`sw/selftest/selftest.S`), because only assembly controls exactly which instructions run.
C is for programs where the behaviour matters: demos, board bring-up, memory tests.

| File | Purpose |
|---|---|
| `tkm.h` | addresses (ROM, RAM, GPIO), GPIO bits, result mailbox, `tkm_delay()` |
| `crt0.S` | start-up: stack pointer, copy `.data` to RAM, clear `.bss`, call `main()` |
| `link.ld` | memory layout: code and constants in ROM, variables and stack in RAM |
| `runtime.c` | `__mulsi3`, `__divsi3`, … (no hardware multiplier) and `memcpy`/`memset`/`memmove`/`memcmp` |
| `elf2hex.py` | linked program → `.hex` (1 byte/line, same format as the assembler) and `.bin` |
| `ctest.c` | C smoke test, reports PASS/FAIL like the self-test; run in CI |
| `blink.c` | binary counter on the four GPIO LEDs, for the board |

## Build and simulate

You need a RISC-V C compiler, one of:

```
sudo apt install clang lld                 # clang + LLVM linker (preferred)
sudo apt install gcc-riscv64-unknown-elf   # or the GNU toolchain
```

```
bash scripts/build_c.sh blink      # build/c/blink.hex/.bin (silicon), blink_sim.hex (simulation)
bash scripts/rtl_sim.sh ctest      # build ctest.c and run it on the chip RTL
```

A new program is a new file `sw/c/<name>.c` with a `main()`; build it with
`bash scripts/build_c.sh <name>`. To run it in the testbench (`scripts/rtl_sim.sh <name>`), it
must report through the mailbox like `ctest.c`: RAM[0] = `0x600DC0DE`, GPIO = RUN + PASS, then
toggle the heartbeat.

## What the chip supports

* **RV32E only**: 16 registers, compiled with `-march=rv32e -mabi=ilp32e`.
* **No multiply/divide hardware**: `*`, `/`, `%` work but call slow software routines in
  `runtime.c`.
* **No C library**: no `printf`, `malloc` or files. Only the declarations in `tkm.h` and the
  compiler's own headers (`stdint.h`, `stddef.h`, `stdbool.h`).
* **No interrupts, CSRs or timer.** Use `tkm_delay()` for timing.
* **Memory**: 4 KB ROM for code and constants, 4 KB RAM for variables and stack (the first
  64 bytes are the result mailbox). These are the defaults of the FPGA emulator; raise
  `LENGTH` in `link.ld` if your FPGA build has more.
* **Speed**: every instruction is fetched over SPI, about 18 µs each at a 10 MHz chip clock
  (≈55 000 instructions/s). Keep loops short, and prefer table lookups to multiplication.
