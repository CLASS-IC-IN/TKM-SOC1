`default_nettype none
// ---------------------------------------------------------------------------------------
// boolean_host_top - two-board bring-up, HOST side: Real Digital Boolean board (XC7S50).
//
// The Boolean board plays the bring-up FPGA for the chip on the Arty A7
// (fpga/arty_chip_top.v). It holds everything that is not the chip:
//   * chip clock (from 100 MHz): 5 MHz default, SW0 up = 1 MHz, SW1 up = 10 MHz.
//     Every SPI bit crosses the wires three times (clk -> sclk -> miso) inside one chip
//     clock, so 10 MHz only works with short wires (see doc/TWO_BOARD.md).
//   * chip reset rst_n (released after the memory emulator), BTN0 = reset
//   * spi_mem_emu: instruction ROM (FW_FILE) + data RAM, served over SPI
//   * IR obstacle sensor input, forwarded to the chip's ir_i pin
//   * status_uart: status line to the PC over the USB-UART every 0.25 s
//   * test select: SW2..SW11 = self-test 1..10 (up = run it, all down = run all). The
//     chip reads them as a 16-bit word at RAM 0x0100_000C (spi_mem_emu SW_ADDR).
//   * SW12 up = fault injection: every selected test corrupts its own result -> FAIL
//   * LEDs: LD0..LD3 = chip gpio_o, LD4 = IR (on = object), LD5 = chip out of reset,
//           LD6 = 1 MHz mode, LD7 = 10 MHz mode, LD8..LD11 = number of the test running
//           (or the one that failed)
//
//   PMOD A (link A) <-> Arty JB : clk, rst_n, SPI memory bus, ir
//   PMOD B (link B) <-> Arty JC : gpio_o[3:0];  PMOD B pin 7 = IR sensor OUT
// Wiring tables: doc/TWO_BOARD.md.
// ---------------------------------------------------------------------------------------
module boolean_host_top #(
    parameter FW_FILE      = "selftest.hex",
    parameter POR_BITS     = 16,           // reset length 2**POR_BITS clocks (~655 us)
    parameter UART_PERIOD  = 25_000_000    // clocks between status lines (0.25 s)
) (
    input  wire        clk,             // 100 MHz oscillator
    input  wire [3:0]  btn,             // BTN0 = reset (active high)
    input  wire [15:0] sw,              // SW0 1 MHz, SW1 10 MHz, SW2..11 tests 1..10, SW12 fault
    output wire [15:0] led,
    output wire        UART_txd,        // to the PC (115200 8N1)
    // link A (PMOD A)
    output wire        chip_clk,
    output wire        chip_rst_n,
    input  wire        sclk,
    input  wire        mosi,
    output wire        miso,
    input  wire        cs_flash,
    input  wire        cs_ram,
    output wire        ir_o,            // IR level to the chip
    // link B (PMOD B)
    input  wire [3:0]  gpio_i,          // chip gpio_o
    input  wire        ir_sensor        // IR sensor OUT (low = object)
);
    wire clk_sys = clk;

    // ---- power-on / button reset: emulator out of reset first, chip released last ----
    reg [1:0]          btn_s = 2'b00;
    reg [POR_BITS-1:0] por   = 0;
    always @(posedge clk_sys) begin
        btn_s <= {btn_s[0], btn[0]};
        if (btn_s[1])     por <= 0;
        else if (~&por)   por <= por + 1'b1;
    end
    wire rst_sys = (por < 64);
    reg  rst_n_r = 1'b0;                 // registered: clean edge on the wire
    always @(posedge clk_sys) rst_n_r <= &por;
    assign chip_rst_n = rst_n_r;

    // ---- chip clock: toggles every half+1 clocks of 100 MHz ----
    //   SW0 up: 1 MHz (49)   SW1 up: 10 MHz (4)   both down: 5 MHz (9)   SW0 wins
    // The compare is >=, so moving a switch while running only stretches one half period.
    reg [1:0] sw0_s = 2'b00, sw1_s = 2'b00;
    reg [5:0] div   = 6'd0;
    reg       clk_r = 1'b0;
    wire [5:0] half = sw0_s[1] ? 6'd49 : sw1_s[1] ? 6'd4 : 6'd9;
    always @(posedge clk_sys) begin
        sw0_s <= {sw0_s[0], sw[0]};
        sw1_s <= {sw1_s[0], sw[1]};
        if (div >= half) begin
            div   <= 6'd0;
            clk_r <= ~clk_r;
        end else begin
            div <= div + 1'b1;
        end
    end
    assign chip_clk = clk_r;             // straight from a flip-flop to the pin

    // ---- test-select SW2..SW11 + fault SW12 -> firmware (RAM word 0x0100_000C) ----
    reg [10:0] tsel_s1 = 11'd0, tsel = 11'd0;
    always @(posedge clk_sys) begin
        tsel_s1 <= sw[12:2];
        tsel    <= tsel_s1;
    end

    // ---- memory emulator (sclk, mosi, cs_* are synchronised inside) ----
    wire [7:0]  rom_rd, ram_rd;
    wire [31:0] n_reads, n_writes;
    reg  [3:0]  scan = 4'd0, scan_d = 4'd0;

    spi_mem_emu #(.ROM_AW(12), .RAM_AW(12), .ROM_INIT(FW_FILE), .SW_ADDR(12)) u_mem (
        .clk_sys(clk_sys), .rst_sys(rst_sys),
        .sclk(sclk), .mosi(mosi), .miso(miso),
        .cs_flash_n(cs_flash), .cs_ram_n(cs_ram),
        .host_rom_we(1'b0), .host_ram_we(1'b0), .host_addr({12'd0, scan}), .host_wdata(8'h0),
        .host_rom_rdata(rom_rd), .host_ram_rdata(ram_rd),
        .n_reads(n_reads), .n_writes(n_writes),
        .sw_word({5'd0, tsel})
    );

    // RAM bytes 0..15 for the status line (signature, test number, IR count)
    reg [7:0] rb [0:15];
    always @(posedge clk_sys) begin
        scan       <= scan + 1'b1;
        scan_d     <= scan;
        rb[scan_d] <= ram_rd;
    end

    // ---- IR sensor: passed to the chip unchanged (the chip debounces it) ----
    assign ir_o = ir_sensor;

    // ---- chip GPIO and IR level into this clock domain ----
    reg [3:0] gpio_s1 = 4'd0, gpio_s = 4'd0;
    reg [1:0] ir_s = 2'b11;
    always @(posedge clk_sys) begin
        gpio_s1 <= gpio_i;
        gpio_s  <= gpio_s1;
        ir_s    <= {ir_s[0], ir_sensor};
    end

    status_uart #(.PERIOD(UART_PERIOD)) u_status (
        .clk(clk_sys), .rst(rst_sys),
        .test(rb[4]), .sig({rb[3], rb[2], rb[1], rb[0]}), .gpio(gpio_s),
        .ir(ir_s[1]), .cnt({rb[9], rb[8]}),
        .tx(UART_txd)
    );

    assign led = {4'd0, rb[4][3:0], ~sw0_s[1] & sw1_s[1], sw0_s[1], rst_n_r, ~ir_s[1], gpio_s};

    wire _unused = &{1'b0, btn[3:1], sw[15:13], rom_rd, n_reads, n_writes};
endmodule
