# Contributing to TKM-SOC1

Thanks for helping. Bug reports, documentation fixes, firmware tests, RTL improvements and
FPGA bring-up work are all welcome.

First time? [doc/GETTING_STARTED.md](doc/GETTING_STARTED.md) explains the tools, the
simulation and the pull-request steps in detail.

## Workflow

1. **Open an issue** for anything larger than a small fix, so the approach can be agreed first.
2. **Make a branch.**
   * Without write access: fork the repository and create a branch in your fork.
   * Collaborators with write access may create branches here directly.
   Use a descriptive name, e.g. `fix/spi-write-frame`, `feat/uart-test`, `doc/pinout`.
3. **Commit** small, focused changes with clear messages.
4. **Run the simulation** before pushing: `bash scripts/rtl_sim.sh` must end with `*** PASS`
   (and `bash scripts/rtl_sim.sh ctest` if you changed anything in `sw/c/`).
5. **Open a pull request into `main`** and fill in the template.

`main` is protected: nobody pushes to it directly. Every change needs a pull request, the
`rtl-sim` check must pass, and the maintainer reviews and merges it. Other branches are free
to use.

## Rules

* **No PDK data.** The foundry PDK is under NDA. Never add PDK files or anything derived from
  them: standard-cell names or layouts, timing libraries, LEF/DEF, GDS, gate-level netlists of
  PDK cells, design rules, or images of layouts. CI rejects the common file types, but the
  responsibility is yours.
* Keep the RTL synthesizable Verilog-2005 (SystemVerilog only in testbenches).
* Changing the pins, memory map or SPI protocol? Update `doc/ARCHITECTURE.md` and the affected
  diagrams in `doc/drawio/` (edit them in draw.io, see `doc/drawio/README.md`).
* C programs go in `sw/c/` (see `sw/c/README.md`); CPU instruction tests stay in assembly.
* New firmware tests go in `sw/selftest/selftest.S` and must report through the existing
  PASS / FAIL mechanism.
* Keep third-party license headers intact.

## License of contributions

By submitting a pull request you agree that your contribution is licensed under the
Apache License 2.0, the license of this project.
