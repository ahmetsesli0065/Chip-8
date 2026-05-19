module debouncer (
    input  logic clk,       // 50 MHz
    input  logic rst_n,     
    input  logic noisy_in,  
    output logic clean_out  
);

    // 20ms filtre süresi için sayaç sınırı:
    // 50,000,000 * 0.02 = 1,000,000 çevrim
    // 2^20 = 1,048,576 olduğundan 20-bit sayaç yeterlidir.
    localparam COUNT_MAX = 1_000_000;
    
    logic [19:0] count;
    logic sync_0, sync_1; // Metastabiliteyi önlemek için senkronizasyon katı
    logic state;          // Mevcut kararlı durum

    // --- 1: Senkronizasyon ---
    // Dış dünyadan gelen asenkron sinyali FPGA saatine hizalıyoruz.
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sync_0 <= 1'b1; // DE1-SoC KEY'leri boştayken '1' verir
            sync_1 <= 1'b1;
        end else begin
            sync_0 <= noisy_in;
            sync_1 <= sync_0;
        end
    end

    // --- 2: Filtreleme Mantığı ---
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            count <= 20'd0;
            state <= 1'b1;
        end else begin
            // Eğer gelen sinyal (sync_1) mevcut durumdan (state) farklıysa saymaya başla
            if (sync_1 != state) begin
                if (count >= COUNT_MAX) begin
                    count <= 20'd0;
                    state <= sync_1; // Yeterince bekledik, artık durumu güncelleyebiliriz
                end else begin
                    count <= count + 1'b1;
                end
            end else begin
                // Sinyal eski durumuna dönerse (gürültüyse) sayacı sıfırla
                count <= 20'd0;
            end
        end
    end

    assign clean_out = state;

endmodule