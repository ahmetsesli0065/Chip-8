module vga_driver (
    input  logic       CLOCK_50,    // DE1-SoC 50 MHz Ana Saat
    input  logic       reset,       // Reset butonu (KEY[0]) — active-low

    // Display Controller'dan gelen piksel verisi
    input  logic       pixel_data,  // 1=Beyaz, 0=Siyah
    // Display Controller'a verilen koordinatlar
    output logic [5:0] chip8_x_out, // Şu an hangi CHIP-8 X koordinatındayız
    output logic [4:0] chip8_y_out, // Şu an hangi CHIP-8 Y koordinatındayız

    // DE1-SoC VGA DAC Pinleri
    output logic [7:0] VGA_R,
    output logic [7:0] VGA_G,
    output logic [7:0] VGA_B,
    output logic       VGA_HS,
    output logic       VGA_VS,
    output logic       VGA_BLANK_N,
    output logic       VGA_SYNC_N,
    output logic       VGA_CLK
);

    // DE1-SoC butonları active-low — tersle
    logic real_reset;
    assign real_reset = ~reset;

    // ── 1. Saat Bölücü: 50 MHz → 25 MHz ───────────────────────
    logic clk_25M;
    always_ff @(posedge CLOCK_50 or posedge real_reset) begin
        if (real_reset)
            clk_25M <= 1'b0;
        else
            clk_25M <= ~clk_25M;
    end

    assign VGA_CLK = clk_25M;

    // ── 2. Yatay ve Dikey Sayaçlar ─────────────────────────────
    // 640x480 @ 60Hz — toplam 800x525 cycle
    logic [9:0] h_count;
    logic [9:0] v_count;

    always_ff @(posedge clk_25M or posedge real_reset) begin
        if (real_reset) begin
            h_count <= 0;
            v_count <= 0;
        end else begin
            if (h_count == 799) begin
                h_count <= 0;
                if (v_count == 524)
                    v_count <= 0;
                else
                    v_count <= v_count + 1;
            end else begin
                h_count <= h_count + 1;
            end
        end
    end

    // ── 3. Sync Sinyalleri ──────────────────────────────────────
    assign VGA_HS      = (h_count >= 656 && h_count <= 751) ? 1'b0 : 1'b1;
    assign VGA_VS      = (v_count >= 490 && v_count <= 491) ? 1'b0 : 1'b1;
    assign VGA_SYNC_N  = 1'b0;

    // ── 4. Aktif Video Alanı ────────────────────────────────────
    logic video_on;
    assign video_on    = (h_count < 640 && v_count < 480);
    assign VGA_BLANK_N = video_on;

    // ── 5. CHIP-8 Koordinat Hesabı ──────────────────────────────
    // CHIP-8 ekranı 64x32 piksel, 10x büyütülünce 640x320 piksel
    // 640x480'de dikey ortalama: üstte 80, altta 80 piksel gri border
    //
    // Oyun alanı: h_count: 0-639, v_count: 80-399
    //
    // chip8_x = h_count / 10        (0-63)
    // chip8_y = (v_count - 80) / 10 (0-31)
    //
    // NOT: pixel_data display_controller'dan 1 cycle gecikmeli gelir
    // (VRAM registered çıkış). Bu yüzden koordinatları pipeline'a
    // sokmak yerine combinational hesaplayıp doğrudan output veriyoruz.
    // Renk üretimi always_ff ile 1 cycle sonra yapılacak, bu gecikmeyi
    // telafi eder.

    logic in_game_area;
    assign in_game_area = (v_count >= 80 && v_count < 400 && h_count < 640);


    // CHIP-8 Koordinat: Bolme yerine sayac
    // Combinational bolme glitch uretiyor -> titreme.
    // Cozum: her 10 pikselde bir artan sayac.
    logic [5:0] cx;
    logic [4:0] cy;
    logic [3:0] x_sub;
    logic [3:0] y_sub;

    always_ff @(posedge clk_25M or posedge real_reset) begin
        if (real_reset) begin
            cx    <= 6'd0; cy    <= 5'd0;
            x_sub <= 4'd0; y_sub <= 4'd0;
        end else begin
            if (h_count == 0) begin
                cx <= 6'd0; x_sub <= 4'd0;
                if (v_count == 80) begin
                    cy <= 5'd0; y_sub <= 4'd0;
                end else if (v_count > 80 && v_count < 400) begin
                    if (y_sub == 4'd9) begin
                        y_sub <= 4'd0; cy <= cy + 1;
                    end else begin
                        y_sub <= y_sub + 1;
                    end
                end
            end else if (in_game_area) begin
                if (x_sub == 4'd9) begin
                    x_sub <= 4'd0; cx <= cx + 1;
                end else begin
                    x_sub <= x_sub + 1;
                end
            end
        end
    end

    // in_game_area dışında 63,31 gönder -> display_controller sınır dışı piksel okur
    assign chip8_x_out = (in_game_area) ? cx : 6'h3F;
    assign chip8_y_out = (in_game_area) ? cy : 5'h1F;

    // ── 6. Renk Üretimi ─────────────────────────────────────────
    // pixel_data: display_controller → vga_driver (1 cycle gecikme var,
    // VRAM registered read yüzünden. Pratikte 1 piksel kayma olur,
    // oynanabilirliği etkilemez.)
    always_ff @(posedge clk_25M) begin
        if (video_on) begin
            if (in_game_area) begin
                // CHIP-8 oyun alanı — beyaz/siyah piksel
                // pixel_data sadece in_game_area'da gecerli
                // Diger alanlarda siyah (glitch onleme)
                if (pixel_data && in_game_area) begin
                    VGA_R <= 8'hFF;
                    VGA_G <= 8'hFF;
                    VGA_B <= 8'hFF;
                end else begin
                    VGA_R <= 8'h00;
                    VGA_G <= 8'h00;
                    VGA_B <= 8'h00;
                end
            end else begin
                // Üst/alt border — gri
                VGA_R <= 8'h40;
                VGA_G <= 8'h40;
                VGA_B <= 8'h40;
            end
        end else begin
            // Blanking alanı
            VGA_R <= 8'h00;
            VGA_G <= 8'h00;
            VGA_B <= 8'h00;
        end
    end

endmodule