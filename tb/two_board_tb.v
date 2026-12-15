`timescale 1ns/1ps
`default_nettype none
// ---------------------------------------------------------------------------------------
// two_board_tb - Arty A7 (arty_chip_top) + Boolean (boolean_host_top) wired by Pmod
// "cables" with a delay of CABLE_NS each way (wire + pins + 200R series resistors).
// The chip clock reaches the Arty one cable delay after it leaves the Boolean, as on the
// bench. Passes like serv_soc_tb: RUN+PASS, heartbeat toggling, signature 0x600DC0DE.
//   +define+CABLE_NS=n   one-way delay (default 20)
//   +define+MODE=0|1|2   chip clock 5 MHz (default) | 1 MHz (SW0) | 10 MHz (SW1)
//   +define+TSEL=n       switches SW2..SW12 (bit n-1 = test n, 0 = all; bit 10 = fault)
//   +define+EXPECT_FAIL  pass when the firmware reports FAIL (fault-injection check)
// ---------------------------------------------------------------------------------------
module two_board_tb;
`ifndef CABLE_NS
 `define CABLE_NS 20
`endif
`ifndef FW
 `define FW "selftest_sim.hex"
`endif
`ifndef TIMEOUT_US
 `define TIMEOUT_US 30000
`endif
`ifndef MODE
 `define MODE 0
`endif
`ifndef TSEL
 `define TSEL 0
`endif

    // Boolean 100 MHz oscillator, deliberately a little off from a round number
    reg clk_bool = 0;
    always #4.987 clk_bool = ~clk_bool;

    reg ir_sensor = 1'b1;                // no object
    reg [3:0] btn = 4'd0;
    wire [10:0] tsel = `TSEL;
    wire [15:0] sw = {3'd0, tsel, `MODE == 2, `MODE == 1};

    // Boolean side of the wires
    wire b_clk, b_rst_n, b_miso, b_ir;
    wire b_sclk, b_mosi, b_csf, b_csr;
    wire [3:0] b_gpio;
    // Arty side of the wires
    wire a_clk, a_rst_n, a_miso, a_ir;
    wire a_sclk, a_mosi, a_csf, a_csr;
    wire [3:0] a_gpio;

    // link A / link B: transport delay each way
    assign #(`CABLE_NS) a_clk   = b_clk;
    assign #(`CABLE_NS) a_rst_n = b_rst_n;
    assign #(`CABLE_NS) a_miso  = b_miso;
    assign #(`CABLE_NS) a_ir    = b_ir;
    assign #(`CABLE_NS) b_sclk  = a_sclk;
    assign #(`CABLE_NS) b_mosi  = a_mosi;
    assign #(`CABLE_NS) b_csf   = a_csf;
    assign #(`CABLE_NS) b_csr   = a_csr;
    assign #(`CABLE_NS) b_gpio  = a_gpio;

    wire [15:0] b_led;
    wire        b_tx;
    boolean_host_top #(.FW_FILE(`FW), .POR_BITS(8), .UART_PERIOD(5000)) host (
        .clk(clk_bool), .btn(btn), .sw(sw), .led(b_led), .UART_txd(b_tx),
        .chip_clk(b_clk), .chip_rst_n(b_rst_n),
        .sclk(b_sclk), .mosi(b_mosi), .miso(b_miso),
        .cs_flash(b_csf), .cs_ram(b_csr), .ir_o(b_ir),
        .gpio_i(b_gpio), .ir_sensor(ir_sensor)
    );

    wire [3:0] a_led;
    wire [7:0] a_ja;
    arty_chip_top chip (
        .chip_clk_in(a_clk), .chip_rst_n(a_rst_n),
        .sclk(a_sclk), .mosi(a_mosi), .miso(a_miso),
        .cs_flash(a_csf), .cs_ram(a_csr), .ir_i(a_ir),
        .gpio_o(a_gpio),
        .ck_rst(1'b1), .led(a_led), .ja(a_ja)
    );

    function [31:0] ram_word(input integer a);
        ram_word = {host.u_mem.ram[a+3], host.u_mem.ram[a+2], host.u_mem.ram[a+1], host.u_mem.ram[a]};
    endfunction

    integer toggles = 0;
    reg     last_hb = 0;
    real    t_pass = 0;

    initial begin
        $display("chip clock %0s MHz, cable delay %0d ns each way",
                 (`MODE == 1) ? "1" : (`MODE == 2) ? "10" : "5", `CABLE_NS);
    end

    reg [31:0] last_test = 0;
    always @(posedge clk_bool) if (ram_word(4) !== last_test) begin
        last_test = ram_word(4);
        $display("%10.3f us  test %0d started", $realtime/1000.0, last_test);
    end

    // judged on what the Boolean sees (gpio after the cable)
    always @(b_gpio) begin
        $display("%10.3f us  GPIO = %b  (RUN=%b PASS=%b FAIL=%b HB=%b)", $realtime/1000.0, b_gpio,
                 b_gpio[3], b_gpio[1], b_gpio[2], b_gpio[0]);
        if (b_gpio[2] === 1'b1) begin
`ifdef EXPECT_FAIL
            #1 $display("*** PASS: FAIL reported as expected: signature %h, test %0d, Boolean LD11..8 = %b",
                        ram_word(0), ram_word(4), host.led[11:8]);
`else
            #1 $display("*** FAIL: RAM signature %h, last test %0d", ram_word(0), ram_word(4));
`endif
            $finish;
        end
        if (b_gpio[1] === 1'b1 && t_pass == 0) t_pass = $realtime;
        if (b_gpio[1] === 1'b1 && b_gpio[0] !== last_hb) begin
            last_hb = b_gpio[0];
            toggles = toggles + 1;
            if (toggles >= 3) begin
                if (ram_word(0) == 32'h600DC0DE)
                    $display("*** PASS: two-board self-test passed at %0.3f us, signature %h, SPI reads %0d writes %0d",
                             t_pass/1000.0, ram_word(0), host.n_reads, host.n_writes);
                else
                    $display("*** FAIL: PASS pin set but signature is %h", ram_word(0));
                $finish;
            end
        end
    end

    initial begin
        #(`TIMEOUT_US * 1000);
        $display("*** FAIL: timeout, GPIO=%b, last test %0d, signature %h", b_gpio, ram_word(4), ram_word(0));
        $finish;
    end
endmodule

// Behavioural stand-in for the Xilinx global clock buffer (simulation only)
module BUFG (input wire I, output wire O);
    assign O = I;
endmodule
