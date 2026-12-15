`default_nettype none
// ---------------------------------------------------------------------------------------
// status_uart - prints the self-test status to the PC over the board's USB-UART.
//
// Every PERIOD clocks it sends one line (115200 baud, 8N1 at 100 MHz):
//     T=0A S=600DC0DE G=B I=1 C=0000
//   T = last test started (RAM[4]), S = signature (RAM[0]), G = gpio_o (hex)
//   I = IR sensor pin level (1 = nothing in front), C = RAM[8] (IR count in ir_demo)
//   S = 600DC0DE: all tests passed;  S = BAD000nn: test nn failed;  00000000: not finished
// Values are snapshotted at the start of each line.
// ---------------------------------------------------------------------------------------
module status_uart #(
    parameter CLKS_PER_BIT = 868,          // 100 MHz / 115200
    parameter PERIOD       = 25_000_000    // one line every 0.25 s
) (
    input  wire        clk,
    input  wire        rst,
    input  wire [7:0]  test,
    input  wire [31:0] sig,
    input  wire [3:0]  gpio,
    input  wire        ir,
    input  wire [15:0] cnt,
    output reg         tx
);
    localparam NCHARS = 32;                // "T=xx S=xxxxxxxx G=x I=x C=xxxx\r\n"

    function [7:0] hex(input [3:0] n);
        hex = (n < 4'd10) ? (8'h30 + n) : (8'h37 + n);   // '0'.., 'A'..
    endfunction

    reg [7:0]  s_test;
    reg [31:0] s_sig;
    reg [3:0]  s_gpio;
    reg        s_ir;
    reg [15:0] s_cnt;
    reg [4:0]  idx;
    reg [7:0]  ch;
    always @* begin
        case (idx)
            5'd0:  ch = "T";
            5'd1:  ch = "=";
            5'd2:  ch = hex(s_test[7:4]);
            5'd3:  ch = hex(s_test[3:0]);
            5'd4:  ch = " ";
            5'd5:  ch = "S";
            5'd6:  ch = "=";
            5'd7:  ch = hex(s_sig[31:28]);
            5'd8:  ch = hex(s_sig[27:24]);
            5'd9:  ch = hex(s_sig[23:20]);
            5'd10: ch = hex(s_sig[19:16]);
            5'd11: ch = hex(s_sig[15:12]);
            5'd12: ch = hex(s_sig[11:8]);
            5'd13: ch = hex(s_sig[7:4]);
            5'd14: ch = hex(s_sig[3:0]);
            5'd15: ch = " ";
            5'd16: ch = "G";
            5'd17: ch = "=";
            5'd18: ch = hex(s_gpio);
            5'd19: ch = " ";
            5'd20: ch = "I";
            5'd21: ch = "=";
            5'd22: ch = s_ir ? "1" : "0";
            5'd23: ch = " ";
            5'd24: ch = "C";
            5'd25: ch = "=";
            5'd26: ch = hex(s_cnt[15:12]);
            5'd27: ch = hex(s_cnt[11:8]);
            5'd28: ch = hex(s_cnt[7:4]);
            5'd29: ch = hex(s_cnt[3:0]);
            5'd30: ch = 8'h0D;
            default: ch = 8'h0A;
        endcase
    end

    reg [31:0] timer;
    reg [15:0] baud;
    reg [3:0]  nbit;     // 0 = idle, 1..10 = start, 8 data, stop
    reg [9:0]  shift;
    reg        sending;

    always @(posedge clk) begin
        if (rst) begin
            tx <= 1'b1; timer <= 0; baud <= 0; nbit <= 0; idx <= 0; sending <= 1'b0;
        end else begin
            timer <= (timer == PERIOD - 1) ? 32'd0 : timer + 1'b1;
            if (!sending && timer == 0) begin
                sending <= 1'b1;
                idx     <= 0;
                s_test  <= test;
                s_sig   <= sig;
                s_gpio  <= gpio;
                s_ir    <= ir;
                s_cnt   <= cnt;
            end
            if (sending) begin
                if (nbit == 0) begin                       // load next character
                    shift <= {1'b1, ch, 1'b0};
                    nbit  <= 4'd1;
                    baud  <= 0;
                end else if (baud == CLKS_PER_BIT - 1) begin
                    baud <= 0;
                    if (nbit == 4'd10) begin
                        nbit <= 0;
                        if (idx == NCHARS - 1) sending <= 1'b0;
                        else                   idx <= idx + 1'b1;
                    end else begin
                        nbit <= nbit + 1'b1;
                    end
                end else begin
                    baud <= baud + 1'b1;
                end
                if (nbit != 0) tx <= shift[nbit - 1];
            end else begin
                tx <= 1'b1;
            end
        end
    end
endmodule
