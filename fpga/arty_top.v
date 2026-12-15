`default_nettype none
// ---------------------------------------------------------------------------------------
// arty_top - whole TKM-SOC1 system on one Digilent Arty A7 (35T or 100T).
//
// Pre-silicon prototype: the chip RTL (serv_soc) and the FPGA memory emulator
// (spi_mem_emu) run side by side in the same FPGA, wired exactly as the chip and the
// bring-up FPGA would be on the board. This is the same pairing as tb/serv_soc_tb.v.
//
//   CLK100MHZ (100 MHz)  -> clk_sys for spi_mem_emu
//                        -> /10 -> 10 MHz chip clock for serv_soc (as in simulation)
//   ck_rst (red RESET button, active low) restarts the whole system.
//   led[3:0] = gpio_o[3:0]:  LD7 = RUN, LD6 = FAIL, LD5 = PASS, LD4 = heartbeat
//   Pmod JA  = chip pins, for a logic analyser (see arty_a7.xdc)
//   Pmod JB1 = IR obstacle sensor OUT (FC-51 type, 3.3 V supply from JB pin 6/12)
//   USB-UART = status line every 0.25 s (status_uart.v)
//
// ROM image: FW_FILE (1 byte per line, $readmemh), default the silicon self-test image
// sw/selftest/selftest.hex (~2 Hz heartbeat at 10 MHz). Add that file to the Vivado
// project so synthesis can find it by name.
// ---------------------------------------------------------------------------------------
module arty_top #(
    parameter FW_FILE = "selftest.hex"
) (
    input  wire       CLK100MHZ,
    input  wire       ck_rst,       // active low
    output wire [3:0] led,
    output wire [7:0] ja,           // debug: chip pins
    output wire       uart_rxd_out, // status lines to the PC (USB-UART, 115200 8N1)
    input  wire       ir_sensor     // Pmod JB1: IR sensor OUT (low = object)
);
    wire clk_sys = CLK100MHZ;

    // ---- power-on / button reset: rst_sys first, then rst_n to the chip ----
    reg [1:0]  btn_s = 2'b00;
    reg [15:0] por   = 16'd0;       // ~655 us at 100 MHz
    always @(posedge clk_sys) begin
        btn_s <= {btn_s[0], ck_rst};
        if (!btn_s[1])         por <= 16'd0;
        else if (~&por)        por <= por + 1'b1;
    end
    wire rst_sys = (por < 16'd64);  // emulator out of reset first
    wire rst_n   = &por;            // chip released last

    // ---- 10 MHz chip clock: 100 MHz / 10, 50 % duty, on a global buffer ----
    reg [2:0] div = 3'd0;
    reg       chip_clk_r = 1'b0;
    always @(posedge clk_sys) begin
        if (div == 3'd4) begin
            div        <= 3'd0;
            chip_clk_r <= ~chip_clk_r;
        end else begin
            div <= div + 1'b1;
        end
    end
    wire chip_clk;
    BUFG u_chip_bufg (.I(chip_clk_r), .O(chip_clk));

    // ---- the chip ----
    // mark_debug: these nets are kept and offered in Vivado "Set Up Debug" (ILA)
    (* mark_debug = "true" *) wire       sclk, mosi, miso, cs_flash, cs_ram;
    (* mark_debug = "true" *) wire [3:0] gpio_o;
    (* mark_debug = "true" *) wire       ir_pin = ir_sensor;

    serv_soc u_chip (
        .clk(chip_clk), .rst_n(rst_n),
        .sclk(sclk), .mosi(mosi), .miso(miso),
        .cs_flash(cs_flash), .cs_ram(cs_ram),
        .gpio_o(gpio_o),
        .ir_i(ir_pin)
    );

    // ---- the FPGA side: instruction ROM + data RAM over SPI ----
    wire [7:0]  rom_rd, ram_rd;
    wire [31:0] n_reads, n_writes;
    reg  [3:0]  scan = 4'd0, scan_d = 4'd0;   // status readout address (below)

    spi_mem_emu #(.ROM_AW(12), .RAM_AW(12), .ROM_INIT(FW_FILE)) u_mem (
        .clk_sys(clk_sys), .rst_sys(rst_sys),
        .sclk(sclk), .mosi(mosi), .miso(miso),
        .cs_flash_n(cs_flash), .cs_ram_n(cs_ram),
        .host_rom_we(1'b0), .host_ram_we(1'b0), .host_addr({12'd0, scan}), .host_wdata(8'h0),
        .host_rom_rdata(rom_rd), .host_ram_rdata(ram_rd),
        .n_reads(n_reads), .n_writes(n_writes)
    );


    reg [7:0] rb [0:15];
    always @(posedge clk_sys) begin
        scan      <= scan + 1'b1;
        scan_d    <= scan;          // host_ram_rdata is one clock behind host_addr
        rb[scan_d] <= ram_rd;
    end
    (* mark_debug = "true" *) wire [31:0] signature = {rb[3], rb[2], rb[1], rb[0]};
    (* mark_debug = "true" *) wire [7:0]  test_num  = rb[4];
    wire [15:0] ir_count = {rb[9], rb[8]};

    status_uart u_status (
        .clk(clk_sys), .rst(rst_sys),
        .test(test_num), .sig(signature), .gpio(gpio_o),
        .ir(ir_pin), .cnt(ir_count),
        .tx(uart_rxd_out)
    );

    assign led = gpio_o;
    assign ja  = {rst_n, chip_clk_r, gpio_o[0], cs_ram, cs_flash, miso, mosi, sclk};

    wire _unused = &{1'b0, rom_rd, n_reads, n_writes};
endmodule
