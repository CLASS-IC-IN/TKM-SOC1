# Getting started with TKM-SOC1

This guide takes you from a fresh computer to running the chip in simulation, writing your
own program, and sending a change for review. Each step shows the command and what you
should see. No hardware is needed.

**Contents:**
1. What you will run
2. Install the tools
3. Get the code
4. Run the self-test simulation
5. Look at the waveforms
6. Run a C program
7. Write your own C program
8. Add an assembly test
9. Change the RTL
10. Send your change (pull request)
11. Troubleshooting
12. Command summary

---

## 1. What you will run

The chip has no memory of its own. A small FPGA design (`fpga/spi_mem_emu.v`) answers the
chip's SPI memory requests with the program (ROM) and data (RAM). The simulation connects
the chip's Verilog (`rtl/`) to this FPGA model (`tb/serv_soc_tb.v`) and runs a program:

```
your program (.S or .c)  ──build──►  .hex image  ──loaded into──►  FPGA model ROM
                                                                      │  SPI
                                                      chip RTL (SERV RISC-V CPU)
                                                                      │
                                              GPIO pins: RUN / PASS / FAIL / heartbeat
```

The program reports PASS or FAIL on the GPIO pins, and the testbench prints the result.

## 2. Install the tools

| Tool | Needed for | Version |
|---|---|---|
| Python 3 | assembler, build scripts | 3.8 or newer |
| Icarus Verilog (`iverilog`, `vvp`) | simulation | **11 or newer** |
| clang + lld, *or* `riscv64-unknown-elf-gcc` | C programs only | clang 16+ recommended |
| GTKWave | viewing waveforms (optional) | any |
| git | getting the code, contributing | any |

**Ubuntu / Debian (22.04 or newer)**

```
sudo apt update
sudo apt install python3 iverilog clang lld gtkwave git
```

**Windows**: use WSL (Windows Subsystem for Linux). In PowerShell as Administrator, run
`wsl --install`, restart, and open "Ubuntu" from the Start menu. Then use the Ubuntu
commands above inside that window. GTKWave runs through WSLg on Windows 11.

**macOS** ([Homebrew](https://brew.sh)):

```
brew install python icarus-verilog llvm lld gtkwave git
echo 'export PATH="$(brew --prefix)/opt/llvm/bin:$PATH"' >> ~/.zshrc   # Apple's clang has no RISC-V
```

Open a new terminal afterwards.

**Fedora**: `sudo dnf install python3 iverilog clang lld gtkwave git`.

> Ubuntu 20.04 ships Icarus Verilog 10, which is too old. Use Ubuntu 22.04 or newer, or
> build Icarus from source (github.com/steveicarus/iverilog).

## 3. Get the code

```
git clone https://github.com/CLASS-IC-IN/TKM-SOC1.git
cd TKM-SOC1
bash scripts/check_env.sh
```

`check_env.sh` lists each tool as `ok` or `MISSING`, with the install command. You are ready
when it ends with:

```
All set. Next:  bash scripts/rtl_sim.sh
```

If only the C toolchain is missing, it says *Ready for the assembly simulation*: steps 4 and 5
work, and steps 6 and 7 need the C toolchain.

All commands in this guide are run from the `TKM-SOC1` folder.

## 4. Run the self-test simulation

```
bash scripts/rtl_sim.sh
```

This assembles `sw/selftest/selftest.S`, compiles the RTL and simulates about 8 ms of chip
time (a few seconds on a laptop). Expected end of the output:

```
    ...  test 9 started  (SPI reads ..., writes ...)
    ...  test 10 started  ...
    ...  GPIO = 1010  (RUN=1 PASS=1 FAIL=0 HB=0)
    ...  GPIO = 1011  (RUN=1 PASS=1 FAIL=0 HB=1)
*** PASS: self-test passed at ... us, heartbeat running, signature 600dc0de, ...
```

The lines mean:

* `test N started`: the program wrote its test number to RAM, so you can follow its progress.
* `GPIO = ....`: the four output pins: RUN (bit 3), FAIL (bit 2), PASS (bit 1),
  heartbeat (bit 0).
* `*** PASS`: PASS is set, the heartbeat toggles and RAM[0] holds the signature `0x600DC0DE`.
* `*** FAIL: RAM signature bad0000N`: test *N* failed. Look for test *N* in
  `sw/selftest/selftest.S` (or `sw/c/ctest.c`).

The script exits with code 0 only on PASS, so it also works in your own scripts. The full log
is `build/sim/rtl_sim.log`.

## 5. Look at the waveforms

```
WAVES=1 bash scripts/rtl_sim.sh
gtkwave build/sim/serv_soc.vcd &
```

In GTKWave, expand `serv_soc_tb` in the left tree and drag signals into the wave window:

| Signal | Shows |
|---|---|
| `serv_soc_tb.gpio_o[3:0]` | RUN / PASS / FAIL / heartbeat |
| `serv_soc_tb.cs_flash`, `cs_ram` | instruction fetch vs. data access (active low) |
| `serv_soc_tb.sclk`, `mosi`, `miso` | the SPI frames (see doc/ARCHITECTURE.md §5) |
| `serv_soc_tb.mem.n_reads` | number of memory reads so far |
| `serv_soc_tb.uut...` | anything inside the chip |

Use *Zoom Fit* (Ctrl+Alt+F, or the zoom-fit button) first, then zoom into one SPI frame. The
`.vcd` file is large (hundreds of MB), so delete `build/` when you are done.

## 6. Run a C program

```
bash scripts/rtl_sim.sh ctest
```

This compiles `sw/c/ctest.c` and runs it on the chip, ending with the same `*** PASS` line.
C code is larger and slower than the hand-written test (software multiply/divide, and
every instruction is fetched over SPI), so this run simulates about 45 ms of chip time and
takes around 30 s on a laptop.

To build a program for the real board without simulating it:

```
bash scripts/build_c.sh blink
```

Output in `build/c/`:

| File | Use |
|---|---|
| `blink.hex` / `blink.bin` | image for the board (normal delays) |
| `blink_sim.hex` | image for simulation (very short delays) |
| `blink.elf` | linked program, for debugging tools |
| `blink.lst` | disassembly (only if `llvm-objdump` or a RISC-V `objdump` is installed) |

The build prints its size, e.g. `ROM 144 bytes (36 words), RAM data+bss 0 bytes` for `blink`. ROM and RAM are 4 KB
each.

## 7. Write your own C program

1. Create `sw/c/hello.c`:

   ```c
   #include "tkm.h"

   int main(void)
   {
       TKM_GPIO = GPIO_RUN;                    /* RUN LED on            */

       uint32_t x = 6, y = 7;
       if (x * y == 42) {
           TKM_SIGNATURE = TKM_SIG_PASS;       /* result for the testbench */
           uint32_t g = GPIO_RUN | GPIO_PASS;
           for (;;) {                          /* heartbeat forever        */
               g ^= GPIO_HB;
               TKM_GPIO = g;
               tkm_delay(DELAY);
           }
       }
       TKM_SIGNATURE = TKM_SIG_FAIL | 1;
       TKM_GPIO = GPIO_RUN | GPIO_FAIL;
       for (;;) ;
   }
   ```

2. Run it: `bash scripts/rtl_sim.sh hello`.

Keep these limits in mind (details in `sw/c/README.md`):

* There is no C library: no `printf`, `malloc` or `string.h`. `tkm.h` gives you
  `memcpy`, `memset`, `memmove` and `memcmp`, and `<stdint.h>`, `<stddef.h>` and `<stdbool.h>`
  work.
* `*`, `/` and `%` work, but run in software and are slow.
* Use `uint32_t` and the other fixed-size types; avoid `float` and 64-bit arithmetic.
* For the testbench to report PASS, the program must write `TKM_SIG_PASS`, set
  RUN + PASS and keep toggling the heartbeat, as above. A program that never does this (like
  `blink.c`) runs until the 300 ms timeout and is reported as `*** FAIL: timeout`.

## 8. Add an assembly test

Extra tests go in `sw/tests/`, one file per test:

```
cp sw/tests/example.S sw/tests/my_test.S     # start from the template
bash scripts/rtl_sim.sh my_test              # must end with *** PASS
bash scripts/run_tests.sh                    # all tests, with a summary
```

`sw/tests/README.md` describes how a test must report its result. Commit only the `.S` file.

The main CPU test, `sw/selftest/selftest.S`, is assembled by the project's own assembler, `sw/rv32e_asm.py`, so it
needs no RISC-V toolchain. Rules:

* Only RV32I instructions and registers `x0`–`x15` (RV32E). The assembler rejects `x16`–`x31`.
* Each test starts by writing its number to RAM[4] (`li a4, N` / `sw a4, 4(s1)`) and
  jumps to `fail` when a check fails. Copy an existing test block as a template.
* Supported pseudo-instructions: `li la mv nop j jr ret call beqz bnez not neg seqz`.

Run `bash scripts/rtl_sim.sh` after every change. `sw/selftest/selftest.lst` (and
`build/tests/<name>_sim.lst` for `sw/tests/`) shows the address and encoding of each
instruction.

## 9. Change the RTL

* The RTL is in `rtl/`, and `rtl/files.f` lists every source file in compile order. If you
  add a file, add it there; the simulation and CI read only that list.
* Keep the RTL synthesizable Verilog-2005 (no SystemVerilog in `rtl/`).
* Run all tests: `bash scripts/run_tests.sh`.
* If you change pins, the memory map or the SPI protocol, also update `doc/ARCHITECTURE.md`
  and the diagrams in `doc/drawio/` (see `doc/drawio/README.md`).

## 10. Send your change (pull request)

`main` is protected: changes reach it only through a pull request that passes CI and is
reviewed by the maintainer.

1. **Fork** the repository on GitHub (the *Fork* button), then clone your fork:
   ```
   git clone https://github.com/<your-user>/TKM-SOC1.git
   cd TKM-SOC1
   ```
2. **Make a branch.** Don't work on `main`:
   ```
   git switch -c fix/describe-your-change
   ```
3. **Edit, then test**: `bash scripts/run_tests.sh` must show PASS for every test.
4. **Commit only source files.** Never commit `build/` outputs, `.hex` files or anything from
   a foundry PDK. `.gitignore` already skips build outputs.
   ```
   git status                    # check what changed
   git add <files>
   git commit -m "Short description of the change"
   git push -u origin fix/describe-your-change
   ```
5. **Open the pull request**: GitHub shows a *Compare & pull request* button on your fork.
   Fill in the template in detail. It is required, and the `pr-description` check fails
   until it is done:
   * **What does this change?** What the change does and why, e.g. *"Adds
     `sw/tests/gpio_readback.S`, which writes the GPIO direction register and reads it back.
     The self-test never reads a GPIO register."*
   * **How was it tested?** The commands and the result, e.g. *"`bash scripts/run_tests.sh`:
     all PASS"*.

   If the check fails, edit the description (the *…* menu on its box > *Edit*); the check
   runs again by itself.
6. **CI runs** all tests and rejects PDK files and generated files (`.hex`, `.bin`, ...). For a first contribution, the maintainer has to approve the
   CI run first. Fix anything it reports by pushing more commits to the same branch.
7. The maintainer reviews it and merges it into `main`.

More rules: [CONTRIBUTING.md](../CONTRIBUTING.md).

## 11. Troubleshooting

| Message | Cause and fix |
|---|---|
| `iverilog: command not found` | Icarus Verilog is not installed. See step 2. |
| `syntax error` / `Unknown module type` from iverilog | Icarus Verilog older than 11; check `iverilog -V`. A new RTL file missing from `rtl/files.f` also gives *Unknown module type*. |
| `build_c: no RISC-V C toolchain found` | Install `clang lld` (or `gcc-riscv64-unknown-elf`). Run `bash scripts/check_env.sh`. |
| `unable to execute command: ... ld.lld` or `invalid linker name` | clang is installed but lld is not: `sudo apt install lld`. |
| `No available targets are compatible with triple "riscv32"` | This clang has no RISC-V support (Apple's clang). Use Homebrew `llvm` (step 2). |
| `'string.h' file not found` | There is no C library. Remove the include and use `tkm.h`. |
| `undefined reference to 'printf'` (or `malloc`, ...) | No C library; these functions don't exist on this chip. |
| `elf2hex: program needs N bytes of ROM, only 4096 available` | The program is too big. Use `-Os`-friendly code, fewer large constant tables, or a larger ROM (`link.ld`, `ROM_AW` in the FPGA emulator). |
| `*** FAIL: RAM signature bad0000N` | Test *N* failed. Find test *N* in the program; use WAVES=1 to inspect it. |
| `*** FAIL: timeout` | The program never reported PASS: it crashed, looped, or is very slow. Check the last `test N started` line. Allow longer with `TIMEOUT_US=1000000 bash scripts/rtl_sim.sh ...`. |
| `rtl_sim: no program 'x'` | There is no `sw/tests/x.S` or `sw/c/x.c`; check the name (without extension). |
| `pr-description` check failed on your PR | The description's "What does this change?" or "How was it tested?" section is empty. Edit the description. |
| CI: `Generated files must not be committed` | Remove them: `git rm --cached <file>`, commit, push. Commit the `.S`/`.c` source instead. |
| `Permission denied` running a script | Run scripts with `bash scripts/<name>.sh`, as in this guide. |

Still stuck? Open an issue on GitHub with the command you ran, the full output and your
operating system.

## 12. Command summary

```
bash scripts/check_env.sh            # are all tools installed?
bash scripts/run_tests.sh            # ALL tests on the chip RTL, with a summary
bash scripts/rtl_sim.sh              # assembly self-test on the chip RTL
bash scripts/rtl_sim.sh ctest        # C test program on the chip RTL
bash scripts/rtl_sim.sh <name>       # sw/tests/<name>.S, or else sw/c/<name>.c
WAVES=1 bash scripts/rtl_sim.sh      # keep build/sim/serv_soc.vcd for GTKWave
bash scripts/build_c.sh <name>       # build sw/c/<name>.c → build/c/<name>.hex/.bin
bash scripts/build_fw.sh             # assemble the self-test → sw/selftest/*.hex/.bin
rm -rf build                         # remove all generated files
```
