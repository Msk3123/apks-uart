`timescale 1ns / 1ps
// Дільник тактової частоти UART.
// Видає імпульс tick тривалістю один такт у OVERSAMPLE разів частіше, ніж ідуть біти:
// передавач відлічує за ним тривалість біта, приймач — знаходить середину біта.
// Це сигнал дозволу, а не новий такт: увесь проєкт працює від одного clk.
module baud_gen #(
    parameter CLK_HZ     = 50_000_000,   // частота clk, Гц
    parameter BAUD       = 115_200,      // швидкість лінії, біт/с
    parameter OVERSAMPLE = 16            // відліків на один біт
) (
    input  wire clk,                     // системний такт
    input  wire rst,                     // синхронне скидання, активна 1
    output reg  tick                     // імпульс дозволу, один такт
);
    // Коефіцієнт ділення з округленням до найближчого цілого: 50 МГц / (115200 * 16) = 27,13 -> 27
    localparam integer DIV = (CLK_HZ + BAUD * OVERSAMPLE / 2) / (BAUD * OVERSAMPLE);

    reg [15:0] cnt;                      // лічильник тактів 0 .. DIV-1

    always @(posedge clk) begin
        if (rst) begin
            cnt  <= 16'd0;
            tick <= 1'b0;
        end else if (cnt == DIV - 1) begin
            cnt  <= 16'd0;
            tick <= 1'b1;
        end else begin
            cnt  <= cnt + 16'd1;
            tick <= 1'b0;
        end
    end
endmodule
