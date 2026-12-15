# Two-board bring-up: chip on Arty A7, host on Boolean

This setup splits the system the same way the real silicon will be split:

| Board | Plays | RTL top | Constraints |
|---|---|---|---|
| **Digilent Arty A7** (35T/100T) | the TKM-SOC1 chip: `serv_soc` only | `fpga/arty_chip_top.v` | `fpga/arty_chip.xdc` |
| **Real Digital Boolean** (XC7S50) | the bring-up FPGA: chip clock, reset, instruction ROM + data RAM (`spi_mem_emu`), IR sensor, status UART | `fpga/boolean_host_top.v` | `fpga/boolean_host.xdc` |

The Arty does not make its own chip clock. `clk` and `rst_n` come from the Boolean over the
wires, as they will for the chip. The single-board version (`fpga/arty_top.v`) still works
and is unchanged.

```
        Boolean (host)                                  Arty A7 (chip)
  100 MHz -> divider ----------- clk ------------------> BUFG -> serv_soc
  POR / BTN0 ------------------- rst_n ----------------> (& RESET button)
  spi_mem_emu  <---------------- sclk, mosi, cs_flash, cs_ram
               ----------------- miso ---------------->
  IR sensor (PMOD B7) ---------- ir -------------------> ir_i
  LEDs, status UART <----------- gpio_o[3:0] ----------  (also on LD4..LD7)
```

## Wiring

Use **female-female jumper wires**, one per signal, plus GND. Keep them short (≤ 15 cm).

> **Do not connect the 3.3 V pins (Pmod pins 6 and 12) between the boards.** Each board
> has its own regulator. Connect only signals and GND. A straight 2x6 Pmod cable joins the
> 3.3 V pins, so don't use one unless you remove those two wires.

### Link A: Arty **JB** ↔ Boolean **PMOD A** (memory bus, clock, reset)

| Pmod pin | Signal | Direction | Arty JB ball | Boolean PMOD A ball |
|---|---|---|---|---|
| 1 | `sclk` | Arty → Boolean | E15 | B13 |
| 2 | `mosi` | Arty → Boolean | E16 | A13 |
| 3 | `clk` (chip clock) | Boolean → Arty | D15 | B14 |
| 4 | `cs_flash` | Arty → Boolean | C15 | A14 |
| 5 | GND | — | GND | GND |
| 7 | `cs_ram` | Arty → Boolean | J17 | E12 |
| 8 | `miso` | Boolean → Arty | J18 | D12 |
| 9 | `rst_n` | Boolean → Arty | K15 | C13 |
| 10 | `ir` | Boolean → Arty | J15 | C14 |
| 11 | GND | — | GND | GND |

### Link B: Arty **JC** ↔ Boolean **PMOD B** (GPIO) and IR sensor

| Pmod pin | Signal | Direction | Arty JC ball | Boolean PMOD B ball |
|---|---|---|---|---|
| 1 | `gpio_o[0]` heartbeat | Arty → Boolean | U12 | B15 |
| 2 | `gpio_o[1]` PASS | Arty → Boolean | V12 | A15 |
| 3 | `gpio_o[2]` FAIL | Arty → Boolean | V10 | B17 |
| 4 | `gpio_o[3]` RUN | Arty → Boolean | V11 | A17 |
| 5 | GND | — | GND | GND |

IR sensor (FC-51 type) on the **Boolean PMOD B**: OUT → pin 7, GND → pin 11, VCC → pin 12 (3.3 V).

Pmod pin numbering: looking at the header from the edge of the board, the top row is
1-2-3-4-GND-3V3 and the bottom row is 7-8-9-10-GND-3V3.

**Boolean board notes**
* The Pmod balls were read from the Boolean schematic (Rev. 10/22/2020): header J1 holds
  PMOD A (J1-1..4 / J1-30..27) and PMOD B (J1-10..13 / J1-21..18). Each Boolean Pmod
  signal has a 200 Ω series resistor. Check the PMOD A / B labels on your board's
  silkscreen before you wire it.
* The basic Boolean board ships without the Pmod headers fitted (the "Upgrade" kit has
  them). Fit them first if your board doesn't have them.
* BTN0 resets the system. The design assumes the button reads 1 when pressed.

## Chip clock speed (Boolean switches)

| SW1 | SW0 | Chip clock | Use |
|---|---|---|---|
| down | down | **5 MHz** (default) | normal two-board running |
| — | up | 1 MHz | first power-up, long or messy wires |
| up | down | 10 MHz | short wires only, same speed as simulation |

Every SPI read bit crosses the wires three times within one chip clock period: `clk` goes
Boolean → Arty, `sclk` comes back, then `miso` goes out to the Arty again. The Boolean also
needs about 30 ns to oversample `sclk`. Simulation (`two_board_tb`) gives these limits for the
one-way delay of a wire, including pins and resistors:

| Chip clock | Passes with | Fails at |
|---|---|---|
| 10 MHz | ≤ 30 ns | 35 ns |
| 5 MHz | ≥ 75 ns tested | — |
| 1 MHz | ≥ 300 ns tested | — |

A short jumper with FPGA I/O buffers is roughly 10-20 ns each way. That leaves little margin
at 10 MHz, which is why 5 MHz is the default. Switch speed while BTN0 is held down.

## Test-select switches (Boolean SW2..SW11)

Each switch runs one test of the self-test (`sw/selftest/selftest.S`), one group of RV32E
instructions per switch. **Up = run that test; all down = run all ten.** Set the switches,
then press BTN0: the firmware reads them once at start-up. PASS then means every selected
test passed.

| Switch | Test | Instructions |
|---|---|---|
| SW2 | 1 | `x0` hard-wired to zero, `addi` with a negative immediate |
| SW3 | 2 | `add`, `sub` |
| SW4 | 3 | `and`, `or`, `xor`, `andi`, `ori`, `xori` |
| SW5 | 4 | `sll`, `srl`, `sra`, `slli`, `srli`, `srai` |
| SW6 | 5 | `slt`, `sltu`, `slti`, `sltiu` |
| SW7 | 6 | `lui`, `auipc` |
| SW8 | 7 | `beq`, `bne`, `blt`, `bge`, `bltu`, `bgeu` (taken and not taken) |
| SW9 | 8 | `jal`, `jalr` (call and return through the stack) |
| SW10 | 9 | `lb`, `lh`, `lw`, `lbu`, `lhu`, `sb`, `sh`, `sw` |
| SW11 | 10 | loop + memory: Fibonacci table in RAM, fib(15) = 610 |

**SW12 = fault injection.** With SW12 up, every selected test flips one bit of its own
result before checking it (test 7 takes a branch it should not). The first selected test
then reports FAIL: FAIL LED on, its number on LD8..LD11, RAM signature `BAD000nn`. Pick one
test switch plus SW12 to make exactly that test fail, then put SW12 down and press BTN0 to
pass again. Simulation: `TSEL=0x404 EXPECT_FAIL=1 bash scripts/two_board_sim.sh` (test 3).

How it works: the chip has no switch pins, so the Boolean serves the switches as a 16-bit
read-only word in the emulated RAM at `0x0100_000C` (bit n-1 = test n; `spi_mem_emu`
parameter `SW_ADDR`). In simulation that word is plain RAM, which reads 0, so everything runs.
To try it there: `TSEL=0x205 bash scripts/two_board_sim.sh` (tests 1, 3, 10).

## LEDs and UART

* **Arty** LD4..LD7: heartbeat, PASS, FAIL, RUN (the chip's own `gpio_o`).
* **Boolean** LD0..LD3: the same four, seen through the wires. LD4: IR object. LD5: chip out
  of reset. LD6: 1 MHz mode. LD7: 10 MHz mode. LD8..LD11: number of the test running, in
  binary (LD8 = 1). After a FAIL it shows the failing test; after PASS, the last test run.
* **Boolean USB-UART** (115200 8N1): `T=.. S=600DC0DE G=B I=1 C=....` every 0.25 s, as in the
  single-board build (see `fpga/status_uart.v`).

If the Arty LEDs and the Boolean LD0..LD3 show different values, a link B wire is wrong. If
RUN never lights, check link A first, especially `clk` and `rst_n`.

## Building

Two Tcl scripts each create a Vivado project with every file and its top set. Add `build`
to go all the way to a bitstream. Run them from the repo root:

```
bash scripts/build_fw.sh                                                   # ROM image first
vivado -mode batch -source fpga/vivado/arty_chip.tcl    -tclargs build       # A7-100T; add 35t for an A7-35T
vivado -mode batch -source fpga/vivado/boolean_host.tcl -tclargs build
vivado -mode batch -source fpga/vivado/boolean_host.tcl -tclargs fw=path/to/other.hex build
```

Projects are created in `build/vivado/arty_chip/` and `build/vivado/boolean_host/`, and
bitstreams are copied to `build/bit/`. Leave out `build` to only create a project and open it
in the GUI. From the Vivado Tcl console: `set argv {}; source fpga/vivado/arty_chip.tcl`.

The same setup by hand:

**Arty A7 project** (part `xc7a35ticsg324-1L` or `xc7a100tcsg324-1`), top `arty_chip_top`:
all files in `rtl/files.f`, plus `fpga/arty_chip_top.v`; include dir `rtl/serv_soc_wb`;
constraints `fpga/arty_chip.xdc`.

**Boolean project** (part `xc7s50csga324-1`), top `boolean_host_top`:
`fpga/boolean_host_top.v`, `fpga/spi_mem_emu.v`, `fpga/status_uart.v`, plus the ROM image
`sw/selftest/selftest.hex` (run `bash scripts/build_fw.sh`) added to the project.
Constraints: `fpga/boolean_host.xdc`. To run another program, set the `FW_FILE` generic.
The program lives only on the Boolean: rebuilding it never touches the Arty bitstream.

Power-up order doesn't matter: with no Boolean attached, the Arty's `rst_n` input is pulled
low, so the chip waits in reset.

## Simulation

```
bash scripts/two_board_sim.sh                        # 5 MHz, 20 ns per wire
MODE=2 CABLE_NS=25 bash scripts/two_board_sim.sh     # 10 MHz, 25 ns per wire
MODE=1 bash scripts/two_board_sim.sh                 # 1 MHz
```
`tb/two_board_tb.v` connects the two board tops exactly as wired above, adds a delay to
every wire and runs the Boolean oscillator slightly off 100 MHz. It passes on the same
checks as `serv_soc_tb`.
