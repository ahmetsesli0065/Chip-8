// DÜZELTME: col_out seçildikten BİR scan_tick SONRA row_in okunuyor.
// Önceki versiyonda col_out ve row_in aynı cycle'da güncelleniyordu —
// fiziksel keypad propagation time'ı olmadığı için yanlış sütun okunuyordu.

module matrix_4x3_scanner (
    input  logic       clk,
    input  logic       rst_n,
    input  logic [3:0] row_in,     // GPIO'dan gelen satırlar (Active-Low)
    output logic [2:0] col_out,    // GPIO'ya giden sütunlar (Active-Low)
    output logic [11:0] keys_out   // Çözümlenmiş 12 tuş (1 = Basılı)
);

    // Saat bölücü — ~100 kHz tarama
    logic [8:0] scan_cnt;
    logic       scan_tick;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            scan_cnt  <= 0;
            scan_tick <= 0;
        end else begin
            if (scan_cnt == 9'd499) begin
                scan_cnt  <= 0;
                scan_tick <= 1'b1;
            end else begin
                scan_cnt  <= scan_cnt + 1'b1;
                scan_tick <= 1'b0;
            end
        end
    end

    // FSM — 4 state: her state'de sütun seç, BİR SONRAKI state'de oku
    // State 0: Sütun 0 seç
    // State 1: Sütun 0 oku, Sütun 1 seç
    // State 2: Sütun 1 oku, Sütun 2 seç
    // State 3: Sütun 2 oku, Sütun 0 seç (döngü)

    logic [1:0] state;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state    <= 2'd0;
            col_out  <= 3'b110; // Başlangıçta Sütun 0 seçili
            keys_out <= 12'b0;
        end else if (scan_tick) begin
            case (state)
                2'd0: begin
                    // Sütun 0 zaten seçili (bir önceki döngüde ayarlandı).
                    // row_in şimdi Sütun 0'a ait — oku.
                    keys_out[3:0] <= ~row_in; // Sütun 0: 1, 4, 7, *
                    col_out <= 3'b101;        // Sütun 1'i seç
                    state   <= 2'd1;
                end
                2'd1: begin
                    // Sütun 1 seçili, row_in Sütun 1'e ait.
                    keys_out[7:4] <= ~row_in; // Sütun 1: 2, 5, 8, 0
                    col_out <= 3'b011;        // Sütun 2'yi seç
                    state   <= 2'd2;
                end
                2'd2: begin
                    // Sütun 2 seçili, row_in Sütun 2'ye ait.
                    keys_out[11:8] <= ~row_in; // Sütun 2: 3, 6, 9, #
                    col_out <= 3'b110;         // Sütun 0'a dön
                    state   <= 2'd0;
                end
                default: begin
                    col_out <= 3'b110;
                    state   <= 2'd0;
                end
            endcase
        end
    end

endmodule