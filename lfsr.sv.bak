// ============================================================
// LFSR (Linear Feedback Shift Register) — 8-bit Galois tipi
// CHIP-8'in CXNN (RND) komutu için rastgele sayı üreteci
//
// Galois LFSR polinom: x^8 + x^6 + x^5 + x^4 + 1
// Tap pozisyonları: bit 8, 6, 5, 4 → maximal-length sequence
// (255 farklı değer üretir, 0x00 hariç)
// ============================================================
module lfsr_rng (
    input  logic       clk,
    input  logic       rst_n,
    output logic [7:0] lfsr_data   // CPU'nun CXNN opcode'una gider
);
 
    // Her clock'ta bir adım ilerler
    // Seed sıfır olamaz — reset'te 0 değil 1 ile başla
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            lfsr_data <= 8'hAC; // Keyfi seed, 0 olmamalı
        end else begin
            // Galois LFSR: LSB 1 ise polinom XOR'lanır
            lfsr_data <= {1'b0, lfsr_data[7:1]}
                         ^ (lfsr_data[0] ? 8'hB8 : 8'h00);
            // 0xB8 = 1011_1000 → tap'lar: bit7, bit5, bit4, bit3
        end
    end
 
endmodule