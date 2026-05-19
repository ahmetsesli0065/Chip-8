module debug_display_system (
    input  logic [15:0] data_to_show, // PC veya Opcode (16-bit)
    output logic [6:0]  hex3,         // En soldaki rakam
    output logic [6:0]  hex2,
    output logic [6:0]  hex1,
    output logic [6:0]  hex0          // En sağdaki rakam
);

    // Her bir haneyi dekoder modülüne bağlıyoruz (Instantiation)
    // data_to_show[15:12] -> En soldaki 4 bit
    hex_digit_decoder d3 (.bin_in(data_to_show[15:12]), .hex_out(hex3));
    hex_digit_decoder d2 (.bin_in(data_to_show[11:8]),  .hex_out(hex2));
    hex_digit_decoder d1 (.bin_in(data_to_show[7:4]),   .hex_out(hex1));
    hex_digit_decoder d0 (.bin_in(data_to_show[3:0]),   .hex_out(hex0));

endmodule

module hex_digit_decoder (
    input  logic [3:0] bin_in,   // 4-bitlik giriş (0-15)
    output logic [6:0] hex_out   // 7-segment çıkışı (Active-low)
);
    // 0: yanıyor, 1: sönük (DE1-SoC standartı)
    always_comb begin
        case (bin_in)
            4'h0: hex_out = 7'b1000000; // 0
            4'h1: hex_out = 7'b1111001; // 1
            4'h2: hex_out = 7'b0100100; // 2
            4'h3: hex_out = 7'b0110000; // 3
            4'h4: hex_out = 7'b0011001; // 4
            4'h5: hex_out = 7'b0010010; // 5
            4'h6: hex_out = 7'b0000010; // 6
            4'h7: hex_out = 7'b1111000; // 7
            4'h8: hex_out = 7'b0000000; // 8
            4'h9: hex_out = 7'b0010000; // 9
            4'hA: hex_out = 7'b0001000; // A
            4'hB: hex_out = 7'b0000011; // b
            4'hC: hex_out = 7'b1000110; // C
            4'hD: hex_out = 7'b0100001; // d
            4'hE: hex_out = 7'b0000110; // E
            4'hF: hex_out = 7'b0001110; // F
            default: hex_out = 7'b1111111; // Hepsi sönük
        endcase
    end
endmodule