`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/13/2026 08:50:03 PM
// Design Name: 
// Module Name: rx_top_tb
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module rx_top_tb;
parameter CLK_PERIOD = 20; // 50 MHz system clock

reg clk_i;
reg rst_n_i;
wire baud_tick;
reg [7:0] dlr_lsb;
reg [7:0] dlr_msb;

reg rxd_i;
reg [1:0] char_len_sel_i;
reg parity_en_i;
reg even_parity_sel_i;
reg stick_parity_en_i;
reg rbr_rd_i;
reg lsr_rd_i;

wire [7:0] rbr_data_o;
wire data_rdy_o;
wire overrun_err_o;
wire parity_err_o;
wire framing_err_o;
wire break_cond_o;
wire rx_ready_n_o;

integer pass_cnt = 0;
integer fail_cnt = 0;

localparam integer CLKS_PER_TICK = 2; // divisor = 32 -> 2 clk / tick
localparam integer CLKS_PER_BIT  = CLKS_PER_TICK * 16;

rx_top u_dut (
.clk_i (clk_i),
.rst_n_i(rst_n_i),
.baud_tick_i (baud_tick),
.rxd_i (rxd_i),
.char_len_sel_i (char_len_sel_i),
.parity_en_i (parity_en_i),
.even_parity_sel_i (even_parity_sel_i),
.stick_parity_en_i (stick_parity_en_i),
.rbr_rd_i (rbr_rd_i),
.lsr_rd_i (lsr_rd_i),
.rbr_data_o (rbr_data_o),
.data_rdy_o (data_rdy_o),
.overrun_err_o (overrun_err_o),
.parity_err_o (parity_err_o),
.framing_err_o (framing_err_o),
.break_cond_o (break_cond_o),
.rx_ready_n_o (rx_ready_n_o)
);

initial begin
clk_i = 0;
forever #(CLK_PERIOD/2) clk_i = ~clk_i;
end

task reset_dut;
begin
rst_n_i = 0;
rxd_i = 1'b1; // Idle state 1
char_len_sel_i = 2'b11; // M?c ??nh 8-bit
parity_en_i = 1'b0;
even_parity_sel_i = 1'b0;
stick_parity_en_i = 1'b0;
rbr_rd_i = 1'b0;
lsr_rd_i = 1'b0;
{dlr_msb, dlr_lsb}= 16'd32; // 1 baud_tick = 2 clk_i
repeat (10) @(posedge clk_i);
rst_n_i = 1;
repeat (5) @(posedge clk_i);
end
endtask

// (Scoreboard Assertion)
task check_rx_status;
input [255:0] tc_name;
input [7:0] exp_data;
input exp_rdy;
input exp_ov;
input exp_pe;
input exp_fe;
input exp_brk;
begin
#1; // sen data clk
if ((rbr_data_o    === exp_data) &&
(data_rdy_o    === exp_rdy)  &&
(rx_ready_n_o  === ~exp_rdy) &&
(overrun_err_o === exp_ov)   &&
(parity_err_o  === exp_pe)   &&
(framing_err_o === exp_fe)   &&
(break_cond_o  === exp_brk)) begin
$display("[PASS] %0s | Data=0x%h, Rdy=%b, Err(O/P/F/B)=%b%b%b%b",
         tc_name, rbr_data_o, data_rdy_o, overrun_err_o, parity_err_o, framing_err_o, break_cond_o);
pass_cnt = pass_cnt + 1;
end else begin
$display("[FAIL] %0s", tc_name);
$display(" EXP: Data=0x%h, Rdy=%b, Err(O/P/F/B)=%b%b%b%b",exp_data, exp_rdy, exp_ov, exp_pe, exp_fe, exp_brk);
$display("GOT: Data=0x%h, Rdy=%b, Err(O/P/F/B)=%b%b%b%b",rbr_data_o, data_rdy_o, overrun_err_o, parity_err_o, framing_err_o, break_cond_o);
fail_cnt = fail_cnt + 1;
end
end
endtask

// Task sending frame UART
task send_uart_frame;
input [7:0] data;
input inject_pe; // sai bit Parity
input inject_fe; // Stop bit = 0
integer i, num_bits;
reg p_bit;
reg [7:0] masked_data;
begin
num_bits = char_len_sel_i + 5;
masked_data = 8'h00;

// 1. Start bit (0)
rxd_i = 1'b0;
repeat (CLKS_PER_BIT) @(posedge clk_i);

// 2. Data bits (LSB first)
for (i = 0; i < num_bits; i = i + 1) begin
rxd_i = data[i];
masked_data[i] = data[i];
repeat (CLKS_PER_BIT) @(posedge clk_i);
end

// 3. Parity bit
if (parity_en_i) begin
if (stick_parity_en_i)
    p_bit = ~even_parity_sel_i;
else
    p_bit = even_parity_sel_i ? (^masked_data) : (~^masked_data);

rxd_i = inject_pe ? ~p_bit : p_bit;
repeat (CLKS_PER_BIT) @(posedge clk_i);
end

// 4. Stop bit
rxd_i = inject_fe ? 1'b0 : 1'b1;
repeat (CLKS_PER_BIT) @(posedge clk_i);

rxd_i = 1'b1;
end
endtask

// Task t?o xung ??c RBR (1 chu k? clock)
task read_rbr;
begin
@(posedge clk_i);
rbr_rd_i = 1'b1;
@(posedge clk_i);
rbr_rd_i = 1'b0;
end
endtask

// Task t?o xung ??c LSR ?? xóa c? l?i (1 chu k? clock)
task read_lsr;
begin
@(posedge clk_i);
lsr_rd_i = 1'b1;
@(posedge clk_i);
lsr_rd_i = 1'b0;
end
endtask


initial begin
reset_dut();
check_rx_status("TC_RST_01: Initial Reset", 8'h00, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0);

char_len_sel_i = 2'b11; // 8-bit
parity_en_i    = 1'b0;
send_uart_frame(8'hA5, 0, 0);
check_rx_status("TC_DAT_01: Rx 8-bit 0xA5", 8'hA5, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0);

read_rbr();
check_rx_status("TC_DAT_02: Read RBR Clear Rdy", 8'hA5, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0);

char_len_sel_i = 2'b00; // 5-bit
send_uart_frame(8'hFF, 0, 0);
check_rx_status("TC_DAT_01b: Rx 5-bit 0x1F", 8'h1F, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0);
read_rbr();

char_len_sel_i    = 2'b11;
parity_en_i       = 1'b1;
even_parity_sel_i = 1'b1; // Even
stick_parity_en_i = 1'b0;

send_uart_frame(8'h3C, 0, 0); // ?úng parity
check_rx_status("TC_PAR_01: Even Parity Valid", 8'h3C, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0);
read_rbr();

send_uart_frame(8'h3C, 1, 0); // Tiêm l?i parity
check_rx_status("TC_PAR_02: Parity Error Detect", 8'h3C, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0);
read_rbr();
read_lsr(); // Xóa c? l?i

stick_parity_en_i = 1'b1;
even_parity_sel_i = 1'b0; // Bit parity b?t bu?c ph?i là 1
send_uart_frame(8'h55, 0, 0);
check_rx_status("TC_PAR_03: Stick Parity Valid", 8'h55, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0);
read_rbr();
stick_parity_en_i = 1'b0;
parity_en_i       = 1'b0;

rxd_i = 1'b0;
repeat (4 * CLKS_PER_TICK) @(posedge clk_i); // Kéo xu?ng 0 ch? trong 4 ticks
rxd_i = 1'b1;
repeat (16 * CLKS_PER_TICK) @(posedge clk_i);
check_rx_status("TC_ERR_01: False Start Bit Ignored", 8'h55, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0);

send_uart_frame(8'h7E, 0, 1);
check_rx_status("TC_ERR_02: Framing Error Detect", 8'h7E, 1'b1, 1'b0, 1'b0, 1'b1, 1'b0);
read_rbr();
read_lsr();

send_uart_frame(8'h11, 0, 0); // Byte 1
send_uart_frame(8'h22, 0, 0); // Byte 2 -> B? tràn, gi? nguyên 0x11
check_rx_status("TC_ERR_03: Overrun Error Detect", 8'h11, 1'b1, 1'b1, 1'b0, 1'b0, 1'b0);
read_rbr();
read_lsr();


send_uart_frame(8'h00, 0, 1); // T?t c? bit = 0 k? c? Stop bit
check_rx_status("TC_ERR_05: Break Condition Detect", 8'h00, 1'b1, 1'b0, 1'b0, 1'b1, 1'b1);
read_rbr();
read_lsr();
check_rx_status("TC_ERR_06: Clear Errors via LSR", 8'h00, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0);


repeat (10) @(posedge clk_i);
$display("============================================");
$display("TEST: PASS = %0d | FAIL = %0d", pass_cnt, fail_cnt);
$display("============================================");
$finish;
end
endmodule