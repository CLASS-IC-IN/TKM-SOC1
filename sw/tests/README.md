# Extra assembly tests

The main CPU test is `sw/selftest/selftest.S`. Tests that check something more, for example
a peripheral, a corner case or a bug you found, go here as separate files, so each can be
reviewed and run on its own. CI runs every `*.S` file in this folder on every pull request.

## Add a test

1. Copy the template: `cp sw/tests/example.S sw/tests/my_test.S`. Use a short, descriptive
   lowercase name.
2. Replace the example checks with yours. Keep the start, `pass` and `fail` sections.
3. Run it: `bash scripts/rtl_sim.sh my_test`. It must end with `*** PASS`.
4. Commit **only the `.S` file**. The `.hex`/`.bin`/`.lst` files are generated into `build/`
   on every run; generated files are never committed.

## Rules

* Use the project assembler `sw/rv32e_asm.py`: RV32I instructions, registers `x0`–`x15`
  (RV32E), and pseudo-instructions `li la mv nop j jr ret call beqz bnez not neg seqz`.
  `DELAY` is defined by the build (3 in simulation).
* Report like the template, because the testbench checks exactly this:
  * write the test number to RAM[4] (`0x0100_0004`) at the start of each test;
  * on pass: RAM[0] = `0x600DC0DE`, GPIO = RUN + PASS (`0b1010`), then toggle bit 0;
  * on fail: RAM[0] = `0xBAD000nn`, GPIO = RUN + FAIL (`0b1100`).
* Memory: code in ROM from `0x0000_0000` (4 KB), data in RAM from `0x0100_0000` (4 KB). Leave
  RAM[0..0x3F] for the result.
* Say at the top of the file what the test checks, and comment each test.
* Simulation time limit: 30 ms of chip time (about 1500 instructions fetched). If a test
  needs more, run it with `TIMEOUT_US=...` and mention it in the PR.
