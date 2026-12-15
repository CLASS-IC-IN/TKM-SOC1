# TKM-SOC1

A small RISC-V system-on-chip built around the bit-serial **SERV** RV32E core, designed for a
5 V CMOS process in a 5 mm × 5 mm pad frame. Its goal is to prove a RISC-V processor running
on silicon. Instruction and data memory are off-chip: at bring-up an FPGA serves them over the
chip's SPI memory port, drives the clock and reset, and watches the GPIO pins.

![TKM-SOC1 chip block diagram](doc/drawio/02_soc_architecture.drawio.svg)

* SERV RV32E core (bit-serial), 15 × 32-bit register file
* Wishbone bus, SPI memory controller with two chip selects (instruction / data memory)
* 4-bit GPIO for RUN / PASS / FAIL / heartbeat
* IR obstacle sensor input (`wb_ir`, 0x9200_0000) with debounce, event flag and counter
* 12 unidirectional signal pins, single 5 V supply
* FPGA memory emulator (`fpga/spi_mem_emu.v`), also used as the memory model in simulation
* Self-test firmware and a small RV32E assembler (no RISC-V toolchain needed)
* C programs: start-up code, linker script and runtime in `sw/c/` (needs clang + lld or RISC-V GCC)

Full description: [doc/ARCHITECTURE.md](doc/ARCHITECTURE.md).

## Quick start

New here? Follow **[doc/GETTING_STARTED.md](doc/GETTING_STARTED.md)**: tool installation
(Linux, Windows/WSL, macOS), running the simulation, waveforms, writing C programs and
sending a pull request, step by step.

Needs Python 3 and Icarus Verilog 11 or newer (`bash scripts/check_env.sh` checks).

```
bash scripts/rtl_sim.sh            # build the firmware, simulate chip + FPGA emulator
WAVES=1 bash scripts/rtl_sim.sh    # also keep build/sim/serv_soc.vcd for GTKWave
bash scripts/rtl_sim.sh ctest      # same, running the C test program sw/c/ctest.c
bash scripts/run_tests.sh          # every test (self-test, sw/tests/*.S, C test) + summary
bash scripts/two_board_sim.sh      # two-board bring-up: chip on Arty A7, host on Boolean
```

On hardware the chip can run on its own FPGA board: [doc/TWO_BOARD.md](doc/TWO_BOARD.md)
puts the chip on a Digilent Arty A7 and the memory, clock/reset, IR sensor and UART on a
Real Digital Boolean board, with wiring tables.

A passing run ends with
`*** PASS: self-test passed ..., signature 600dc0de`.

## Repository layout

```
rtl/            chip RTL (files.f lists the sources, top module serv_soc)
tb/             testbench: chip + FPGA memory emulator + self-test checks
fpga/           spi_mem_emu.v (ROM/RAM model); Arty A7 + Boolean two-board tops and XDCs
sw/             rv32e_asm.py assembler, selftest/selftest.S self-test program,
                tests/ extra assembly tests, c/ C programs
scripts/        check_env.sh, run_tests.sh, rtl_sim.sh, build_fw.sh, build_c.sh
doc/            GETTING_STARTED.md, ARCHITECTURE.md, drawio/ (editable block diagrams), images/
```

## Physical implementation

Synthesis, place and route and sign-off use the foundry PDK, which is under NDA. That flow and
everything derived from the PDK (libraries, layouts, gate-level netlists, layout images) are
kept outside this repository and must never be added to it.

## Contributing

Contributions are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md). All changes reach `main`
through pull requests, which the maintainer reviews and merges.

## License

Apache License 2.0 ([LICENSE](LICENSE)). Third-party RTL keeps its original license; see
[NOTICE](NOTICE).

Inspired by the open-source Tiny Tapeout design tt_um_divadnauj_GB_serv_soc_wb
(J. D. Guerrero Balaguera).
