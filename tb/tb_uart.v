`timescale 1ns / 1ps
// Тестбенч UART. Сам перевіряє результати і рахує помилки.
// Інший пристрій імітують дві процедури з власним відліком часу, незалежним від дільника в проєкті:
// expect_byte читає лінію txd, send_byte подає байт на rxd.
module tb_uart;
    localparam real CLK_NS = 20.0;                 // 50 МГц
    localparam real BIT_NS = 1.0e9 / 115200.0;     // 8680,6 нс — біт іншого пристрою

    reg        clk = 1'b0;
    reg        rst = 1'b1;
    reg        tx_start = 1'b0;
    reg  [7:0] tx_data = 8'h00;
    reg        rxd = 1'b1;
    wire       tx_busy, tx_done, txd;
    wire [7:0] rx_data;
    wire       rx_valid, rx_frame_err;

    uart_top dut (
        .clk(clk), .rst(rst),
        .tx_start(tx_start), .tx_data(tx_data), .tx_busy(tx_busy), .tx_done(tx_done), .txd(txd),
        .rxd(rxd), .rx_data(rx_data), .rx_valid(rx_valid), .rx_frame_err(rx_frame_err));

    always #(CLK_NS / 2.0) clk = ~clk;

    integer errors = 0, checks = 0;
    integer n_valid = 0, n_ferr = 0;               // скільки разів спрацювали виходи приймача
    reg [7:0] last;                                // останній прийнятий байт
    integer test = 0;                              // номер перевірки — видно на осцилограмі

    always @(posedge clk) begin
        if (rx_valid) begin last <= rx_data; n_valid <= n_valid + 1; end
        if (rx_frame_err) n_ferr <= n_ferr + 1;
    end

    task check(input ok, input [8*48:1] name);
        begin
            checks = checks + 1;
            if (!ok) errors = errors + 1;
            $display("%10.2f us  %s  %0s", $realtime / 1000.0, ok ? "OK  " : "FAIL", name);
        end
    endtask

    // Запит передачі: start на один такт
    task request(input [7:0] b);
        begin
            @(negedge clk); tx_data = b; tx_start = 1'b1;
            @(negedge clk); tx_start = 1'b0; tx_data = 8'hxx;   // далі байт має бути вже у регістрі зсуву
        end
    endtask

    // Інший пристрій приймає: чекає спаду і читає середини бітів за своїм часом
    reg [7:0] got; reg got_start, got_stop;
    task expect_byte;
        integer i;
        begin
            @(negedge txd);
            #(BIT_NS / 2.0) got_start = txd;
            for (i = 0; i < 8; i = i + 1) #(BIT_NS) got[i] = txd;
            #(BIT_NS) got_stop = txd;
        end
    endtask

    // Інший пристрій передає: k — відхилення тривалості біта (1.02 — на 2 % повільніше), stop — стоповий біт
    task send_byte(input [7:0] b, input real k, input stop);
        integer i;
        begin
            rxd = 1'b0; #(BIT_NS * k);
            for (i = 0; i < 8; i = i + 1) begin rxd = b[i]; #(BIT_NS * k); end
            rxd = stop; #(BIT_NS * k);
            rxd = 1'b1;
        end
    endtask

    task tx_case(input [7:0] b);
        begin
            fork
                request(b);
                expect_byte;
            join
            check(got === b && got_start === 1'b0 && got_stop === 1'b1, "Tx: byte, start and stop bits correct");
            wait (!tx_busy);
        end
    endtask

    integer v0, f0, i;
    task rx_case(input [7:0] b, input real k);
        begin
            v0 = n_valid;
            send_byte(b, k, 1'b1);
            #(BIT_NS);
            check(n_valid == v0 + 1 && last === b, "Rx: exactly one correct byte");
        end
    endtask

    real t0, t1;
    initial begin
        $dumpfile("uart.vcd");
        $dumpvars(0, tb_uart);

        // 1. Скидання
        test = 1;
        repeat (5) @(negedge clk);
        check(txd === 1'b1 && tx_busy === 1'b0 && rx_valid === 1'b0, "Reset: line idle high, outputs inactive");
        rst = 1'b0;
        #(BIT_NS);

        // 2. Передавач: різні байти
        test = 2;
        tx_case(8'h55);
        tx_case(8'hA3);
        tx_case(8'h00);
        tx_case(8'hFF);

        // 3. Тривалість кадру: від стартового спаду до tx_done — 10 бітів
        test = 3;
        fork
            request(8'h4D);
            begin @(negedge txd); t0 = $realtime; @(posedge tx_done); t1 = $realtime; end
        join
        $display("            frame %0.2f us, bit %0.1f ns, nominal %0.1f ns", (t1 - t0) / 1000.0, (t1 - t0) / 10.0, BIT_NS);
        check((t1 - t0) / 10.0 > BIT_NS * 0.98 && (t1 - t0) / 10.0 < BIT_NS * 1.02, "Tx: bit time within 2 % of nominal");

        // 4. Start під час передачі не псує поточний байт
        test = 4;
        fork
            begin request(8'h3C); #(BIT_NS * 4.0); request(8'hFF); end
            expect_byte;
        join
        check(got === 8'h3C, "Tx: start while busy is ignored");
        wait (!tx_busy);

        // 5. Приймач: байти від іншого пристрою
        test = 5;
        rx_case(8'h55, 1.00);
        rx_case(8'hA3, 1.00);
        rx_case(8'h00, 1.00);
        rx_case(8'hFF, 1.00);

        // 6. Інший пристрій швидший і повільніший на 3 %
        test = 6;
        rx_case(8'h96, 0.97);
        rx_case(8'h69, 1.03);

        // 7. Байти впритул, без паузи після стопового біта
        test = 7;
        v0 = n_valid;
        send_byte(8'h4D, 1.00, 1'b1);
        send_byte(8'h50, 1.00, 1'b1);
        #(BIT_NS);
        check(n_valid == v0 + 2 && last === 8'h50, "Rx: two back-to-back bytes");

        // 8. Завада, коротша за половину біта
        test = 8;
        v0 = n_valid; f0 = n_ferr;
        rxd = 1'b0; #(BIT_NS * 0.3) rxd = 1'b1; #(BIT_NS * 12.0);
        check(n_valid == v0 && n_ferr == f0, "Rx: short glitch rejected");

        // 9. Помилка кадру: стоповий біт 0. Після неї приймач працює далі
        test = 9;
        v0 = n_valid; f0 = n_ferr;
        send_byte(8'h77, 1.00, 1'b0);
        #(BIT_NS * 2.0);
        check(n_valid == v0 && n_ferr == f0 + 1, "Rx: framing error flagged, no byte");
        rx_case(8'h31, 1.00);

        // 10. Повний дуплекс: Tx і Rx одночасно
        test = 10;
        v0 = n_valid;
        fork
            request(8'hC5);
            expect_byte;
            begin #(BIT_NS * 0.37) send_byte(8'h2E, 1.00, 1'b1); end
        join
        #(BIT_NS);
        check(got === 8'hC5 && n_valid == v0 + 1 && last === 8'h2E, "Full duplex: Tx and Rx at once");

        // 11. Усі 256 значень у приймач
        test = 11;
        $dumpoff;                                  // далі 23 мс однакових кадрів — у файл осцилограм не пишемо
        v0 = errors;
        for (i = 0; i < 256; i = i + 1) begin
            send_byte(i[7:0], 1.00, 1'b1);
            #(BIT_NS * 0.2);
            if (last !== i[7:0]) errors = errors + 1;
        end
        check(errors == v0, "Rx: all 256 values");

        $display("");
        $display("Checks: %0d, errors: %0d", checks, errors);
        if (errors == 0) $display("TEST PASSED"); else $display("TEST FAILED");
        $finish;
    end
endmodule
