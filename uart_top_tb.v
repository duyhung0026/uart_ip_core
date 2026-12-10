`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:
// Design Name: 
// Module Name: uart_top_tb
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


module uart_top_tb;
reg        clk_i;
reg        rst_n_i;
reg  [7:0] dlr_lsb_i;
reg  [7:0] dlr_msb_i;

reg  [1:0] char_len_sel_i;
reg        stop_bit_ctrl_i;
reg        parity_en_i;
reg        even_parity_sel_i;
reg        stick_parity_en_i;
reg        break_ctrl_en_i;

reg        thr_wr_i;
reg  [7:0] thr_data_i;
wire       thr_empty_o;
wire       xmitr_empty_o;
wire       tx_ready_n_o;

reg        rbr_rd_i;
reg        lsr_rd_i;
wire [7:0] rbr_data_o;
wire       data_rdy_o;
wire       overrun_err_o;
wire       parity_err_o;
wire       framing_err_o;
wire       break_cond_o;
wire       rx_ready_n_o;

wire       txd_o;
wire       rxd_i;

assign rxd_i = txd_o;

uart_top dut (
.clk_i             (clk_i),
.rst_n_i           (rst_n_i),
.dlr_lsb_i         (dlr_lsb_i),
.dlr_msb_i         (dlr_msb_i),
.char_len_sel_i    (char_len_sel_i),
.stop_bit_ctrl_i   (stop_bit_ctrl_i),
.parity_en_i       (parity_en_i),
.even_parity_sel_i (even_parity_sel_i),
.stick_parity_en_i (stick_parity_en_i),
.break_ctrl_en_i   (break_ctrl_en_i),
.thr_wr_i          (thr_wr_i),
.thr_data_i        (thr_data_i),
.thr_empty_o       (thr_empty_o),
.xmitr_empty_o     (xmitr_empty_o),
.tx_ready_n_o      (tx_ready_n_o),
.rbr_rd_i          (rbr_rd_i),
.lsr_rd_i          (lsr_rd_i),
.rbr_data_o        (rbr_data_o),
.data_rdy_o        (data_rdy_o),
.overrun_err_o     (overrun_err_o),
.parity_err_o      (parity_err_o),
.framing_err_o     (framing_err_o),
.break_cond_o      (break_cond_o),
.rx_ready_n_o      (rx_ready_n_o),
.rxd_i             (rxd_i),
.txd_o             (txd_o)
);

initial begin
    clk_i = 0;
    forever #10 clk_i = ~clk_i;
end

task write_tx;
input [7:0] data;
begin
wait (thr_empty_o == 1'b1);
@(posedge clk_i);
thr_data_i = data;
thr_wr_i   = 1'b1;
@(posedge clk_i);
thr_wr_i   = 1'b0;
end
endtask

task read_and_check_rx;
input [7:0] expected_data;
begin
wait (data_rdy_o == 1'b1); 
@(posedge clk_i);
if (rbr_data_o === expected_data && !parity_err_o && !framing_err_o)
    $display("[PASS] Transmit = 0x%h Receive = 0x%h", expected_data, rbr_data_o);
else
    $display("[FAIL] Transmit = 0x%h Receive = 0x%h (Err P/F=%b%b)",
             expected_data, rbr_data_o, parity_err_o, framing_err_o);

rbr_rd_i = 1'b1;
@(posedge clk_i);
rbr_rd_i = 1'b0;
end
endtask

initial begin
rst_n_i                = 0;
{dlr_msb_i, dlr_lsb_i} = 16'd32; // Baud divisor = 32
char_len_sel_i         = 2'b11;  // 8-bit
stop_bit_ctrl_i        = 1'b0;   // 1 stop bit
parity_en_i            = 1'b1;   // B?t parity
even_parity_sel_i      = 1'b1;   // Even parity
stick_parity_en_i      = 1'b0;
break_ctrl_en_i        = 1'b0;
thr_wr_i               = 1'b0;
thr_data_i             = 8'h00;
rbr_rd_i               = 1'b0;
lsr_rd_i               = 1'b0;

repeat (5) @(posedge clk_i);
rst_n_i = 1;
repeat (5) @(posedge clk_i);

// Test 1: 0xA5 (8-bit, Even Parity)
write_tx(8'hA5);
read_and_check_rx(8'hA5);

// Test 2:  Back-to-back
write_tx(8'h3C);
write_tx(8'h96); // write THR while byte 0x3C shifting out txd_o
read_and_check_rx(8'h3C);
read_and_check_rx(8'h96);

// Test 3: 7-bit, Odd Parity, 2 Stop bits
wait (xmitr_empty_o == 1'b1);
char_len_sel_i    = 2'b10; // 7-bit
stop_bit_ctrl_i   = 1'b1;  // 2 stop bits
even_parity_sel_i = 1'b0;  // Odd parity
write_tx(8'h5A);
read_and_check_rx(8'h5A);

// Test 4: Break Control  TX RX
break_ctrl_en_i = 1'b1; // TX pulls txd_o down 0
wait (break_cond_o == 1'b1);
$display("[PASS] RX Break Condition from TX!");
break_ctrl_en_i = 1'b0; //  release Break to 1
repeat (20) @(posedge clk_i);
rbr_rd_i = 1'b1; lsr_rd_i = 1'b1;
@(posedge clk_i);
rbr_rd_i = 1'b0; lsr_rd_i = 1'b0;

repeat (20) @(posedge clk_i);
$display("=== FINISH TEST LOOPBACK ===");
$finish;
end
endmodule
