`default_nettype none
// ---------------------------------------------------------------------------------------
// arty_chip_top - two-board bring-up, CHIP side: Digilent Arty A7 (35T / 100T).
//
// The Arty A7 stands in for the TKM-SOC1 silicon. It holds only the chip RTL (serv_soc);
// everything the bring-up board would supply comes over Pmod wires from the Boolean
// board (fpga/boolean_host_top.v): chip clock, reset, ROM/RAM over SPI and the IR input.
// Nothing on this board generates the chip clock, as on the real chip.
//
//   Pmod JB  (link A)  <-> Boolean PMOD A : clk, rst_n, SPI memory bus, ir_i
//   Pmod JC  (link B)  <-> Boolean PMOD B : gpio_o[3:0]
//   Pmod JA  (debug)   copy of the chip pins for a logic analyser
//   LD4..LD7           gpio_o[3:0] (heartbeat, PASS, FAIL, RUN)
//   RESET button       extra local reset of the chip (ANDed with rst_n from the Boolean)
// Wiring tables: doc/TWO_BOARD.md.
// ---------------------------------------------------------------------------------------
module arty_chip_top (
    // link A (Pmod JB)
    input  wire       chip_clk_in,   // chip clock from the Boolean (10 MHz or 1 MHz)
    input  wire       chip_rst_n,    // chip reset from the Boolean, active low
    output wire       sclk,
    output wire       mosi,
    input  wire       miso,
    output wire       cs_flash,
    output wire       cs_ram,
    input  wire       ir_i,          // IR sensor level, forwarded by the Boolean
    // link B (Pmod JC)
    output wire [3:0] gpio_o,
    // local
    input  wire       ck_rst,        // red RESET button, active low
    output wire [3:0] led,
    output wire [7:0] ja             // debug copy of the chip pins
);
    wire chip_clk;
    BUFG u_clk_bufg (.I(chip_clk_in), .O(chip_clk));

    // rst_n is a chip pin: serv_soc has its own synchroniser (async assert, sync release)
    wire rst_n = chip_rst_n & ck_rst;

    serv_soc u_chip (
        .clk(chip_clk), .rst_n(rst_n),
        .sclk(sclk), .mosi(mosi), .miso(miso),
        .cs_flash(cs_flash), .cs_ram(cs_ram),
        .gpio_o(gpio_o),
        .ir_i(ir_i)
    );

    assign led = gpio_o;
    assign ja  = {rst_n, chip_clk_in, gpio_o[0], cs_ram, cs_flash, miso, mosi, sclk};
endmodule
