`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/13/2026 08:41:42 PM
// Design Name: 
// Module Name: rx_top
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

module rx_top(
input wire clk_i, 
input wire rst_n_i,
input wire [7:0] dlr_lsb_i,
input wire [7:0] dlr_msb_i,
input wire rxd_i,
input wire [1:0] char_len_sel_i, 
input wire parity_en_i,
input wire even_parity_sel_i, 
input wire stick_parity_en_i,
input wire rbr_rd_i, 
input wire lsr_rd_i,
output wire [7:0] rbr_data_o,
output wire data_rdy_o, 
output wire overrun_err_o,
output wire parity_err_o, 
output wire framing_err_o,
output wire break_cond_o,
output wire rx_ready_n_o
);
wire rx_valid; 
wire [7:0] rx_data; 
wire rx_parity_err; 
wire rx_framing_err; 
wire rx_break;
wire baud_tick;

baud_gen u_baud_gen (
.clk_i       (clk_i),
.rst_n_i     (rst_n_i),
.dlr_lsb_i   (dlr_lsb_i),
.dlr_msb_i   (dlr_msb_i),
.baud_tick_o (baud_tick)
);

uart_rx u_uart_rx (.clk_i(clk_i),.rst_n_i(rst_n_i),.baud_tick_i(baud_tick),.rxd_i(rxd_i),
.char_len_sel_i(char_len_sel_i),.parity_en_i(parity_en_i),.even_parity_sel_i(even_parity_sel_i),
.stick_parity_en_i(stick_parity_en_i),.rx_valid_o(rx_valid),.rx_data_o(rx_data),
.rx_parity_err_o(rx_parity_err),.rx_framing_err_o(rx_framing_err),.rx_break_o(rx_break));

rx_buf u_rx_buf (.clk_i(clk_i),.rst_n_i(rst_n_i),.rx_valid_i(rx_valid),.rx_data_i(rx_data),
.rx_parity_err_i(rx_parity_err),.rx_framing_err_i(rx_framing_err),.rx_break_i(rx_break),.rbr_rd_i(rbr_rd_i),.lsr_rd_i(lsr_rd_i),
.rbr_data_o(rbr_data_o),.data_rdy_o(data_rdy_o),.overrun_err_o(overrun_err_o),
.parity_err_o(parity_err_o),.framing_err_o(framing_err_o),.break_cond_o(break_cond_o),.rx_ready_n_o(rx_ready_n_o));
endmodule
