module vram_unit (
    input  logic        clk,
    
    // PORT A: İşlemci için YAZMA portu (Şu an boş bırakacağız)
    input  logic [10:0] write_address, // 0'dan 2047'ye kadar (64x32 piksel)
    input  logic        write_data,    // 1 bit: 1 = Beyaz, 0 = Siyah
    input  logic        write_en,      // Sadece Draw komutu geldiğinde 1 olur
    
    // PORT B: Senin VGA sürücün için OKUMA portu
    input  logic [10:0] read_address,  // Senin hesapladığın VRAM adresi
    output logic        read_data      // Okuduğun pikselin değeri (1 veya 0)
);

    // 64x32 boyutunda (2048 bit) piksel hafızası
    logic memory [0:2047];

    // Port A: CPU sadece yazma yapar
    always_ff @(posedge clk) begin
        if (write_en)
            memory[write_address] <= write_data;
    end

    // Port B: VGA sürekli okuma yapar
    always_ff @(posedge clk) begin
        read_data <= memory[read_address];
    end

endmodule