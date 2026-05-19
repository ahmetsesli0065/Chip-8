module timer_unit (
    input  logic        clk,           // 50MHz
    input  logic        rst_n,
    input  logic        tick_60hz,     // Prescaler'dan gelen 60Hz pulse
    
    // CPU Arayüzü (Selçuk'tan gelecek sinyaller)
    input  logic        load_delay,    
    input  logic        load_sound,    
    input  logic [7:0]  data_in,       
    
    output logic [7:0]  delay_out,     
    output logic [7:0]  sound_out,     
    output logic        audio_out_sq   // FPGA pinine gidecek gerçek "BİP" sinyali
);

    logic [7:0] delay_reg, sound_reg;
    logic       buzzer_on;

    // --- 1. Timer Sayaç Mantığı ---
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            delay_reg <= 8'h0;
            sound_reg <= 8'h0;
        end else begin
            // Delay Timer Azalma
            if (load_delay) 
                delay_reg <= data_in;
            else if (tick_60hz && delay_reg > 0) 
                delay_reg <= delay_reg - 1'b1;

            // Sound Timer Azalma
            if (load_sound) 
                sound_reg <= data_in;
            else if (tick_60hz && sound_reg > 0) 
                sound_reg <= sound_reg - 1'b1;
        end
    end

    // --- 2. Ses Jeneratörü ---
    logic [16:0] tone_count;
    logic        tone_out;
    
    assign buzzer_on = (sound_reg > 0); // Sound reg 0 değilse ses çıksın

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tone_count <= 17'd0;
            tone_out   <= 1'b0;
        end else if (buzzer_on) begin
            // 50MHz / 440Hz / 2 = ~56818 çevrimde bir sinyali tersle (Toggle)
            if (tone_count >= 17'd56817) begin 
                tone_count <= 17'd0;
                tone_out   <= ~tone_out;
            end else begin
                tone_count <= tone_count + 1'b1;
            end
        end else begin
            tone_count <= 17'd0;
            tone_out   <= 1'b0;
        end
    end

    // --- 3. Çıkış Atamaları ---
    assign delay_out    = delay_reg;
    assign sound_out    = sound_reg;
    assign audio_out_sq = tone_out; // Fiziksel buzzer pinine gidecek olan sinyal

endmodule