`timescale 1ns/1ps
`default_nettype none
// ---------------------------------------------------------------------------------------
// serv_soc_tb - chip + FPGA memory emulator. Used for RTL, gate-level and post-layout
// (SDF) simulation. Passes when GPIO shows RUN+PASS, the heartbeat toggles twice and the
// RAM signature is 0x600DC0DE.
//   +define+CHIP_HALF=50  -> chip clock 10 MHz (default)     FW: ROM image (hex)
// ---------------------------------------------------------------------------------------
module serv_soc_tb;
`ifndef CHIP_HALF
 `define CHIP_HALF 50
`endif
`ifndef FW
 `define FW "selftest_sim.hex"
`endif
`ifndef TIMEOUT_US
 `define TIMEOUT_US 30000
`endif

    reg clk = 0, clk_sys = 0, rst_n = 0, rst_sys = 1;
    always #(`CHIP_HALF) clk = ~clk;          // chip clock
    always #5              clk_sys = ~clk_sys; // FPGA system clock, 100 MHz

    wire sclk, mosi, miso, cs_flash, cs_ram;
    wire [3:0] gpio_o;

    // IR obstacle sensor model (FC-51 type, OUT low = object present). From 1.5 ms on, an
    // object passes every 1 ms and stays 300 us; each edge bounces three times (1 us
    // glitches), so only a debounced input counts exactly one object per pass.
    reg ir = 1'b1;
    task ir_edge(input level);
        begin
            repeat (3) begin ir = level; #1000; ir = ~level; #1000; end
            ir = level;
        end
    endtask
    initial begin
        #1_500_000;
        forever begin
            ir_edge(1'b0); #300_000;
            ir_edge(1'b1); #700_000;
        end
    end

    serv_soc uut (
        .clk(clk), .rst_n(rst_n),
        .sclk(sclk), .mosi(mosi), .miso(miso),
        .cs_flash(cs_flash), .cs_ram(cs_ram),
        .gpio_o(gpio_o),
        .ir_i(ir)
    );

    wire [7:0]  rom_rd, ram_rd;
    wire [31:0] n_reads, n_writes;
    spi_mem_emu #(.ROM_AW(12), .RAM_AW(12), .ROM_INIT(`FW)) mem 
    (
        .clk_sys(clk_sys), .rst_sys(rst_sys),
        .sclk(sclk), .mosi(mosi), .miso(miso),
        .cs_flash_n(cs_flash), .cs_ram_n(cs_ram),
        .host_rom_we(1'b0), .host_ram_we(1'b0), .host_addr(16'h0), .host_wdata(8'h0),
        .host_rom_rdata(rom_rd), .host_ram_rdata(ram_rd),
        .n_reads(n_reads), .n_writes(n_writes)
    );

    function [31:0] ram_word(input integer a);
        ram_word = {mem.ram[a+3], mem.ram[a+2], mem.ram[a+1], mem.ram[a]};
    endfunction

    integer toggles = 0;
    reg     last_hb = 0;
    real    t_pass = 0;

    initial begin
        $dumpfile("serv_soc.vcd");
        $dumpvars(0, serv_soc_tb);
        #200 rst_sys = 0;
        #1000 rst_n = 1;
    end

    // progress: report each new test number written to RAM[4]
    reg [31:0] last_test = 0;
    always @(posedge clk_sys) if (ram_word(4) !== last_test) begin
        last_test = ram_word(4);
        $display("%10.3f us  test %0d started  (SPI reads %0d, writes %0d)",
                 $realtime/1000.0, last_test, n_reads, n_writes);
    end

    always @(gpio_o) begin
        $display("%10.3f us  GPIO = %b  (RUN=%b PASS=%b FAIL=%b HB=%b)", $realtime/1000.0, gpio_o,
                 gpio_o[3], gpio_o[1], gpio_o[2], gpio_o[0]);
        if (gpio_o[2] === 1'b1) begin
            #1 $display("*** FAIL: RAM signature %h, last test %0d", ram_word(0), ram_word(4));
            $finish;
        end
        if (gpio_o[1] === 1'b1 && t_pass == 0) t_pass = $realtime;
        if (gpio_o[1] === 1'b1 && gpio_o[0] !== last_hb) begin
            last_hb = gpio_o[0];
            toggles = toggles + 1;
            if (toggles >= 3) begin
                if (ram_word(0) == 32'h600DC0DE)
                    $display("*** PASS: self-test passed at %0.3f us, heartbeat running, signature %h, SPI reads %0d writes %0d",
                             t_pass/1000.0, ram_word(0), n_reads, n_writes);
                else
                    $display("*** FAIL: PASS pin set but signature is %h", ram_word(0));
                $finish;
            end
        end
    end

    initial begin
        #(`TIMEOUT_US * 1000);
        $display("*** FAIL: timeout, GPIO=%b, last test %0d, signature %h", gpio_o, ram_word(4), ram_word(0));
        $finish;
    end
endmodule
