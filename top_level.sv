module top_level (
    input  logic        CLOCK_50,
    input  logic [3:0]  KEY,
    input  logic [0:0]  SW,
    output logic [7:0]  VGA_R,
    output logic [7:0]  VGA_G,
    output logic [7:0]  VGA_B,
    output logic        VGA_HS,
    output logic        VGA_VS,
    output logic        VGA_BLANK_N,
    output logic        VGA_SYNC_N,
    output logic        VGA_CLK,
    output logic [6:0]  HEX0,
    output logic [6:0]  HEX1,
    output logic [6:0]  HEX2,
    output logic [6:0]  HEX3,
    input  logic [3:0]  KEYPAD_ROW,
    output logic [2:0]  KEYPAD_COL,
    output logic        BUZZER
);

    logic rst_n;
    assign rst_n = KEY[0];

    logic [11:0] mem_addr_a_cpu, mem_addr_b;
    logic [7:0]  mem_data_a, mem_data_b;
    logic [11:0] write_addr;
    logic [7:0]  write_data;
    logic        write_en;
    
    logic        draw_en, cls_en, draw_done, vf_collision;
    logic [5:0]  draw_x;
    logic [4:0]  draw_y;
    logic [3:0]  draw_n;
    logic [11:0] sprite_addr;
    logic [11:0] sprite_mem_addr;
    logic [7:0]  sprite_mem_data;
    
    logic [5:0]  vga_req_x;
    logic [4:0]  vga_req_y;
    logic        pixel_data;
    
    logic [11:0] matrix_keys;
    logic [3:0]  de1_keys_clean;
    logic [15:0] chip8_keys;
    
    logic [3:0]  debug_cpu_state;
    logic [11:0] debug_pc_out;

    logic [2:0]  game_select;
    logic        cpu_rst_n;
    logic        menu_mode;

    logic draw_active;
    always_ff @(posedge CLOCK_50 or negedge rst_n) begin
        if (!rst_n)
            draw_active <= 1'b0;
        else if (draw_en)
            draw_active <= 1'b1;
        else if (draw_done)
            draw_active <= 1'b0;
    end

    logic [11:0] ram_addr_a_mux;
    assign ram_addr_a_mux  = (draw_active | draw_en) ? sprite_mem_addr : mem_addr_a_cpu;
    assign sprite_mem_data = mem_data_a; 

    menu_system u_menu (
        .clk(CLOCK_50),
        .rst_n(rst_n),
        .btn_menu(SW[0]),
        .key_pressed(chip8_keys),
        .game_select(game_select),
        .cpu_rst_n(cpu_rst_n),
        .menu_mode(menu_mode)
    );

    chip8_cpu u_cpu (
        .clk          (CLOCK_50),
        .rst_n        (cpu_rst_n),
        .key_pressed  (chip8_keys),
        .mem_addr_a   (mem_addr_a_cpu),
        .mem_addr_b   (mem_addr_b),
        .mem_data_a   (mem_data_a),
        .mem_data_b   (mem_data_b),
        .write_addr   (write_addr),
        .write_data   (write_data),
        .write_en     (write_en),
        .draw_en      (draw_en),
        .draw_x       (draw_x),
        .draw_y       (draw_y),
        .draw_n       (draw_n),
        .sprite_addr  (sprite_addr),
        .draw_done    (draw_done),
        .vf_collision (vf_collision),
        .cls_en       (cls_en),
        .buzzer_on    (BUZZER),
        .debug_state  (debug_cpu_state),
        .PC_out       (debug_pc_out)
    );

    memory_unit u_ram (
        .clk        (CLOCK_50),
        .mem_addr_a ({game_select, ram_addr_a_mux}),
        .mem_addr_b ({game_select, mem_addr_b}),
        .mem_data_a (mem_data_a),
        .mem_data_b (mem_data_b),
        .write_addr ({game_select, write_addr}),
        .write_data (write_data),
        .write_en   (write_en)
    );

    display_controller u_display (
        .clk             (CLOCK_50),
        .rst_n           (rst_n),
        .draw_en         (draw_en),
        .draw_x          (draw_x),
        .draw_y          (draw_y),
        .draw_n          (draw_n),
        .sprite_addr     (sprite_addr),
        .vf_collision    (vf_collision),
        .draw_done       (draw_done),
        .cls_en          (cls_en),
        .sprite_mem_addr (sprite_mem_addr),
        .sprite_mem_data (sprite_mem_data),
        .vga_x           (vga_req_x),
        .vga_y           (vga_req_y),
        .pixel_data      (pixel_data),
        .menu_mode       (menu_mode),
        .game_select     (game_select)
    );

    vga_driver u_vga (
        .CLOCK_50    (CLOCK_50),
        .reset       (KEY[0]),
        .pixel_data  (pixel_data),
        .chip8_x_out (vga_req_x),
        .chip8_y_out (vga_req_y),
        .VGA_R       (VGA_R),
        .VGA_G       (VGA_G),
        .VGA_B       (VGA_B),
        .VGA_HS      (VGA_HS),
        .VGA_VS      (VGA_VS),
        .VGA_BLANK_N (VGA_BLANK_N),
        .VGA_SYNC_N  (VGA_SYNC_N),
        .VGA_CLK     (VGA_CLK)
    );

    matrix_4x3_scanner u_scanner (
        .clk      (CLOCK_50),
        .rst_n    (rst_n),
        .row_in   (KEYPAD_ROW),
        .col_out  (KEYPAD_COL),
        .keys_out (matrix_keys)
    );

    debouncer u_deb1 (.clk(CLOCK_50), .rst_n(rst_n), .noisy_in(KEY[1]), .clean_out(de1_keys_clean[0]));
    debouncer u_deb2 (.clk(CLOCK_50), .rst_n(rst_n), .noisy_in(KEY[2]), .clean_out(de1_keys_clean[1]));
    debouncer u_deb3 (.clk(CLOCK_50), .rst_n(rst_n), .noisy_in(KEY[3]), .clean_out(de1_keys_clean[2]));
    assign de1_keys_clean[3] = 1'b1;

    chip8_keypad_mapper u_mapper (
        .matrix_keys (matrix_keys),
        .de1_keys    (de1_keys_clean),
        .chip8_keys  (chip8_keys)
    );

    debug_display_system u_debug (
        .data_to_show ({4'b0, debug_pc_out}), 
        .hex3         (HEX3),
        .hex2         (HEX2),
        .hex1         (HEX1),
        .hex0         ()
    );

    hex_digit_decoder d_state (
        .bin_in  (debug_cpu_state),
        .hex_out (HEX0)
    );

endmodule