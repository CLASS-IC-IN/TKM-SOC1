## arty_chip.xdc - fpga/arty_chip_top.v on a Digilent Arty A7-35T / A7-100T
## Two-board bring-up, CHIP side. Pin locations from the Digilent Arty-A7 master XDC.
## Wiring to the Boolean board: doc/TWO_BOARD.md.

## ---- link A: Pmod JB (high-speed Pmod, no series resistors on the Arty) <-> Boolean PMOD A ----
## JB1 sclk, JB2 mosi, JB3 clk, JB4 cs_flash, JB7 cs_ram, JB8 miso, JB9 rst_n, JB10 ir
## The chip clock is on JB3 = D15 (IO_L12P_T1_MRCC_15), a clock-capable pin, so it reaches
## the BUFG on the dedicated clock route.
set_property -dict { PACKAGE_PIN E15 IOSTANDARD LVCMOS33 SLEW SLOW DRIVE 8 } [get_ports sclk]
set_property -dict { PACKAGE_PIN E16 IOSTANDARD LVCMOS33 SLEW SLOW DRIVE 8 } [get_ports mosi]
set_property -dict { PACKAGE_PIN D15 IOSTANDARD LVCMOS33 PULLDOWN true }     [get_ports chip_clk_in]
set_property -dict { PACKAGE_PIN C15 IOSTANDARD LVCMOS33 SLEW SLOW DRIVE 8 } [get_ports cs_flash]
set_property -dict { PACKAGE_PIN J17 IOSTANDARD LVCMOS33 SLEW SLOW DRIVE 8 } [get_ports cs_ram]
set_property -dict { PACKAGE_PIN J18 IOSTANDARD LVCMOS33 PULLDOWN true }     [get_ports miso]
## no cable -> rst_n pulled low -> chip held in reset
set_property -dict { PACKAGE_PIN K15 IOSTANDARD LVCMOS33 PULLDOWN true }     [get_ports chip_rst_n]
set_property -dict { PACKAGE_PIN J15 IOSTANDARD LVCMOS33 PULLUP true }       [get_ports ir_i]

## ---- link B: Pmod JC <-> Boolean PMOD B ----
## JC1..JC4 = gpio_o[0..3]
set_property -dict { PACKAGE_PIN U12 IOSTANDARD LVCMOS33 SLEW SLOW DRIVE 8 } [get_ports {gpio_o[0]}]
set_property -dict { PACKAGE_PIN V12 IOSTANDARD LVCMOS33 SLEW SLOW DRIVE 8 } [get_ports {gpio_o[1]}]
set_property -dict { PACKAGE_PIN V10 IOSTANDARD LVCMOS33 SLEW SLOW DRIVE 8 } [get_ports {gpio_o[2]}]
set_property -dict { PACKAGE_PIN V11 IOSTANDARD LVCMOS33 SLEW SLOW DRIVE 8 } [get_ports {gpio_o[3]}]

## ---- local ----
## RESET button (red, active low)
set_property -dict { PACKAGE_PIN C2  IOSTANDARD LVCMOS33 } [get_ports ck_rst]
## LD4..LD7 = gpio_o[0..3]: heartbeat, PASS, FAIL, RUN
set_property -dict { PACKAGE_PIN H5  IOSTANDARD LVCMOS33 } [get_ports {led[0]}]
set_property -dict { PACKAGE_PIN J5  IOSTANDARD LVCMOS33 } [get_ports {led[1]}]
set_property -dict { PACKAGE_PIN T9  IOSTANDARD LVCMOS33 } [get_ports {led[2]}]
set_property -dict { PACKAGE_PIN T10 IOSTANDARD LVCMOS33 } [get_ports {led[3]}]
## Pmod JA (debug): 1 sclk, 2 mosi, 3 miso, 4 cs_flash, 7 cs_ram, 8 heartbeat, 9 chip clk, 10 rst_n
set_property -dict { PACKAGE_PIN G13 IOSTANDARD LVCMOS33 } [get_ports {ja[0]}]
set_property -dict { PACKAGE_PIN B11 IOSTANDARD LVCMOS33 } [get_ports {ja[1]}]
set_property -dict { PACKAGE_PIN A11 IOSTANDARD LVCMOS33 } [get_ports {ja[2]}]
set_property -dict { PACKAGE_PIN D12 IOSTANDARD LVCMOS33 } [get_ports {ja[3]}]
set_property -dict { PACKAGE_PIN D13 IOSTANDARD LVCMOS33 } [get_ports {ja[4]}]
set_property -dict { PACKAGE_PIN B18 IOSTANDARD LVCMOS33 } [get_ports {ja[5]}]
set_property -dict { PACKAGE_PIN A18 IOSTANDARD LVCMOS33 } [get_ports {ja[6]}]
set_property -dict { PACKAGE_PIN K16 IOSTANDARD LVCMOS33 } [get_ports {ja[7]}]

## ---- chip clock: 10 MHz at most (Boolean SW1) ----
create_clock -name chip_clk -period 100.000 -waveform {0.000 50.000} [get_ports chip_clk_in]

## ---- chip pins: the SPI protocol (oversampled on the Boolean) sets the timing, not the tools ----
set_false_path -from [get_ports {ck_rst chip_rst_n miso ir_i}]
set_false_path -to   [get_ports {sclk mosi cs_flash cs_ram gpio_o[*] led[*] ja[*]}]

## Bitstream
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property CFGBVS VCCO [current_design]
