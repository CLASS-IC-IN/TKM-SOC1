/*
 * serv_rf_ram.v : SRAM-based RF storage for SERV
 *
 * SPDX-FileCopyrightText: 2019 Olof Kindgren <olof@award-winning.me>
 * SPDX-License-Identifier: ISC
 */
 `default_nettype none

module serv_rf_ram
  #(parameter width=0,
    parameter	EMBEDDED = 0,
    parameter csr_regs=4,
    parameter depth=32*(32-16*EMBEDDED-1*EMBEDDED+csr_regs)/width)
   (input wire i_clk,
    input wire i_rst,
    input wire [$clog2(depth)-1:0] i_waddr,
    input wire [width-1:0] 	   i_wdata,
    input wire 			   i_wen,
    input wire [$clog2(depth)-1:0] i_raddr,
    input wire			   i_ren,
    output wire [width-1:0] 	   o_rdata);

   reg [width-1:0] 		   memory [0:depth-1];
   wire [width-1:0] 		   rdata ;
   reg [$clog2(depth)-1:0] r_raddr ;

   wire wregzero = !(|i_waddr[$clog2(depth)-1:5-$clog2(width)]);

   // [TKM-SOC1] register file storage without reset: maps to smaller flip-flops without a
   // reset input. Register contents are undefined after reset (crt0 initialises sp).
   always @(posedge i_clk) begin
       if (i_wen & (!wregzero))
	        memory[i_waddr-32/width] <= i_wdata;
          r_raddr <= i_raddr-32/width;
        //rdata = memory[i_raddr-32/width];
   end
   assign rdata = memory[r_raddr];
   /* Reads from reg x0 needs to return 0
    Check that the part of the read address corresponding to the register
    is zero and gate the output
    width LSB of reg index $clog2(width)
    2     4                1
    4     3                2
    8     2                3
    16    1                4
    32    0                5
    */
   reg regzero;

   always @(posedge i_clk) begin
     /*if (i_rst) begin
        regzero <= 0;
     end else begin*/
        regzero <= !(|i_raddr[$clog2(depth)-1:5-$clog2(width)]);
     /*end*/
   end

   assign o_rdata = rdata & ~{width{regzero}};

`ifdef SERV_CLEAR_RAM
   integer i;
   initial
     for (i=0;i<depth;i=i+1)
       memory[i] = {width{1'd0}};
`endif
endmodule
