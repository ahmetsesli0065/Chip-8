// ============================================================
// Prescaler — 50 MHz → 60 Hz tick üreteci
// DE1-SoC board clock: 50 MHz
//
// 50_000_000 / 60 = 833_333 cycle → her 833_333 clk'ta
// bir cycle yüksek olan tick sinyali üretilir
// ============================================================
module prescaler_60hz (
    input  logic clk,
    input  logic rst_n,
    output logic tick_60hz  // timer_unit'e ve CPU'ya gider
);
 
    // 50MHz / 60Hz = 833_333.3... → en yakın tam sayı
    localparam integer CLK_FREQ   = 50_000_000;
    localparam integer TARGET_HZ  = 60;
    localparam integer COUNT_MAX  = CLK_FREQ / TARGET_HZ - 1; // 833_332
 
    logic [19:0] counter; // 2^20 = 1_048_576 > 833_332, yeterli
 
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            counter   <= 20'd0;
            tick_60hz <= 1'b0;
        end else begin
            if (counter == COUNT_MAX) begin
                counter   <= 20'd0;
                tick_60hz <= 1'b1; // Tek cycle yüksek
            end else begin
                counter   <= counter + 20'd1;
                tick_60hz <= 1'b0;
            end
        end
    end
 
endmodule