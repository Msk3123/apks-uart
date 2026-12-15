`timescale 1ns / 1ps
// Приймач UART, формат 8N1, 16 відліків на біт.
// Спад лінії — можливий стартовий біт. Через 8 відліків, у його середині, перевіряємо, чи лінія ще 0:
// якщо вже 1, це була завада. Далі кожні 16 відліків читаємо біт посередині.
//
//   IDLE --спад--> START --8 tick, 0--> DATA --8 бітів--> STOP --середина--> IDLE
//                    \--8 tick, 1--> IDLE (завада)
//
module uart_rx (
    input  wire       clk,               // системний такт
    input  wire       rst,               // синхронне скидання, активна 1
    input  wire       tick,              // 16 імпульсів на біт від baud_gen
    input  wire       rxd,               // лінія від іншого пристрою, асинхронна до clk
    output reg  [7:0] data,              // прийнятий байт; чинний від valid до наступного valid
    output reg        valid,             // імпульс один такт: байт прийнято правильно
    output reg        frame_err          // імпульс один такт: стоповий біт не 1
);
    localparam [1:0] IDLE  = 2'd0,
                     START = 2'd1,
                     DATA  = 2'd2,
                     STOP  = 2'd3;

    reg [1:0] sync;                      // синхронізатор: два тригери проти метастабільності
    reg       prev;                      // попереднє значення лінії — щоб побачити спад
    reg [1:0] state;                     // стан автомата
    reg [3:0] tcnt;                      // лічильник відліків
    reg [2:0] bitn;                      // номер біта даних, 0..7
    reg [7:0] shift;                     // регістр зсуву: нові біти заходять старшими

    wire rx = sync[1];                   // лінія в домені clk

    always @(posedge clk) begin
        if (rst) begin
            sync      <= 2'b11;
            prev      <= 1'b1;
            state     <= IDLE;
            tcnt      <= 4'd0;
            bitn      <= 3'd0;
            shift     <= 8'd0;
            data      <= 8'd0;
            valid     <= 1'b0;
            frame_err <= 1'b0;
        end else begin
            sync      <= {sync[0], rxd};
            prev      <= rx;
            valid     <= 1'b0;
            frame_err <= 1'b0;

            case (state)
                IDLE: if (prev && !rx) begin         // саме спад, а не рівень 0: обрив лінії не дає байтів
                    tcnt  <= 4'd0;
                    state <= START;
                end
                START: if (tick) begin
                    tcnt <= tcnt + 4'd1;
                    if (tcnt == 4'd7) begin          // середина стартового біта
                        tcnt  <= 4'd0;
                        bitn  <= 3'd0;
                        state <= rx ? IDLE : DATA;
                    end
                end
                DATA: if (tick) begin
                    tcnt <= tcnt + 4'd1;
                    if (tcnt == 4'd15) begin         // середина біта даних
                        shift <= {rx, shift[7:1]};
                        bitn  <= bitn + 3'd1;
                        if (bitn == 3'd7) state <= STOP;
                    end
                end
                STOP: if (tick) begin
                    tcnt <= tcnt + 4'd1;
                    if (tcnt == 4'd15) begin         // середина стопового біта
                        if (rx) begin
                            data  <= shift;
                            valid <= 1'b1;
                        end else
                            frame_err <= 1'b1;
                        state <= IDLE;               // півбіта запасу до наступного стартового
                    end
                end
            endcase
        end
    end
endmodule
