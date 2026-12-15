`default_nettype none
// ---------------------------------------------------------------------------------------
// spi_mem_emu - FPGA emulation of the serv_soc instruction ROM and data RAM.
//
// The chip's memory port (wb_qqspi with QUAD_MODE=0) is a plain SPI master:
//   sclk idles high; MOSI changes after the falling sclk edge; the chip samples MISO at
//   the rising sclk edge.  Every access is one CS-low frame:
//     read : 03h, 24-bit byte address, then 32 data bits    (byte at A first, MSB first)
//     write: 02h, 24-bit byte address, then 8/16/32 data bits (byte enables -> length)
//   cs_flash = instruction memory (ROM, read-only), cs_ram = data memory (RAM).
//
// This module runs on the FPGA system clock clk_sys and oversamples sclk/cs/mosi
// through 2-flop synchronisers, so it needs f_sys >= ~8 x f_chip (sclk = f_chip / 2).
// The same file is used as the memory model in the chip testbench.
//
// Host port: the FPGA loads the ROM (and may preload/inspect the RAM) while it holds
// the chip in reset.
//
// Optional switch word: with SW_ADDR >= 0, chip reads of the 2 RAM bytes at SW_ADDR
// (even) return sw_word (little endian) instead of RAM. Used by the Boolean board to
// hand its slide switches to the firmware. Off by default; leave sw_word unconnected.
// ---------------------------------------------------------------------------------------
module spi_mem_emu #(
    parameter ROM_AW   = 12,          // ROM size = 2**ROM_AW bytes (4 KB)
    parameter RAM_AW   = 12,          // RAM size = 2**RAM_AW bytes (4 KB)
    parameter ROM_INIT = "",          // optional $readmemh file (1 byte per line)
    parameter SW_ADDR  = -1           // RAM byte address of the switch word, -1 = none
) (
    input  wire              clk_sys,
    input  wire              rst_sys,
    // chip side
    input  wire              sclk,
    input  wire              mosi,
    output reg               miso,
    input  wire              cs_flash_n,
    input  wire              cs_ram_n,
    // host side
    input  wire              host_rom_we,
    input  wire              host_ram_we,
    input  wire [15:0]       host_addr,
    input  wire [7:0]        host_wdata,
    output reg  [7:0]        host_rom_rdata,
    output reg  [7:0]        host_ram_rdata,
    // status (for LEDs / logic analyser)
    output reg  [31:0]       n_reads,
    output reg  [31:0]       n_writes,
    // optional switch word (SW_ADDR)
    input  wire [15:0]       sw_word
);
    reg [7:0] rom [0:(1<<ROM_AW)-1];
    reg [7:0] ram [0:(1<<RAM_AW)-1];

    integer i;
    initial begin
        for (i = 0; i < (1<<RAM_AW); i = i + 1) ram[i] = 8'h00;
        for (i = 0; i < (1<<ROM_AW); i = i + 1) rom[i] = 8'h00;
        if (ROM_INIT != "") $readmemh(ROM_INIT, rom);
    end

    // ---- synchronisers ----
    reg [2:0] sclk_s, csf_s, csr_s;
    reg [1:0] mosi_s;
    always @(posedge clk_sys) begin
        sclk_s <= {sclk_s[1:0], sclk};
        csf_s  <= {csf_s[1:0],  cs_flash_n};
        csr_s  <= {csr_s[1:0],  cs_ram_n};
        mosi_s <= {mosi_s[0],   mosi};
    end
    wire sclk_rise = (sclk_s[2:1] == 2'b01);
    wire sclk_fall = (sclk_s[2:1] == 2'b10);
    wire sel_flash = ~csf_s[1];
    wire sel_ram   = ~csr_s[1];
    wire selected  = sel_flash | sel_ram;

    // ---- frame state ----
    reg  [5:0]  bitcnt;        // bits received in command + address phase (0..32)
    reg  [31:0] hdr;           // {cmd, addr[23:0]}
    reg  [2:0]  dbit;          // bit index inside the current data byte
    reg  [23:0] addr;          // current byte address in the data phase
    reg  [7:0]  shreg;         // byte being shifted in/out
    reg         data_phase;
    wire [7:0]  cmd = hdr[31:24];

    localparam              SW_EN = (SW_ADDR >= 0);
    localparam [RAM_AW-1:0] SW_A  = SW_EN ? SW_ADDR : 0;
    wire       sw_hit  = SW_EN && (addr[RAM_AW-1:1] == SW_A[RAM_AW-1:1]);
    wire [7:0] ram_rd  = sw_hit ? (addr[0] ? sw_word[15:8] : sw_word[7:0])
                                : ram[addr[RAM_AW-1:0]];
    wire [7:0] rd_byte = sel_flash ? rom[addr[ROM_AW-1:0]] : ram_rd;

    always @(posedge clk_sys) begin
        if (rst_sys || !selected) begin
            bitcnt     <= 0;
            dbit       <= 0;
            data_phase <= 1'b0;
            miso       <= 1'b0;
            if (rst_sys) begin
                n_reads  <= 0;
                n_writes <= 0;
            end
        end else if (!data_phase) begin
            // command + address: sample MOSI on rising sclk
            if (sclk_rise) begin
                hdr    <= {hdr[30:0], mosi_s[1]};
                bitcnt <= bitcnt + 1'b1;
                if (bitcnt == 6'd31) begin
                    data_phase <= 1'b1;
                    addr       <= {hdr[22:0], mosi_s[1]};
                    dbit       <= 0;
                    if (hdr[30:23] == 8'h03) n_reads  <= n_reads + 1'b1;
                    if (hdr[30:23] == 8'h02) n_writes <= n_writes + 1'b1;
                end
            end
        end else if (cmd == 8'h03) begin
            // read: drive the next bit after each falling sclk edge
            if (sclk_fall) begin
                if (dbit == 0) begin
                    miso  <= rd_byte[7];
                    shreg <= {rd_byte[6:0], 1'b0};
                end else begin
                    miso  <= shreg[7];
                    shreg <= {shreg[6:0], 1'b0};
                end
                dbit <= dbit + 1'b1;
                if (dbit == 3'd7) addr <= addr + 1'b1;
            end
        end else if (cmd == 8'h02 && sel_ram) begin
            // write: sample MOSI on rising sclk, store every complete byte
            if (sclk_rise) begin
                shreg <= {shreg[6:0], mosi_s[1]};
                dbit  <= dbit + 1'b1;
                if (dbit == 3'd7) begin
                    ram[addr[RAM_AW-1:0]] <= {shreg[6:0], mosi_s[1]};
                    addr <= addr + 1'b1;
                end
            end
        end
    end

    // ---- host port ----
    always @(posedge clk_sys) begin
        if (host_rom_we) rom[host_addr[ROM_AW-1:0]] <= host_wdata;
        if (host_ram_we && !selected) ram[host_addr[RAM_AW-1:0]] <= host_wdata;
        host_rom_rdata <= rom[host_addr[ROM_AW-1:0]];
        host_ram_rdata <= ram[host_addr[RAM_AW-1:0]];
    end
endmodule
