// [TKM-SOC1] interconnect wires: SERV master, QSPI, GPIO and IR sensor slaves
wire [31:0] wb_serv_adr;
wire [31:0] wb_serv_dat;
wire  [3:0] wb_serv_sel;
wire        wb_serv_we;
wire        wb_serv_cyc;
wire        wb_serv_stb;
wire  [2:0] wb_serv_cti;
wire  [1:0] wb_serv_bte;
wire [31:0] wb_serv_rdt;
wire        wb_serv_ack;
wire        wb_serv_err;
wire        wb_serv_rty;
wire [31:0] wb_qqspi0_adr;
wire [31:0] wb_qqspi0_dat;
wire  [3:0] wb_qqspi0_sel;
wire        wb_qqspi0_we;
wire        wb_qqspi0_cyc;
wire        wb_qqspi0_stb;
wire  [2:0] wb_qqspi0_cti;
wire  [1:0] wb_qqspi0_bte;
wire [31:0] wb_qqspi0_rdt;
wire        wb_qqspi0_ack;
wire        wb_qqspi0_err;
wire        wb_qqspi0_rty;
wire [31:0] wb_gpio0_adr;
wire [31:0] wb_gpio0_dat;
wire  [3:0] wb_gpio0_sel;
wire        wb_gpio0_we;
wire        wb_gpio0_cyc;
wire        wb_gpio0_stb;
wire  [2:0] wb_gpio0_cti;
wire  [1:0] wb_gpio0_bte;
wire [31:0] wb_gpio0_rdt;
wire        wb_gpio0_ack;
wire        wb_gpio0_err;
wire        wb_gpio0_rty;
wire [31:0] wb_ir0_adr;
wire [31:0] wb_ir0_dat;
wire  [3:0] wb_ir0_sel;
wire        wb_ir0_we;
wire        wb_ir0_cyc;
wire        wb_ir0_stb;
wire  [2:0] wb_ir0_cti;
wire  [1:0] wb_ir0_bte;
wire [31:0] wb_ir0_rdt;
wire        wb_ir0_ack;
wire        wb_ir0_err;
wire        wb_ir0_rty;

wb_intercon wb_intercon0
   (.wb_clk_i        (wb_clk),
    .wb_rst_i        (wb_rst),
    .wb_serv_adr_i   (wb_serv_adr),
    .wb_serv_dat_i   (wb_serv_dat),
    .wb_serv_sel_i   (wb_serv_sel),
    .wb_serv_we_i    (wb_serv_we),
    .wb_serv_cyc_i   (wb_serv_cyc),
    .wb_serv_stb_i   (wb_serv_stb),
    .wb_serv_cti_i   (wb_serv_cti),
    .wb_serv_bte_i   (wb_serv_bte),
    .wb_serv_rdt_o   (wb_serv_rdt),
    .wb_serv_ack_o   (wb_serv_ack),
    .wb_serv_err_o   (wb_serv_err),
    .wb_serv_rty_o   (wb_serv_rty),
    .wb_qqspi0_adr_o (wb_qqspi0_adr),
    .wb_qqspi0_dat_o (wb_qqspi0_dat),
    .wb_qqspi0_sel_o (wb_qqspi0_sel),
    .wb_qqspi0_we_o  (wb_qqspi0_we),
    .wb_qqspi0_cyc_o (wb_qqspi0_cyc),
    .wb_qqspi0_stb_o (wb_qqspi0_stb),
    .wb_qqspi0_cti_o (wb_qqspi0_cti),
    .wb_qqspi0_bte_o (wb_qqspi0_bte),
    .wb_qqspi0_rdt_i (wb_qqspi0_rdt),
    .wb_qqspi0_ack_i (wb_qqspi0_ack),
    .wb_qqspi0_err_i (wb_qqspi0_err),
    .wb_qqspi0_rty_i (wb_qqspi0_rty),
    .wb_gpio0_adr_o  (wb_gpio0_adr),
    .wb_gpio0_dat_o  (wb_gpio0_dat),
    .wb_gpio0_sel_o  (wb_gpio0_sel),
    .wb_gpio0_we_o   (wb_gpio0_we),
    .wb_gpio0_cyc_o  (wb_gpio0_cyc),
    .wb_gpio0_stb_o  (wb_gpio0_stb),
    .wb_gpio0_cti_o  (wb_gpio0_cti),
    .wb_gpio0_bte_o  (wb_gpio0_bte),
    .wb_gpio0_rdt_i  (wb_gpio0_rdt),
    .wb_gpio0_ack_i  (wb_gpio0_ack),
    .wb_gpio0_err_i  (wb_gpio0_err),
    .wb_gpio0_rty_i  (wb_gpio0_rty),
    .wb_ir0_adr_o    (wb_ir0_adr),
    .wb_ir0_dat_o    (wb_ir0_dat),
    .wb_ir0_sel_o    (wb_ir0_sel),
    .wb_ir0_we_o     (wb_ir0_we),
    .wb_ir0_cyc_o    (wb_ir0_cyc),
    .wb_ir0_stb_o    (wb_ir0_stb),
    .wb_ir0_cti_o    (wb_ir0_cti),
    .wb_ir0_bte_o    (wb_ir0_bte),
    .wb_ir0_rdt_i    (wb_ir0_rdt),
    .wb_ir0_ack_i    (wb_ir0_ack),
    .wb_ir0_err_i    (wb_ir0_err),
    .wb_ir0_rty_i    (wb_ir0_rty));
