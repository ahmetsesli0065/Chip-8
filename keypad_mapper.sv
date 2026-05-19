module chip8_keypad_mapper (
    input  logic [11:0] matrix_keys, // Scanner'dan gelen 12-bit
    input  logic [3:0]  de1_keys,    // Debouncer'dan gelen temiz 4-bit (KEY0-3)
    output logic [15:0] chip8_keys   // Selçuk'un CPU'suna giden 16-bit
);

    // CHIP-8 Tuş Dizilimi: 1, 2, 3, C | 4, 5, 6, D | 7, 8, 9, E | A, 0, B, F
    // 4x3 Keypad: [0]=1, [1]=4, [2]=7, [3]=* | [4]=2, [5]=5, [6]=8, [7]=0 | [8]=3, [9]=6, [10]=9, [11]=#

    // Sütun 0 (Sol)
    assign chip8_keys[1]  = matrix_keys[0]; // CHIP-8 '1' <- Keypad '1'
    assign chip8_keys[4]  = matrix_keys[1]; // CHIP-8 '4' <- Keypad '4'
    assign chip8_keys[7]  = matrix_keys[2]; // CHIP-8 '7' <- Keypad '7'
    assign chip8_keys[10] = matrix_keys[3]; // CHIP-8 'A' <- Keypad '*'
    
    // Sütun 1 (Orta)
    assign chip8_keys[2]  = matrix_keys[4]; // CHIP-8 '2' <- Keypad '2'
    assign chip8_keys[5]  = matrix_keys[5]; // CHIP-8 '5' <- Keypad '5'
    assign chip8_keys[8]  = matrix_keys[6]; // CHIP-8 '8' <- Keypad '8'
    assign chip8_keys[0]  = matrix_keys[7]; // CHIP-8 '0' <- Keypad '0'
    
    // Sütun 2 (Sağ)
    assign chip8_keys[3]  = matrix_keys[8]; // CHIP-8 '3' <- Keypad '3'
    assign chip8_keys[6]  = matrix_keys[9]; // CHIP-8 '6' <- Keypad '6'
    assign chip8_keys[9]  = matrix_keys[10];// CHIP-8 '9' <- Keypad '9'
    assign chip8_keys[11] = matrix_keys[11];// CHIP-8 'B' <- Keypad '#'
    
    // DE1-SoC Butonları
    assign chip8_keys[12] = ~de1_keys[0];    // CHIP-8 'C' <- KEY0
    assign chip8_keys[13] = ~de1_keys[1];    // CHIP-8 'D' <- KEY1
    assign chip8_keys[14] = ~de1_keys[2];    // CHIP-8 'E' <- KEY2
    assign chip8_keys[15] = ~de1_keys[3];    // CHIP-8 'F' <- KEY3

endmodule