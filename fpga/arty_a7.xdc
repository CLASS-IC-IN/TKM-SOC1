## arty_a7.xdc - constraints for fpga/arty_top.v on a Digilent Arty A7-35T / A7-100T
## (pin locations from the Digilent Arty-A7 master XDC)

## Pins and I/O only. Clock and timing constraints are in arty_clocks.xdc.

## 100 MHz board clock
set_property -dict { PACKAGE_PIN E3  IOSTANDARD LVCMOS33 } [get_ports CLK100MHZ]

## RESET button (red, active low)
set_property -dict { PACKAGE_PIN C2  IOSTANDARD LVCMOS33 } [get_ports ck_rst]

## LEDs LD4..LD7 = gpio_o[0..3]: heartbeat, PASS, FAIL, RUN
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

## USB-UART: FPGA -> PC (status lines, 115200 8N1)
set_property -dict { PACKAGE_PIN D10 IOSTANDARD LVCMOS33 } [get_ports uart_rxd_out]

## IR obstacle sensor (FC-51 type) OUT on Pmod JB pin 1. Power the sensor from JB pin 6
## (VCC 3.3 V) and pin 5 (GND). Pull-up keeps "no object" when nothing is connected.
set_property -dict { PACKAGE_PIN E15 IOSTANDARD LVCMOS33 PULLUP true } [get_ports ir_sensor]

## Bitstream
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property CFGBVS VCCO [current_design]
