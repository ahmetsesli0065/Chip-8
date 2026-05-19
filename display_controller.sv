module display_controller (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        draw_en,
    input  logic [5:0]  draw_x,
    input  logic [4:0]  draw_y,
    input  logic [3:0]  draw_n,
    input  logic [11:0] sprite_addr,
    output logic        vf_collision,
    output logic        draw_done,
    input  logic        cls_en,
    output logic [11:0] sprite_mem_addr,
    input  logic [7:0]  sprite_mem_data,
    input  logic [5:0]  vga_x,
    input  logic [4:0]  vga_y,
    output logic        pixel_data,
    input  logic        menu_mode,
    input  logic [2:0]  game_select
);

    logic vram [0:2047];

    typedef enum logic [2:0] {
        IDLE,
        CLS_STATE,
        DRAW_WAIT,
        DRAW_FETCH,
        DRAW_PIXEL,
        DRAW_DONE_ST
    } state_t;

    state_t state;

    logic [10:0] cls_count;
    logic [3:0]  row_count;
    logic [2:0]  bit_count;
    logic [7:0]  sprite_byte;
    logic [5:0]  base_x;
    logic [4:0]  base_y;
    logic [3:0]  n_rows;
    logic [11:0] spr_addr;
    logic        collision_flag;

    logic [5:0]  px;
    logic [4:0]  py;
    logic [10:0] vram_addr;
    logic        spr_bit;

    assign px        = (base_x + {3'b0, bit_count}) % 64;
    assign py        = base_y + row_count;
    assign vram_addr = {py, px};
    assign spr_bit   = sprite_byte[7 - bit_count];

    logic [2:0] box_idx;
    logic [3:0] lx;
    logic [3:0] ly;
    logic in_box_zone;
    logic is_border;
    logic menu_pixel;

    assign box_idx = {vga_y[4], vga_x[5:4]};
    assign lx = vga_x[3:0];
    assign ly = vga_y[3:0];
    assign in_box_zone = (lx >= 4'd2 && lx <= 4'd13 && ly >= 4'd2 && ly <= 4'd13);
    assign is_border = ((lx == 4'd2 || lx == 4'd13) && (ly >= 4'd2 && ly <= 4'd13)) || ((ly == 4'd2 || ly == 4'd13) && (lx >= 4'd2 && lx <= 4'd13));
    
    logic [2:0] sub_x;
    logic [2:0] sub_y;
    assign sub_x = lx - 4'd6;
    assign sub_y = ly - 4'd5;

    logic rom_pixel;
    always_comb begin
        rom_pixel = 1'b0;
        if (lx >= 4'd6 && lx <= 4'd8 && ly >= 4'd5 && ly <= 4'd9) begin
            case (box_idx)
                3'd0: begin
                    case (sub_y)
                        3'd0: rom_pixel = (sub_x == 3'd1);
                        3'd1: rom_pixel = (sub_x == 3'd0 || sub_x == 3'd1);
                        3'd2: rom_pixel = (sub_x == 3'd1);
                        3'd3: rom_pixel = (sub_x == 3'd1);
                        3'd4: rom_pixel = 1'b1;
                    endcase
                end
                3'd1: begin
                    case (sub_y)
                        3'd0: rom_pixel = 1'b1;
                        3'd1: rom_pixel = (sub_x == 3'd2);
                        3'd2: rom_pixel = 1'b1;
                        3'd3: rom_pixel = (sub_x == 3'd0);
                        3'd4: rom_pixel = 1'b1;
                    endcase
                end
                3'd2: begin
                    case (sub_y)
                        3'd0: rom_pixel = 1'b1;
                        3'd1: rom_pixel = (sub_x == 3'd2);
                        3'd2: rom_pixel = 1'b1;
                        3'd3: rom_pixel = (sub_x == 3'd2);
                        3'd4: rom_pixel = 1'b1;
                    endcase
                end
                3'd3: begin
                    case (sub_y)
                        3'd0: rom_pixel = (sub_x == 3'd0 || sub_x == 3'd2);
                        3'd1: rom_pixel = (sub_x == 3'd0 || sub_x == 3'd2);
                        3'd2: rom_pixel = 1'b1;
                        3'd3: rom_pixel = (sub_x == 3'd2);
                        3'd4: rom_pixel = (sub_x == 3'd2);
                    endcase
                end
                3'd4: begin
                    case (sub_y)
                        3'd0: rom_pixel = 1'b1;
                        3'd1: rom_pixel = (sub_x == 3'd0);
                        3'd2: rom_pixel = 1'b1;
                        3'd3: rom_pixel = (sub_x == 3'd2);
                        3'd4: rom_pixel = 1'b1;
                    endcase
                end
                3'd5: begin
                    case (sub_y)
                        3'd0: rom_pixel = 1'b1;
                        3'd1: rom_pixel = (sub_x == 3'd0);
                        3'd2: rom_pixel = 1'b1;
                        3'd3: rom_pixel = (sub_x == 3'd0 || sub_x == 3'd2);
                        3'd4: rom_pixel = 1'b1;
                    endcase
                end
                3'd6: begin
                    case (sub_y)
                        3'd0: rom_pixel = 1'b1;
                        3'd1: rom_pixel = (sub_x == 3'd2);
                        3'd2: rom_pixel = (sub_x == 3'd2);
                        3'd3: rom_pixel = (sub_x == 3'd2);
                        3'd4: rom_pixel = (sub_x == 3'd2);
                    endcase
                end
                3'd7: begin
                    case (sub_y)
                        3'd0: rom_pixel = 1'b1;
                        3'd1: rom_pixel = (sub_x == 3'd0 || sub_x == 3'd2);
                        3'd2: rom_pixel = 1'b1;
                        3'd3: rom_pixel = (sub_x == 3'd0 || sub_x == 3'd2);
                        3'd4: rom_pixel = 1'b1;
                    endcase
                end
            endcase
        end
    end

    assign menu_pixel = (box_idx == game_select) ? (in_box_zone ? ~rom_pixel : is_border) : (is_border | rom_pixel);
    assign pixel_data = menu_mode ? menu_pixel : vram[{vga_y, vga_x}];

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state           <= IDLE;
            cls_count       <= 11'd0;
            row_count       <= 4'd0;
            bit_count       <= 3'd0;
            vf_collision    <= 1'b0;
            draw_done       <= 1'b0;
            collision_flag  <= 1'b0;
            sprite_mem_addr <= 12'h0;
            base_x          <= 6'd0;
            base_y          <= 5'd0;
            n_rows          <= 4'd0;
            spr_addr        <= 12'h0;
            sprite_byte     <= 8'h0;
            for (int i = 0; i < 2048; i++) vram[i] <= 1'b0;
        end else begin
            case (state)
                IDLE: begin
                    draw_done    <= 1'b0;
                    vf_collision <= 1'b0;
                    if (cls_en) begin
                        cls_count <= 11'd0;
                        state     <= CLS_STATE;
                    end else if (draw_en) begin
                        base_x          <= draw_x % 64;
                        base_y          <= draw_y % 32;
                        n_rows          <= (draw_n == 4'd0) ? 4'd15 : draw_n - 4'd1;
                        spr_addr        <= sprite_addr;
                        row_count       <= 4'd0;
                        collision_flag  <= 1'b0;
                        sprite_mem_addr <= sprite_addr;
                        state           <= DRAW_WAIT;
                    end
                end
                CLS_STATE: begin
                    vram[cls_count] <= 1'b0;
                    if (cls_count == 11'd2047) begin
                        draw_done <= 1'b1;
                        state     <= IDLE;
                    end else begin
                        cls_count <= cls_count + 1;
                    end
                end
                DRAW_WAIT: begin
                    state <= DRAW_FETCH;
                end
                DRAW_FETCH: begin
                    sprite_byte <= sprite_mem_data;
                    bit_count   <= 3'd0;
                    state       <= DRAW_PIXEL;
                end
                DRAW_PIXEL: begin
                    if (py < 32) begin
                        if (vram[vram_addr] & spr_bit)
                            collision_flag <= 1'b1;
                        vram[vram_addr] <= vram[vram_addr] ^ spr_bit;
                    end
                    if (bit_count == 3'd7) begin
                        if (row_count == n_rows) begin
                            state <= DRAW_DONE_ST;
                        end else begin
                            row_count       <= row_count + 1;
                            sprite_mem_addr <= spr_addr + {8'b0, row_count} + 12'd1;
                            state           <= DRAW_WAIT;
                        end
                    end else begin
                        bit_count <= bit_count + 1;
                    end
                end
                DRAW_DONE_ST: begin
                    vf_collision <= collision_flag;
                    draw_done    <= 1'b1;
                    state        <= IDLE;
                end
                default: state <= IDLE;
            endcase
        end
    end

endmodule