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

localparam integer CLKS_PER_TICK = 2; // divisor = 32 -> 2 clk cycles per tick
localparam integer CLKS_PER_BIT = CLKS_PER_TICK * 16; // 16x oversampling = 32 clk cycles/bit

baud_gen u_baud_gen (
.clk_i (clk_i),
.rst_n_i (rst_n_i),
.dlr_lsb_i (dlr_lsb),
.dlr_msb_i (dlr_msb),
.baud_tick_o (baud_tick)
);

rx_top u_dut (
.clk_i (clk_i),
.rst_n_i (rst_n_i),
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

// =========================================================================
// Reset, Scoreboard, UART Frame Driver, Register Access
task reset_dut;
begin
rst_n_i = 1'b0;
rxd_i = 1'b1; // Idle state is logic HIGH
char_len_sel_i = 2'b11; // Default 8-bit character length
parity_en_i = 1'b0;
even_parity_sel_i = 1'b0;
stick_parity_en_i = 1'b0;
rbr_rd_i = 1'b0;
lsr_rd_i = 1'b0;
{dlr_msb, dlr_lsb} = 16'd32; // divisor = 32 -> 1 baud_tick = 2 clk_i cycles
repeat (10) @(posedge clk_i);
rst_n_i = 1'b1;
repeat (5) @(posedge clk_i);
end
endtask

// Scoreboard Assertion Task
task check_rx_status;
input [319:0] tc_name;
input [7:0] exp_data;
input exp_rdy;
input exp_ov;
input exp_pe;
input exp_fe;
input exp_brk;
begin
#1; // Wait for signals to settle after clock edge
if ((rbr_data_o === exp_data) &&
(data_rdy_o === exp_rdy) &&
(rx_ready_n_o === ~exp_rdy) &&
(overrun_err_o === exp_ov) &&
(parity_err_o === exp_pe) &&
(framing_err_o === exp_fe) &&
(break_cond_o === exp_brk)) begin
$display("[PASS] %0s | Data=0x%h, Rdy=%b, Err(O/P/F/B)=%b%b%b%b",
tc_name, rbr_data_o, data_rdy_o, overrun_err_o, parity_err_o, framing_err_o, break_cond_o);
pass_cnt = pass_cnt + 1;
end else begin
$display("[FAIL] %0s", tc_name);
$display("EXP: Data=0x%h, Rdy=%b, Err(O/P/F/B)=%b%b%b%b",
exp_data, exp_rdy, exp_ov, exp_pe, exp_fe, exp_brk);
$display("GOT: Data=0x%h, Rdy=%b, Err(O/P/F/B)=%b%b%b%b",
rbr_data_o, data_rdy_o, overrun_err_o, parity_err_o, framing_err_o, break_cond_o);
fail_cnt = fail_cnt + 1;
end
end
endtask

// Task to send a single UART frame with optional error injection
task send_uart_frame;
input [7:0] data;
input inject_pe; // 1: Invert calculated parity bit to inject Parity Error
input inject_fe; // 1: Drive Stop bit = 0 to inject Framing Error
integer i, num_bits;
reg p_bit;
reg [7:0] masked_data;
begin
num_bits = char_len_sel_i + 5;
masked_data = 8'h00;

// 1. Start bit (logic 0)
rxd_i = 1'b0;
repeat (CLKS_PER_BIT) @(posedge clk_i);

// 2. Data bits (LSB first)
for (i = 0; i < num_bits; i = i + 1) begin
rxd_i = data[i];
masked_data[i] = data[i];
repeat (CLKS_PER_BIT) @(posedge clk_i);
end

// 3. Parity bit (if enabled)
if (parity_en_i) begin
if (stick_parity_en_i)
p_bit = ~even_parity_sel_i;
else
p_bit = even_parity_sel_i ? (^masked_data) : (~^masked_data);

rxd_i = inject_pe ? ~p_bit : p_bit;
repeat (CLKS_PER_BIT) @(posedge clk_i);
end

// 4. Stop bit (logic 1 normally, logic 0 if Framing Error injected)
rxd_i = inject_fe ? 1'b0 : 1'b1;
repeat (CLKS_PER_BIT) @(posedge clk_i);

// Return line to Idle state (logic 1)
rxd_i = 1'b1;
repeat (4) @(posedge clk_i);
end
endtask

// Generate 1-cycle RBR read strobe
task read_rbr;
begin
@(posedge clk_i);
rbr_rd_i = 1'b1;
@(posedge clk_i);
rbr_rd_i = 1'b0;
end
endtask

// Generate 1-cycle LSR read strobe to clear latched error flags
task read_lsr;
begin
@(posedge clk_i);
lsr_rd_i = 1'b1;
@(posedge clk_i);
lsr_rd_i = 1'b0;
end
endtask

// =========================================================================
// Main Test Sequence
initial begin
// ---------------------------------------------------------------------
// 1. Basic Reset & Data Reception Tests
reset_dut();
check_rx_status("TC_RST_01: Initial Reset", 8'h00, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0);

char_len_sel_i = 2'b11; // 8-bit
parity_en_i = 1'b0;
send_uart_frame(8'hA5, 0, 0);
check_rx_status("TC_DAT_01: Rx 8-bit 0xA5", 8'hA5, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0);

read_rbr();
check_rx_status("TC_DAT_02: Read RBR Clear Rdy", 8'hA5, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0);

char_len_sel_i = 2'b00; // 5-bit
send_uart_frame(8'hFF, 0, 0);
check_rx_status("TC_DAT_01b: Rx 5-bit 0x1F", 8'h1F, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0);
read_rbr();

// ---------------------------------------------------------------------
// 2. Parity Functional & Error Tests
char_len_sel_i = 2'b11;
parity_en_i = 1'b1;
even_parity_sel_i = 1'b1; // Even Parity
stick_parity_en_i = 1'b0;

send_uart_frame(8'h3C, 0, 0); // Valid Even Parity
check_rx_status("TC_PAR_01: Even Parity Valid", 8'h3C, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0);
read_rbr();

send_uart_frame(8'h3C, 1, 0); // Inject Even Parity Error
check_rx_status("TC_PAR_02: Even Parity Error", 8'h3C, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0);
read_rbr();
read_lsr(); // Clear error flags

// Odd Parity Error Test
even_parity_sel_i = 1'b0; // Odd Parity
send_uart_frame(8'hA5, 1, 0); // Inject Odd Parity Error
check_rx_status("TC_PAR_03: Odd Parity Error", 8'hA5, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0);
read_rbr();
read_lsr();

// Stick Parity Valid & Error Test (Mark Parity = 1 when even_parity_sel_i = 0)
stick_parity_en_i = 1'b1;
even_parity_sel_i = 1'b0; // Expected parity bit = 1
send_uart_frame(8'h55, 0, 0);
check_rx_status("TC_PAR_04: Stick Parity Valid", 8'h55, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0);
read_rbr();

send_uart_frame(8'h55, 1, 0); // Send 0 instead of 1 -> Stick Parity Error
check_rx_status("TC_PAR_05: Stick Parity Error", 8'h55, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0);
read_rbr();
read_lsr();

stick_parity_en_i = 1'b0;
parity_en_i = 1'b0;

// ---------------------------------------------------------------------
// 3. Comprehensive Error Injection & Corner Cases

// TC_ERR_01: False Start Bit Glitch (< 8 baud ticks)
rxd_i = 1'b0;
repeat (4 * CLKS_PER_TICK) @(posedge clk_i); // Hold LOW for only 4 ticks
rxd_i = 1'b1;
repeat (16 * CLKS_PER_TICK) @(posedge clk_i);
check_rx_status("TC_ERR_01: False Start Glitch", 8'h55, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0);

// TC_ERR_02: Framing Error (Stop bit = 0)
send_uart_frame(8'h7E, 0, 1);
check_rx_status("TC_ERR_02: Framing Error", 8'h7E, 1'b1, 1'b0, 1'b0, 1'b1, 1'b0);
read_rbr();
read_lsr();

// TC_ERR_03: Simultaneous Parity Error + Framing Error in single frame
parity_en_i = 1'b1;
even_parity_sel_i = 1'b1;
send_uart_frame(8'h99, 1, 1); // Both Parity and Stop bits corrupted
check_rx_status("TC_ERR_03: Parity + Framing Err", 8'h99, 1'b1, 1'b0, 1'b1, 1'b1, 1'b0);
read_rbr();
read_lsr();
parity_en_i = 1'b0;

// TC_ERR_04: Overrun Error (2nd byte arrives while RBR is full)
send_uart_frame(8'h11, 0, 0); // Byte 1 stored in RBR
send_uart_frame(8'h22, 0, 0); // Byte 2 dropped, RBR retains 0x11
check_rx_status("TC_ERR_04: Overrun Error", 8'h11, 1'b1, 1'b1, 1'b0, 1'b0, 1'b0);
read_rbr();
read_lsr();

// TC_ERR_05: Overrun Error must NOT overwrite error flags of buffered Byte 1
send_uart_frame(8'h33, 0, 1); // Byte 1 with Framing Error
repeat (CLKS_PER_BIT) @(posedge clk_i); // Allow RX synchronizer to return to Idle (HIGH) after FE
send_uart_frame(8'h44, 0, 0); // Byte 2 valid -> triggers Overrun, keeps Byte 1 (0x33) and FE=1
check_rx_status("TC_ERR_05: Overrun Preserves FE", 8'h33, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0);
read_rbr();
read_lsr();

// TC_ERR_06: Break Condition (All bits = 0 including Stop bit)
send_uart_frame(8'h00, 0, 1);
check_rx_status("TC_ERR_06: Break Condition", 8'h00, 1'b1, 1'b0, 1'b0, 1'b1, 1'b1);
read_rbr();
read_lsr();
check_rx_status("TC_ERR_07: Clear Errors via LSR", 8'h00, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0);

// TC_ERR_08: Simultaneous RBR Read & New Byte Arrival (No Overrun Corner Case)
send_uart_frame(8'hAA, 0, 0); // Byte 1 ready in RBR
fork
send_uart_frame(8'hBB, 0, 0);
begin
@(posedge u_dut.rx_valid); // Wait until exact cycle Byte 2 is valid
rbr_rd_i = 1'b1;
@(posedge clk_i);
rbr_rd_i = 1'b0;
end
join
check_rx_status("TC_ERR_08: Simult Rd/Wr No OV", 8'hBB, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0);
read_rbr();

// TC_ERR_09: Asynchronous Reset Mid-Frame Recovery
rxd_i = 1'b0; // Start bit
repeat (3 * CLKS_PER_BIT) @(posedge clk_i); // Abort mid-frame
reset_dut();
check_rx_status("TC_ERR_09: Mid-Frame Reset", 8'h00, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0);
send_uart_frame(8'h5A, 0, 0); // Verify normal operation after mid-frame reset
check_rx_status("TC_ERR_10: Recover After Reset", 8'h5A, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0);
read_rbr();


repeat (10) @(posedge clk_i);
$display("============================================");
$display("TEST SUMMARY: PASS = %0d | FAIL = %0d", pass_cnt, fail_cnt);
$finish;
end
endmodule
