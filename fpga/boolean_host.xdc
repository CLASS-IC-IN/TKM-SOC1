## boolean_host.xdc - fpga/boolean_host_top.v on a Real Digital Boolean board
## (XC7S50-1CSGA324C). Two-board bring-up, HOST side.
## Clock, buttons, switches, LEDs and UART: Real Digital "Boolean constraints file".
## Pmod pins: read from the Boolean schematic (connector J1, the 2x15 header carrying
## PMOD A and PMOD B; each signal has a 200R series resistor on the board).
##   PMOD A pin 1..4 = J1-1..4,   pin 7..10 = J1-30..27   (pin 5/11 GND, 6/12 3.3 V)
##   PMOD B pin 1..4 = J1-10..13, pin 7..10 = J1-21..18
## Check the J1/PMOD labels on your board's silkscreen before wiring.
## Wiring to the Arty: doc/TWO_BOARD.md.

## 100 MHz oscillator
set_property -dict { PACKAGE_PIN F14 IOSTANDARD LVCMOS33 } [get_ports clk]
create_clock -name sys_clk -period 10.000 -waveform {0.000 5.000} [get_ports clk]

## Buttons (BTN0 = reset)
set_property -dict { PACKAGE_PIN J2  IOSTANDARD LVCMOS33 } [get_ports {btn[0]}]
set_property -dict { PACKAGE_PIN J5  IOSTANDARD LVCMOS33 } [get_ports {btn[1]}]
set_property -dict { PACKAGE_PIN H2  IOSTANDARD LVCMOS33 } [get_ports {btn[2]}]
set_property -dict { PACKAGE_PIN J1  IOSTANDARD LVCMOS33 } [get_ports {btn[3]}]

## Switches (SW0 = 1 MHz chip clock, SW1 = 10 MHz)
set_property -dict { PACKAGE_PIN V2  IOSTANDARD LVCMOS33 } [get_ports {sw[0]}]
set_property -dict { PACKAGE_PIN U2  IOSTANDARD LVCMOS33 } [get_ports {sw[1]}]
set_property -dict { PACKAGE_PIN U1  IOSTANDARD LVCMOS33 } [get_ports {sw[2]}]
set_property -dict { PACKAGE_PIN T2  IOSTANDARD LVCMOS33 } [get_ports {sw[3]}]
set_property -dict { PACKAGE_PIN T1  IOSTANDARD LVCMOS33 } [get_ports {sw[4]}]
set_property -dict { PACKAGE_PIN R2  IOSTANDARD LVCMOS33 } [get_ports {sw[5]}]
set_property -dict { PACKAGE_PIN R1  IOSTANDARD LVCMOS33 } [get_ports {sw[6]}]
set_property -dict { PACKAGE_PIN P2  IOSTANDARD LVCMOS33 } [get_ports {sw[7]}]
set_property -dict { PACKAGE_PIN P1  IOSTANDARD LVCMOS33 } [get_ports {sw[8]}]
set_property -dict { PACKAGE_PIN N2  IOSTANDARD LVCMOS33 } [get_ports {sw[9]}]
set_property -dict { PACKAGE_PIN N1  IOSTANDARD LVCMOS33 } [get_ports {sw[10]}]
set_property -dict { PACKAGE_PIN M2  IOSTANDARD LVCMOS33 } [get_ports {sw[11]}]
set_property -dict { PACKAGE_PIN M1  IOSTANDARD LVCMOS33 } [get_ports {sw[12]}]
set_property -dict { PACKAGE_PIN L1  IOSTANDARD LVCMOS33 } [get_ports {sw[13]}]
set_property -dict { PACKAGE_PIN K2  IOSTANDARD LVCMOS33 } [get_ports {sw[14]}]
set_property -dict { PACKAGE_PIN K1  IOSTANDARD LVCMOS33 } [get_ports {sw[15]}]

## LEDs: LD0..3 chip gpio_o (heartbeat, PASS, FAIL, RUN), LD4 IR object, LD5 chip running,
##       LD6 1 MHz, LD7 10 MHz
set_property -dict { PACKAGE_PIN G1  IOSTANDARD LVCMOS33 } [get_ports {led[0]}]
set_property -dict { PACKAGE_PIN G2  IOSTANDARD LVCMOS33 } [get_ports {led[1]}]
set_property -dict { PACKAGE_PIN F1  IOSTANDARD LVCMOS33 } [get_ports {led[2]}]
set_property -dict { PACKAGE_PIN F2  IOSTANDARD LVCMOS33 } [get_ports {led[3]}]
set_property -dict { PACKAGE_PIN E1  IOSTANDARD LVCMOS33 } [get_ports {led[4]}]
set_property -dict { PACKAGE_PIN E2  IOSTANDARD LVCMOS33 } [get_ports {led[5]}]
set_property -dict { PACKAGE_PIN E3  IOSTANDARD LVCMOS33 } [get_ports {led[6]}]
set_property -dict { PACKAGE_PIN E5  IOSTANDARD LVCMOS33 } [get_ports {led[7]}]
set_property -dict { PACKAGE_PIN E6  IOSTANDARD LVCMOS33 } [get_ports {led[8]}]
set_property -dict { PACKAGE_PIN C3  IOSTANDARD LVCMOS33 } [get_ports {led[9]}]
set_property -dict { PACKAGE_PIN B2  IOSTANDARD LVCMOS33 } [get_ports {led[10]}]
set_property -dict { PACKAGE_PIN A2  IOSTANDARD LVCMOS33 } [get_ports {led[11]}]
set_property -dict { PACKAGE_PIN B3  IOSTANDARD LVCMOS33 } [get_ports {led[12]}]
set_property -dict { PACKAGE_PIN A3  IOSTANDARD LVCMOS33 } [get_ports {led[13]}]
set_property -dict { PACKAGE_PIN B4  IOSTANDARD LVCMOS33 } [get_ports {led[14]}]
set_property -dict { PACKAGE_PIN A4  IOSTANDARD LVCMOS33 } [get_ports {led[15]}]

## USB-UART: FPGA -> PC (status lines, 115200 8N1)
set_property -dict { PACKAGE_PIN U11 IOSTANDARD LVCMOS33 } [get_ports UART_txd]

## ---- link A: PMOD A <-> Arty JB ----
## A1 sclk, A2 mosi, A3 clk, A4 cs_flash, A7 cs_ram, A8 miso, A9 rst_n, A10 ir
set_property -dict { PACKAGE_PIN B13 IOSTANDARD LVCMOS33 PULLUP true }       [get_ports sclk]
set_property -dict { PACKAGE_PIN A13 IOSTANDARD LVCMOS33 PULLDOWN true }     [get_ports mosi]
set_property -dict { PACKAGE_PIN B14 IOSTANDARD LVCMOS33 SLEW SLOW DRIVE 8 } [get_ports chip_clk]
set_property -dict { PACKAGE_PIN A14 IOSTANDARD LVCMOS33 PULLUP true }       [get_ports cs_flash]
set_property -dict { PACKAGE_PIN E12 IOSTANDARD LVCMOS33 PULLUP true }       [get_ports cs_ram]
set_property -dict { PACKAGE_PIN D12 IOSTANDARD LVCMOS33 SLEW SLOW DRIVE 8 } [get_ports miso]
set_property -dict { PACKAGE_PIN C13 IOSTANDARD LVCMOS33 SLEW SLOW DRIVE 8 } [get_ports chip_rst_n]
set_property -dict { PACKAGE_PIN C14 IOSTANDARD LVCMOS33 SLEW SLOW DRIVE 8 } [get_ports ir_o]

## ---- link B: PMOD B <-> Arty JC; IR sensor on PMOD B ----
## B1..B4 = chip gpio_o[0..3];  B7 = IR sensor OUT (sensor VCC on B12, GND on B11)
set_property -dict { PACKAGE_PIN B15 IOSTANDARD LVCMOS33 PULLDOWN true } [get_ports {gpio_i[0]}]
set_property -dict { PACKAGE_PIN A15 IOSTANDARD LVCMOS33 PULLDOWN true } [get_ports {gpio_i[1]}]
set_property -dict { PACKAGE_PIN B17 IOSTANDARD LVCMOS33 PULLDOWN true } [get_ports {gpio_i[2]}]
set_property -dict { PACKAGE_PIN A17 IOSTANDARD LVCMOS33 PULLDOWN true } [get_ports {gpio_i[3]}]
set_property -dict { PACKAGE_PIN B16 IOSTANDARD LVCMOS33 PULLUP true }   [get_ports ir_sensor]

## The chip clock (clk_r, a plain flip-flop driving the chip_clk pin) is not used as a clock
## on this board, so it needs no create_generated_clock here.

## ---- board I/O: asynchronous to sys_clk (synchronised or oversampled inside) ----
set_false_path -from [get_ports {btn[*] sw[*] sclk mosi cs_flash cs_ram gpio_i[*] ir_sensor}]
set_false_path -to   [get_ports {led[*] UART_txd miso chip_clk chip_rst_n ir_o}]

## Bitstream
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property CFGBVS VCCO [current_design]
