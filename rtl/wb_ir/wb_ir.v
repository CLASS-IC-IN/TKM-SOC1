`default_nettype none
// ---------------------------------------------------------------------------------------
// wb_ir - [TKM-SOC1] Wishbone slave for a digital IR obstacle sensor (FC-51 / TCRT5000
// type module: VCC, GND, OUT). The module's OUT pin goes LOW when an object is in front
// of it (set by the trimmer pot on the module).
//
// Base address 0x9200_0000 (see wb_intercon.v). Use word accesses (lw / sw) only.
//
//   off  name      access  bits
//   0x00 STATUS    R / W1C [0] RAW     synchronised pin level (not debounced)
//                          [1] DETECT  debounced, polarity applied: 1 = object present
//                          [2] EVENT   sticky: set when DETECT goes 0 -> 1.
//                                      Write 1 to bit 2 to clear it.
//   0x04 COUNT     R / W   [15:0] number of 0 -> 1 DETECT edges (wraps). Any write clears it.
//   0x08 CTRL      R / W   [0] ACTIVE_LOW  1 (reset) = pin low means object present
//   0x0C DEBOUNCE  R / W   [15:0] clock cycles the pin must stay stable before DETECT
//                          follows it. Reset 10000 = 1 ms at a 10 MHz chip clock.
//
// The pin is asynchronous to the chip clock, so it passes through a 2-flop synchroniser
// before anything else looks at it. The CPU only ever sees registered values, so a read
// takes two clocks and never waits on the sensor. ack is a one-cycle pulse (as in gpio).
// ---------------------------------------------------------------------------------------
module wb_ir #(
    parameter [15:0] DEBOUNCE_RESET = 16'd10000
) (
    input  wire        wb_clk,
    input  wire        wb_rst,
    input  wire [1:0]  wb_adr_i,     // = byte address [3:2]
    input  wire [31:0] wb_dat_i,
    input  wire        wb_we_i,
    input  wire        wb_cyc_i,
    input  wire        wb_stb_i,
    output reg  [31:0] wb_dat_o,
    output reg         wb_ack_o,
    output wire        wb_err_o,
    output wire        wb_rty_o,
    input  wire        ir_i          // sensor OUT pin (asynchronous)
);
    assign wb_err_o = 1'b0;
    assign wb_rty_o = 1'b0;

    // ---- 2-flop synchroniser (reset to the idle level of an active-low sensor) ----
    reg [1:0] sync;
    always @(posedge wb_clk) begin
        if (wb_rst) sync <= 2'b11;
        else        sync <= {sync[0], ir_i};
    end
    wire raw = sync[1];

    // ---- registers ----
    reg        active_low;
    reg [15:0] debounce;
    reg [15:0] db_cnt;
    reg        stable;               // debounced pin level
    reg        detect_d;
    reg        event_flag;
    reg [15:0] count;

    wire detect = stable ^ active_low;   // 1 = object present
    wire rise   = detect & ~detect_d;

    wire access = wb_cyc_i & wb_stb_i & ~wb_ack_o;
    wire wr     = access &  wb_we_i;
    wire rd     = access & ~wb_we_i;

    always @(posedge wb_clk) begin
        if (wb_rst) begin
            active_low <= 1'b1;
            debounce   <= DEBOUNCE_RESET;
            db_cnt     <= 16'd0;
            stable     <= 1'b1;
            detect_d   <= 1'b0;
            event_flag <= 1'b0;
            count      <= 16'd0;
            wb_ack_o   <= 1'b0;
            wb_dat_o   <= 32'd0;
        end else begin
            // debounce: follow the pin only after it has differed for `debounce` cycles
            if (raw == stable)            db_cnt <= 16'd0;
            else if (db_cnt >= debounce) begin stable <= raw; db_cnt <= 16'd0; end
            else                          db_cnt <= db_cnt + 16'd1;

            detect_d <= detect;

            // bus writes
            if (wr) case (wb_adr_i)
                2'd0: if (wb_dat_i[2]) event_flag <= 1'b0;
                2'd1: count      <= 16'd0;
                2'd2: active_low <= wb_dat_i[0];
                2'd3: debounce   <= wb_dat_i[15:0];
            endcase

            // a new detection wins over a clear in the same cycle, so no event is lost
            if (rise) begin
                event_flag <= 1'b1;
                count      <= count + 16'd1;
            end

            // bus reads (registered) and the one-cycle ack
            wb_ack_o <= access;
            if (rd) case (wb_adr_i)
                2'd0: wb_dat_o <= {29'd0, event_flag, detect, raw};
                2'd1: wb_dat_o <= {16'd0, count};
                2'd2: wb_dat_o <= {31'd0, active_low};
                2'd3: wb_dat_o <= {16'd0, debounce};
            endcase
        end
    end
endmodule
`default_nettype wire
