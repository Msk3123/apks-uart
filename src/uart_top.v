`timescale 1ns / 1ps
// UART 8N1: спільний дільник частоти, передавач і приймач. Tx і Rx незалежні (повний дуплекс).
module uart_top #(
    parameter CLK_HZ = 50_000_000,       // частота clk, Гц
    parameter BAUD   = 115_200           // швидкість лінії, біт/с
) (
    input  wire       clk,               // системний такт
    input  wire       rst,               // синхронне скидання, активна 1
    // передавання
    input  wire       tx_start,          // передати tx_data
    input  wire [7:0] tx_data,
    output wire       tx_busy,
    output wire       tx_done,
    output wire       txd,               // вихідна лінія
    // приймання
    input  wire       rxd,               // вхідна лінія
    output wire [7:0] rx_data,
    output wire       rx_valid,
    output wire       rx_frame_err
);
    wire tick;                           // 16 імпульсів на біт

    baud_gen #(.CLK_HZ(CLK_HZ), .BAUD(BAUD), .OVERSAMPLE(16)) u_baud (
        .clk(clk), .rst(rst), .tick(tick));

    uart_tx u_tx (
        .clk(clk), .rst(rst), .tick(tick), .start(tx_start), .data(tx_data),
        .txd(txd), .busy(tx_busy), .done(tx_done));

    uart_rx u_rx (
        .clk(clk), .rst(rst), .tick(tick), .rxd(rxd),
        .data(rx_data), .valid(rx_valid), .frame_err(rx_frame_err));
endmodule
