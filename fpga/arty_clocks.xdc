

## ---- primary clock: 100 MHz board oscillator ----
create_clock -name sys_clk -period 10.000 -waveform {0.000 5.000} [get_ports CLK100MHZ]

## ---- generated clock: 10 MHz chip clock ----

create_generated_clock -name chip_clk \
    -source [get_pins chip_clk_r_reg/C] -divide_by 10 \
    [get_pins chip_clk_r_reg/Q]

## ---- clock domain crossing ----

set_clock_groups -asynchronous \
    -group [get_clocks sys_clk] \
    -group [get_clocks chip_clk]

## ---- board I/O: no timing relationship to any clock ----
set_false_path -from [get_ports {ck_rst ir_sensor}]
set_false_path -to   [get_ports {led[*] ja[*] uart_rxd_out}]
