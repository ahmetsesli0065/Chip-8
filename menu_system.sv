module menu_system (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        btn_menu,
    input  logic [15:0] key_pressed,
    output logic [2:0]  game_select,
    output logic        cpu_rst_n,
    output logic        menu_mode
);

    typedef enum logic [1:0] {
        STATE_MENU,
        STATE_START,
        STATE_GAME
    } state_t;

    state_t state, next_state;
    logic [2:0] selected_game;
    logic [2:0] next_selected_game;
    logic [7:0] reset_cnt;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= STATE_MENU;
            selected_game <= 3'd0;
            reset_cnt <= 8'd0;
        end else begin
            state <= next_state;
            selected_game <= next_selected_game;
            if (state == STATE_START)
                reset_cnt <= reset_cnt + 8'd1;
            else
                reset_cnt <= 8'd0;
        end
    end

    always_comb begin
        next_state = state;
        next_selected_game = selected_game;
        cpu_rst_n = 1'b1;
        menu_mode = 1'b0;

        case (state)
            STATE_MENU: begin
                menu_mode = 1'b1;
                cpu_rst_n = 1'b0;
                if (key_pressed[1]) begin next_selected_game = 3'd0; next_state = STATE_START; end
                else if (key_pressed[2]) begin next_selected_game = 3'd1; next_state = STATE_START; end
                else if (key_pressed[3]) begin next_selected_game = 3'd2; next_state = STATE_START; end
                else if (key_pressed[4]) begin next_selected_game = 3'd3; next_state = STATE_START; end
                else if (key_pressed[5]) begin next_selected_game = 3'd4; next_state = STATE_START; end
                else if (key_pressed[6]) begin next_selected_game = 3'd5; next_state = STATE_START; end
                else if (key_pressed[7]) begin next_selected_game = 3'd6; next_state = STATE_START; end
                else if (key_pressed[8]) begin next_selected_game = 3'd7; next_state = STATE_START; end
            end
            STATE_START: begin
                cpu_rst_n = 1'b0;
                if (reset_cnt >= 8'd100)
                    next_state = STATE_GAME;
            end
            STATE_GAME: begin
                cpu_rst_n = 1'b1;
                if (btn_menu)
                    next_state = STATE_MENU;
            end
            default: next_state = STATE_MENU;
        endcase
    end

    assign game_select = selected_game;

endmodule