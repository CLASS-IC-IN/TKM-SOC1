`default_nettype none
// ---------------------------------------------------------------------------------------
// serv_soc - TKM-SOC1 chip top (SERV RV32E SoC).
// (Core cell name in the flow is serv_soc; the chip top cell is TKM_SOC1.)
//
// Pins (12 signals, all unidirectional):
//   clk, rst_n           in   clock / active-low reset (both driven by the bring-up FPGA)
//   sclk, mosi           out  SPI mode 0 memory port (QUAD_MODE=0 in wb_qqspi)
//   miso                 in
//   cs_flash             out  chip select: instruction memory (0x0000_0000), FPGA emulates ROM
//   cs_ram               out  chip select: data memory (0x0100_0000), FPGA emulates RAM
//   gpio_o[3:0]          out  GPIO 0x9100_0000 bits [3:0] (LED / PASS / FAIL / heartbeat)
//   ir_i                 in   IR obstacle sensor OUT (0x9200_0000, wb_ir; low = object)
// ---------------------------------------------------------------------------------------
module serv_soc (
    input  wire       clk,
    input  wire       rst_n,
    output wire       sclk,
    output wire       mosi,
    input  wire       miso,
    output wire       cs_flash,
    output wire       cs_ram,
    output wire [3:0] gpio_o,
    input  wire       ir_i
);
    // 2-flop reset synchroniser (async assert, sync release) - same as the TT top
    reg [1:0] rst_sync;
    always @(posedge clk, negedge rst_n) begin
        if (~rst_n) begin
            rst_sync <= 2'b10;
        end else begin
            rst_sync[0] <= rst_n;   // = 1'b1 here; written this way so synthesis needs no tie-high cell
            rst_sync[1] <= ~rst_sync[0];
        end
    end
    wire rst = rst_sync[1];

    wire [7:0] gpio0_o;
    wire [1:0] ce;
    wire       sio0_o, sio1_o, sio2_o, sio3_o;
    wire [3:0] sio_oe;

    serv_soc_wb #(
        .width(1),
        .EMBEDDED(1),
        .PRE_REGISTER(1),
        .reset_pc(32'h00000000),
        .reset_strategy("MINI"),
        .sim(0),
        .debug(0),
        .with_c(0),
        .with_csr(0),
        .with_mdu(0)
    ) soc (
        .clock          (clk),
        .reset          (rst),
        .sclk           (sclk),
        .sio0_si_mosi_i (1'b0),
        .sio1_so_miso_i (miso),
        .sio2_i         (1'b0),
        .sio3_i         (1'b0),
        .sio0_si_mosi_o (sio0_o),
        .sio1_so_miso_o (sio1_o),
        .sio2_o         (sio2_o),
        .sio3_o         (sio3_o),
        .sio_oe         (sio_oe),
        .ce             (ce),
        .gpio0_i        (8'h00),
        .gpio0_o        (gpio0_o),
        .gpio0_dir_o    (),
        .ir_i           (ir_i)
    );

    assign mosi     = sio0_o;
    assign cs_flash = ce[0];
    assign cs_ram   = ce[1];
    assign gpio_o   = gpio0_o[3:0];

    // unused: sio1..3 outputs and output enables (single-bit SPI only)
    wire _unused = &{1'b0, sio1_o, sio2_o, sio3_o, sio_oe, gpio0_o[7:4]};
endmodule
