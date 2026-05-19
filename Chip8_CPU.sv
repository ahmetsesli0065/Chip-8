module chip8_cpu (
    input  logic        clk,
    input  logic        rst_n,
    input  logic [15:0] key_pressed,

    // Bellek Arayüzü (Dual-Port)
    output logic [11:0] mem_addr_a,
    output logic [11:0] mem_addr_b,
    input  logic [7:0]  mem_data_a,
    input  logic [7:0]  mem_data_b,
    output logic [11:0] write_addr,
    output logic [7:0]  write_data,
    output logic        write_en,

    // Display Controller Arayüzü
    output logic        draw_en,       // DXYN — çizim başlat
    output logic [5:0]  draw_x,        // Vx koordinatı
    output logic [4:0]  draw_y,        // Vy koordinatı
    output logic [3:0]  draw_n,        // Sprite satır sayısı
    output logic [11:0] sprite_addr,   // I register
    input  logic        draw_done,     // Display controller bitti
    input  logic        vf_collision,  // Çakışma oldu mu
    output logic        cls_en,        // CLS — ekranı temizle

    // Diğer
    output logic        buzzer_on,
	 output logic [3:0] debug_state,
	 output logic [11:0] PC_out
);

    // ── İç Kayıtçılar ──────────────────────────────────────────
    logic [11:0] stack [0:15];
    logic [3:0]  sp;

    logic [15:0] current_opcode;
    logic [11:0] PC;
    logic [7:0]  V [0:15];
    logic [11:0] I;

    // Timer sinyalleri
    logic [7:0] delay_from_timer;
    logic       load_delay_sig;
    logic       load_sound_sig;

    // BCD yardımcı
    logic [11:0] bcd_save;
    logic [8:0]  sum;

    // FX55 / FX65 sayaçları
    logic [3:0] store_max;
    logic [3:0] store_count;

    // full_opcode wire
    logic [15:0] full_opcode;
    assign full_opcode = {mem_data_a, mem_data_b};

    // LFSR & Prescaler
    logic [7:0] lfsr_data_internal;
    logic       tick_60hz_internal;

    lfsr_rng u_lfsr (
        .clk       (clk),
        .rst_n     (rst_n),
        .lfsr_data (lfsr_data_internal)
    );

    prescaler_60hz u_prescaler (
        .clk       (clk),
        .rst_n     (rst_n),
        .tick_60hz (tick_60hz_internal)
    );

    // ── CPU Hız Sınırlayıcı: 50MHz → ~500Hz ───────────────────
    logic [16:0] cpu_tick_cnt;
    logic        cpu_tick;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cpu_tick_cnt <= 17'd0;
            cpu_tick     <= 1'b0;
        end else begin
            if (cpu_tick_cnt == 17'd99_999) begin
                cpu_tick_cnt <= 17'd0;
                cpu_tick     <= 1'b1;
            end else begin
                cpu_tick_cnt <= cpu_tick_cnt + 1'b1;
                cpu_tick     <= 1'b0;
            end
        end
    end

    // Timer Alt Modülü
    timer_unit u_timer (
        .clk        (clk),
        .rst_n      (rst_n),
        .tick_60hz  (tick_60hz_internal),
        .load_delay (load_delay_sig),
        .load_sound (load_sound_sig),
        .data_in    (V[current_opcode[11:8]]),
        .delay_out  (delay_from_timer),
        .sound_out  (),
        .audio_out_sq  (buzzer_on)
    );

    // ── FSM Durumları ──────────────────────────────────────────
    typedef enum logic [3:0] {
        IDLE,
        FETCH_1,
		  FETCH_2,
        DECODE_EXECUTE,
        BCD_WRITE_1,
        BCD_WRITE_2,
        BCD_WRITE_3,
        FX55_WRITE,
        FX65_READ_ADDR,
        FX65_READ_WAIT,
        FX65_READ_DATA,
        DXYN_WAIT      // Draw_done bekle
    } state_t;

    state_t state;

    // ── Ana FSM ────────────────────────────────────────────────
    
    // ── BCD Kombinasyonel Hesaplayıcı ─────────────────────────
    // Latch riski yok, saf kombinasyonel devre
    // Doğru double-dabble: önce shift, sonra kontrol
    logic [11:0] next_bcd;
    logic [7:0]  t_v;
    always_comb begin
        t_v      = V[full_opcode[11:8]];
        next_bcd = 12'd0;
        for (int i = 0; i < 8; i++) begin
            next_bcd = {next_bcd[10:0], t_v[7]};
            t_v      = {t_v[6:0], 1'b0};
            if (i < 7) begin
                if (next_bcd[3:0]  >= 5) next_bcd[3:0]  = next_bcd[3:0]  + 3;
                if (next_bcd[7:4]  >= 5) next_bcd[7:4]  = next_bcd[7:4]  + 3;
                if (next_bcd[11:8] >= 5) next_bcd[11:8] = next_bcd[11:8] + 3;
            end
        end
    end

always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            PC             <= 12'h200;
            sp             <= 4'h0;
            I              <= 12'h0;
            state          <= IDLE;
            write_en       <= 1'b0;
            load_delay_sig <= 1'b0;
            load_sound_sig <= 1'b0;
            current_opcode <= 16'h0;
            store_count    <= 4'h0;
            store_max      <= 4'h0;
            mem_addr_a     <= 12'h200;
            mem_addr_b     <= 12'h201;
            write_addr     <= 12'h0;
            draw_en        <= 1'b0;
            cls_en         <= 1'b0;
            draw_x         <= 6'h0;
            draw_y         <= 5'h0;
            draw_n         <= 4'h0;
            sprite_addr    <= 12'h0;
            for (int k = 0; k < 16; k++) V[k] <= 8'h0;
        end else begin
            case (state)

                // ── IDLE ────────────────────────────────────────
                IDLE: begin
                    write_en <= 1'b0; // Boşta beklerken RAM yazmasını kapat
                    if (cpu_tick)
                        state <= FETCH_1;
                end

                // ── FETCH_1 ──────────────────────────────────────
                FETCH_1: begin
                    mem_addr_a <= PC;
                    mem_addr_b <= PC + 1;
                    draw_en    <= 1'b0;  // draw_en tek cycle yüksek kalır
                    cls_en     <= 1'b0;  // cls_en tek cycle yüksek kalır
                    state      <= FETCH_2;
                end
					 
					 // ── FETCH_2 (RAM'i Bekle) ───────────────────────
					 FETCH_2: begin
						  state <= DECODE_EXECUTE; // Sadece 1 cycle bekle ve geç
                end

                // ── DECODE & EXECUTE ────────────────────────────
                DECODE_EXECUTE: begin
                    current_opcode <= full_opcode;
                    load_delay_sig <= 1'b0;
                    load_sound_sig <= 1'b0;
                    write_en       <= 1'b0;
                    draw_en        <= 1'b0;
                    cls_en         <= 1'b0;

                    case (full_opcode[15:12])

                        // ── 0x00E0 CLS / 0x00EE RET ─────────────
                        4'h0: begin
                            case (full_opcode[7:0])
                                8'hE0: begin  // CLS
                                    // cls_en'i yükselt, display controller
                                    // VRAM'i temizlerken CPU beklemez
                                    // (CLS display controller'da draw_done üretiyor
                                    //  ama basit tutmak için CPU beklemeden devam eder)
                                    cls_en     <= 1'b1;
                                    PC         <= PC + 2;
                                    mem_addr_a <= PC + 2;
                                    mem_addr_b <= PC + 3;
                                    state      <= IDLE;
                                end
                                8'hEE: begin  // RET
                                    sp         <= sp - 1;
                                    PC         <= stack[sp - 1];
                                    mem_addr_a <= stack[sp - 1];
                                    mem_addr_b <= stack[sp - 1] + 1;
                                    state      <= IDLE;
                                end
                                default: begin
                                    PC         <= PC + 2;
                                    mem_addr_a <= PC + 2;
                                    mem_addr_b <= PC + 3;
                                    state      <= IDLE;
                                end
                            endcase
                        end

                        4'h1: begin // JP addr
                            PC         <= full_opcode[11:0];
                            mem_addr_a <= full_opcode[11:0];
                            mem_addr_b <= full_opcode[11:0] + 1;
                            state      <= IDLE;
                        end

                        4'h2: begin // CALL addr
                            stack[sp]  <= PC + 2;
                            sp         <= sp + 1;
                            PC         <= full_opcode[11:0];
                            mem_addr_a <= full_opcode[11:0];
                            mem_addr_b <= full_opcode[11:0] + 1;
                            state      <= IDLE;
                        end

                        4'h3: begin // SE Vx, NN
                            if (V[full_opcode[11:8]] == full_opcode[7:0]) begin
                                PC <= PC + 4; mem_addr_a <= PC+4; mem_addr_b <= PC+5;
                            end else begin
                                PC <= PC + 2; mem_addr_a <= PC+2; mem_addr_b <= PC+3;
                            end
                            state <= IDLE;
                        end

                        4'h4: begin // SNE Vx, NN
                            if (V[full_opcode[11:8]] != full_opcode[7:0]) begin
                                PC <= PC + 4; mem_addr_a <= PC+4; mem_addr_b <= PC+5;
                            end else begin
                                PC <= PC + 2; mem_addr_a <= PC+2; mem_addr_b <= PC+3;
                            end
                            state <= IDLE;
                        end

                        4'h5: begin // SE Vx, Vy
                            if (V[full_opcode[11:8]] == V[full_opcode[7:4]]) begin
                                PC <= PC + 4; mem_addr_a <= PC+4; mem_addr_b <= PC+5;
                            end else begin
                                PC <= PC + 2; mem_addr_a <= PC+2; mem_addr_b <= PC+3;
                            end
                            state <= IDLE;
                        end

                        4'h6: begin // LD Vx, NN
                            V[full_opcode[11:8]] <= full_opcode[7:0];
                            PC <= PC+2; mem_addr_a <= PC+2; mem_addr_b <= PC+3;
                            state <= IDLE;
                        end

                        4'h7: begin // ADD Vx, NN
                            V[full_opcode[11:8]] <= V[full_opcode[11:8]] + full_opcode[7:0];
                            PC <= PC+2; mem_addr_a <= PC+2; mem_addr_b <= PC+3;
                            state <= IDLE;
                        end

                        4'h8: begin
                            case (full_opcode[3:0])
                                4'h0: begin
                                    V[full_opcode[11:8]] <= V[full_opcode[7:4]];
                                    PC <= PC+2; mem_addr_a <= PC+2; mem_addr_b <= PC+3; state <= IDLE;
                                end
                                4'h1: begin
                                    V[full_opcode[11:8]] <= V[full_opcode[11:8]] | V[full_opcode[7:4]];
                                    PC <= PC+2; mem_addr_a <= PC+2; mem_addr_b <= PC+3; state <= IDLE;
                                end
                                4'h2: begin
                                    V[full_opcode[11:8]] <= V[full_opcode[11:8]] & V[full_opcode[7:4]];
                                    PC <= PC+2; mem_addr_a <= PC+2; mem_addr_b <= PC+3; state <= IDLE;
                                end
                                4'h3: begin
                                    V[full_opcode[11:8]] <= V[full_opcode[11:8]] ^ V[full_opcode[7:4]];
                                    PC <= PC+2; mem_addr_a <= PC+2; mem_addr_b <= PC+3; state <= IDLE;
                                end
                                4'h4: begin
                                    sum = {1'b0, V[full_opcode[11:8]]} + {1'b0, V[full_opcode[7:4]]};
                                    V[full_opcode[11:8]] <= sum[7:0];
                                    V[4'hF] <= {7'b0, sum[8]};
                                    PC <= PC+2; mem_addr_a <= PC+2; mem_addr_b <= PC+3; state <= IDLE;
                                end
                                4'h5: begin
                                    V[4'hF] <= (V[full_opcode[11:8]] >= V[full_opcode[7:4]]) ? 8'h01 : 8'h00;
                                    V[full_opcode[11:8]] <= V[full_opcode[11:8]] - V[full_opcode[7:4]];
                                    PC <= PC+2; mem_addr_a <= PC+2; mem_addr_b <= PC+3; state <= IDLE;
                                end
                                4'h6: begin
                                    V[4'hF] <= {7'b0, V[full_opcode[11:8]][0]};
                                    V[full_opcode[11:8]] <= V[full_opcode[11:8]] >> 1;
                                    PC <= PC+2; mem_addr_a <= PC+2; mem_addr_b <= PC+3; state <= IDLE;
                                end
                                4'h7: begin
                                    V[4'hF] <= (V[full_opcode[7:4]] >= V[full_opcode[11:8]]) ? 8'h01 : 8'h00;
                                    V[full_opcode[11:8]] <= V[full_opcode[7:4]] - V[full_opcode[11:8]];
                                    PC <= PC+2; mem_addr_a <= PC+2; mem_addr_b <= PC+3; state <= IDLE;
                                end
                                4'hE: begin
                                    V[4'hF] <= {7'b0, V[full_opcode[11:8]][7]};
                                    V[full_opcode[11:8]] <= V[full_opcode[11:8]] << 1;
                                    PC <= PC+2; mem_addr_a <= PC+2; mem_addr_b <= PC+3; state <= IDLE;
                                end
                                default: begin
                                    PC <= PC+2; mem_addr_a <= PC+2; mem_addr_b <= PC+3; state <= IDLE;
                                end
                            endcase
                        end

                        4'h9: begin // SNE Vx, Vy
                            if (V[full_opcode[11:8]] != V[full_opcode[7:4]]) begin
                                PC <= PC + 4; mem_addr_a <= PC+4; mem_addr_b <= PC+5;
                            end else begin
                                PC <= PC + 2; mem_addr_a <= PC+2; mem_addr_b <= PC+3;
                            end
                            state <= IDLE;
                        end

                        4'hA: begin // LD I, addr
                            I          <= full_opcode[11:0];
                            PC         <= PC + 2;
                            mem_addr_a <= PC + 2;
                            mem_addr_b <= PC + 3;
                            state      <= IDLE;
                        end

                        4'hB: begin // JP V0+addr
                            PC         <= {4'b0, V[0]} + full_opcode[11:0];
                            mem_addr_a <= {4'b0, V[0]} + full_opcode[11:0];
                            mem_addr_b <= {4'b0, V[0]} + full_opcode[11:0] + 1;
                            state      <= IDLE;
                        end

                        4'hC: begin // RND Vx, NN
                            V[full_opcode[11:8]] <= lfsr_data_internal & full_opcode[7:0];
                            PC <= PC+2; mem_addr_a <= PC+2; mem_addr_b <= PC+3;
                            state <= IDLE;
                        end

                        // ── DXYN DRW ─────────────────────────────
                        4'hD: begin
                            // Display controller'a sinyalleri ver
                            draw_en     <= 1'b1;
                            draw_x      <= V[full_opcode[11:8]][5:0]; // Vx
                            draw_y      <= V[full_opcode[7:4]][4:0];  // Vy
                            draw_n      <= full_opcode[3:0];          // N
                            sprite_addr <= I;
                            // draw_done gelene kadar DXYN_WAIT'te bekle
                            state <= DXYN_WAIT;
                        end

                        4'hE: begin
                            case (full_opcode[7:0])
                                8'h9E: begin
                                    if (key_pressed[V[full_opcode[11:8]][3:0]]) begin
                                        PC <= PC + 4; mem_addr_a <= PC+4; mem_addr_b <= PC+5;
                                    end else begin
                                        PC <= PC + 2; mem_addr_a <= PC+2; mem_addr_b <= PC+3;
                                    end
                                    state <= IDLE;
                                end
                                8'hA1: begin
                                    if (!key_pressed[V[full_opcode[11:8]][3:0]]) begin
                                        PC <= PC + 4; mem_addr_a <= PC+4; mem_addr_b <= PC+5;
                                    end else begin
                                        PC <= PC + 2; mem_addr_a <= PC+2; mem_addr_b <= PC+3;
                                    end
                                    state <= IDLE;
                                end
                                default: begin
                                    PC <= PC+2; mem_addr_a <= PC+2; mem_addr_b <= PC+3; state <= IDLE;
                                end
                            endcase
                        end

                        4'hF: begin
                            case (full_opcode[7:0])
                                8'h07: begin
                                    V[full_opcode[11:8]] <= delay_from_timer;
                                    PC <= PC+2; mem_addr_a <= PC+2; mem_addr_b <= PC+3; state <= IDLE;
                                end
                                8'h0A: begin
                                    if (|key_pressed) begin
                                        V[full_opcode[11:8]] <=
                                            key_pressed[0]  ? 8'h0 :
                                            key_pressed[1]  ? 8'h1 :
                                            key_pressed[2]  ? 8'h2 :
                                            key_pressed[3]  ? 8'h3 :
                                            key_pressed[4]  ? 8'h4 :
                                            key_pressed[5]  ? 8'h5 :
                                            key_pressed[6]  ? 8'h6 :
                                            key_pressed[7]  ? 8'h7 :
                                            key_pressed[8]  ? 8'h8 :
                                            key_pressed[9]  ? 8'h9 :
                                            key_pressed[10] ? 8'hA :
                                            key_pressed[11] ? 8'hB :
                                            key_pressed[12] ? 8'hC :
                                            key_pressed[13] ? 8'hD :
                                            key_pressed[14] ? 8'hE :
                                                              8'hF;
                                        PC <= PC+2; mem_addr_a <= PC+2; mem_addr_b <= PC+3; state <= IDLE;
                                    end
                                end
                                8'h15: begin
                                    load_delay_sig <= 1'b1;
                                    PC <= PC+2; mem_addr_a <= PC+2; mem_addr_b <= PC+3; state <= IDLE;
                                end
                                8'h18: begin
                                    load_sound_sig <= 1'b1;
                                    PC <= PC+2; mem_addr_a <= PC+2; mem_addr_b <= PC+3; state <= IDLE;
                                end
                                8'h1E: begin
                                    I  <= I + {4'b0, V[full_opcode[11:8]]};
                                    PC <= PC+2; mem_addr_a <= PC+2; mem_addr_b <= PC+3; state <= IDLE;
                                end
                                8'h29: begin
                                    I  <= {4'b0, V[full_opcode[11:8]][3:0]} * 12'd5;
                                    PC <= PC+2; mem_addr_a <= PC+2; mem_addr_b <= PC+3; state <= IDLE;
                                end
                                8'h33: begin
                                    // Combinational devrenin sonucunu kaydet
                                    bcd_save <= next_bcd;
                                    state    <= BCD_WRITE_1;
                                end
                                8'h55: begin
                                    store_max   <= full_opcode[11:8];
                                    store_count <= 4'h0;
                                    state       <= FX55_WRITE;
                                end
                                8'h65: begin
                                    store_max   <= full_opcode[11:8];
                                    store_count <= 4'h0;
                                    state       <= FX65_READ_ADDR;
                                end
                                default: begin
                                    PC <= PC+2; mem_addr_a <= PC+2; mem_addr_b <= PC+3; state <= IDLE;
                                end
                            endcase
                        end

                        default: begin
                            PC         <= PC + 2;
                            mem_addr_a <= PC + 2;
                            mem_addr_b <= PC + 3;
                            state      <= IDLE;
                        end
                    endcase
                end // DECODE_EXECUTE

                // ── DXYN_WAIT ──────────────────────────────────
                // draw_en bir cycle yüksek gitti, şimdi 0'la
                // draw_done gelene kadar burada bekle
                DXYN_WAIT: begin
                    draw_en <= 1'b0; // tek cycle yeterliydi
                    if (draw_done) begin
                        // Collision sonucunu VF'ye yaz
                        V[4'hF]    <= {7'b0, vf_collision};
                        PC         <= PC + 2;
                        mem_addr_a <= PC + 2;
                        mem_addr_b <= PC + 3;
                        state      <= IDLE;
                    end
                    // draw_done gelmemişse burada beklemeye devam et
                end

                // ── BCD_WRITE_* ────────────────────────────────
                BCD_WRITE_1: begin
                    write_addr <= I;
                    write_data <= bcd_save[11:8];
                    write_en   <= 1'b1;
                    state      <= BCD_WRITE_2;
                end
                BCD_WRITE_2: begin
                    write_addr <= I + 12'd1;
                    write_data <= bcd_save[7:4];
                    write_en   <= 1'b1;
                    state      <= BCD_WRITE_3;
                end
                BCD_WRITE_3: begin
                    write_addr <= I + 12'd2;
                    write_data <= bcd_save[3:0];
                    write_en   <= 1'b1;
                    PC         <= PC + 2;
                    mem_addr_a <= PC + 2;
                    mem_addr_b <= PC + 3;
                    state      <= IDLE;
                end

                // ── FX55_WRITE ─────────────────────────────────
                FX55_WRITE: begin
                    write_addr <= I + {8'b0, store_count};
                    write_data <= V[store_count];
                    write_en   <= 1'b1;
                    if (store_count == store_max) begin
                        PC         <= PC + 2;
                        mem_addr_a <= PC + 2;
                        mem_addr_b <= PC + 3;
                        state      <= IDLE;
                    end else begin
                        store_count <= store_count + 1;
                    end
                end

                // ── FX65_READ_ADDR ─────────────────────────────
                FX65_READ_ADDR: begin
                    mem_addr_a <= I + {8'b0, store_count};
                    write_en   <= 1'b0;
                    state      <= FX65_READ_WAIT;
                end

                // ── FX65_READ_WAIT ─────────────────────────────
                // RAM'in adresi işleyip mem_data_a'yı güncellemesi için 1 cycle bekle
                FX65_READ_WAIT: begin
                    state <= FX65_READ_DATA;
                end

                // ── FX65_READ_DATA ─────────────────────────────
                FX65_READ_DATA: begin
                    V[store_count] <= mem_data_a;
                    if (store_count == store_max) begin
                        PC         <= PC + 2;
                        mem_addr_a <= PC + 2;
                        mem_addr_b <= PC + 3;
                        state      <= IDLE;
                    end else begin
                        store_count <= store_count + 1;
                        state       <= FX65_READ_ADDR; // Yeni adres → WAIT → DATA
                    end
                end

                default: state <= IDLE;

            endcase
        end
    end
	 assign debug_state = state;
	 assign PC_out = PC;

endmodule