`timescale 1ns / 1ps
// Передавач UART, формат 8N1: стартовий біт 0, вісім бітів даних молодшим уперед, стоповий біт 1.
//
//   IDLE --start--> START --16 tick--> DATA --8 бітів--> STOP --16 tick--> IDLE
//
module uart_tx (
    input  wire       clk,               // системний такт
    input  wire       rst,               // синхронне скидання, активна 1
    input  wire       tick,              // 16 імпульсів на біт від baud_gen
    input  wire       start,             // запит передачі; приймається лише в стані IDLE
    input  wire [7:0] data,              // байт, фіксується разом зі start
    output reg        txd,               // лінія; у спокої 1
    output wire       busy,              // 1 — триває передача, start ігнорується
    output reg        done               // імпульс один такт: стоповий біт завершено
);
    localparam [1:0] IDLE  = 2'd0,
                     START = 2'd1,
                     DATA  = 2'd2,
                     STOP  = 2'd3;

    reg [1:0] state;                     // стан автомата
    reg [3:0] tcnt;                      // номер відліку в межах біта, 0..15
    reg [2:0] bitn;                      // номер біта даних, 0..7
    reg [7:0] shift;                     // регістр зсуву: на виході завжди молодший біт

    assign busy = (state != IDLE);

    wire bit_end = tick && (tcnt == 4'd15);   // кінець поточного біта

    always @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
            tcnt  <= 4'd0;
            bitn  <= 3'd0;
            shift <= 8'd0;
            txd   <= 1'b1;
            done  <= 1'b0;
        end else begin
            done <= 1'b0;
            if (state != IDLE && tick) tcnt <= tcnt + 4'd1;   // після 15 сам повертається в 0

            case (state)
                IDLE: begin
                    txd  <= 1'b1;
                    tcnt <= 4'd0;
                    if (start) begin
                        shift <= data;
                        bitn  <= 3'd0;
                        txd   <= 1'b0;   // стартовий біт
                        state <= START;
                    end
                end
                START: if (bit_end) begin
                    txd   <= shift[0];
                    state <= DATA;
                end
                DATA: if (bit_end) begin
                    shift <= {1'b0, shift[7:1]};
                    bitn  <= bitn + 3'd1;
                    if (bitn == 3'd7) begin
                        txd   <= 1'b1;   // стоповий біт
                        state <= STOP;
                    end else
                        txd <= shift[1]; // наступний біт
                end
                STOP: if (bit_end) begin
                    done  <= 1'b1;
                    state <= IDLE;
                end
            endcase
        end
    end
endmodule
