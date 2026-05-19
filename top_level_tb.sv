`timescale 1ns / 1ps // Zaman ölçeği: 1 nanosaniye adım, 1 pikosaniye hassasiyet

module top_level_tb();

    // ── 1. Sanal Sinyaller (Kablolar) ──────────────────────────
    logic CLOCK_50;
    logic [3:0] KEY;
    logic [3:0] KEYPAD_ROW;
    
    logic [7:0] VGA_R, VGA_G, VGA_B;
    logic VGA_HS, VGA_VS, VGA_BLANK_N, VGA_SYNC_N, VGA_CLK;
    logic [6:0] HEX0, HEX1, HEX2, HEX3;
    logic [2:0] KEYPAD_COL;
    logic BUZZER;

    // ── 2. Anakartı Test Masasına Alma (Instantiation) ─────────
    top_level uut (
        .CLOCK_50(CLOCK_50),
        .KEY(KEY),
        .VGA_R(VGA_R), .VGA_G(VGA_G), .VGA_B(VGA_B),
        .VGA_HS(VGA_HS), .VGA_VS(VGA_VS),
        .VGA_BLANK_N(VGA_BLANK_N), .VGA_SYNC_N(VGA_SYNC_N), .VGA_CLK(VGA_CLK),
        .HEX0(HEX0), .HEX1(HEX1), .HEX2(HEX2), .HEX3(HEX3),
        .KEYPAD_ROW(KEYPAD_ROW),
        .KEYPAD_COL(KEYPAD_COL),
        .BUZZER(BUZZER)
    );

    // ── 3. Sanal Saat (50 MHz) Üreteci ─────────────────────────
    // 50 MHz = 20 ns periyot (10 ns Yüksek, 10 ns Düşük)
    initial begin
        CLOCK_50 = 0;
        forever #10 CLOCK_50 = ~CLOCK_50; 
    end

    // ── 4. Test Senaryosu (Zaman Çizelgesi) ────────────────────
    initial begin
        // A. Başlangıç Durumu (Tuşlar serbest)
        KEY = 4'b1111;         // DE1-SoC butonları Active-Low çalışır
        KEYPAD_ROW = 4'b1111;  // Matrix keypad satırları Active-Low çalışır

        // B. Sisteme Güç Verme ve Reset (KEY[0])
        $display("SIMULASYON: Sistem Enerjilendi, Reset Atiliyor...");
        #100;         // 100 nanosaniye bekle
        KEY[0] = 0;   // Reset butonuna bas (0 gönder)
        #100;         // 100 nanosaniye basılı tut
        KEY[0] = 1;   // Butondan parmağını çek
        $display("SIMULASYON: Reset Bitti, CPU Uyanıyor!");

        // C. Serbest Çalışma Süresi
        // CPU'nun oyunu okumaya başlaması ve VGA'nın tarama yapması için zaman ver.
        // 200 mikrosaniye (200,000 ns) bir donanım testi için fazlasıyla yeterlidir.
        #200000; 

        // D. Simülasyonu Durdur
        $display("SIMULASYON: Test Tamamlandi.");
        $stop;
    end

endmodule