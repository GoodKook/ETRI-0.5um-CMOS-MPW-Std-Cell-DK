// ====================================================================
// 7. GOLDEN REFERENCE: 최초 원본 RTL (내부 200-FF 배열 사용 버전)
// ====================================================================
module orig_tetris_game_system (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        btn_up,
    input  wire        btn_down,
    input  wire        btn_left,
    input  wire        btn_right,
    output wire        v_sync,
    output wire        pixel_data,
    output wire        game_over,
    output wire [2:0]  cleared_lines,
    output wire        update_score,
    output wire        clk_o
);
    wire        game_board [0:9][0:19];
    wire [3:0]  blk_x;
    wire [4:0]  blk_y;
    wire        tetromino_shape [0:3][0:3];
    wire        tick_i;

    assign v_sync = tick_i;
    assign clk_o  = ~clk;

    orig_tetris_core_engine u_game_core (
        .clk(clk),
        .rst_n(rst_n),
        .tick_i(tick_i),
        .move_left(btn_left),
        .move_right(btn_right),
        .rotate(btn_up),
        .drop_fast(btn_down),
        .board_out(game_board),
        .current_block_x(blk_x),
        .current_block_y(blk_y),
        .tetromino_out(tetromino_shape),
        .game_over(game_over),
        .cleared_lines(cleared_lines),
        .update_score(update_score)
    );

    orig_tetris_raster_scaler u_video_render (
        .clk(clk),
        .rst_n(rst_n),
        .board(game_board),
        .current_block_x(blk_x),
        .current_block_y(blk_y),
        .tetromino(tetromino_shape),
        .v_sync(tick_i),
        .pixel_data(pixel_data)
    );
endmodule

// ====================================================================

module orig_tetris_core_engine (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        tick_i,
    input  wire        move_left,
    input  wire        move_right,
    input  wire        rotate,
    input  wire        drop_fast,
    output reg         board_out [0:9][0:19],
    output reg  [3:0]  current_block_x,
    output reg  [4:0]  current_block_y,
    output reg         tetromino_out [0:3][0:3],
    output reg         game_over,
    output reg  [2:0]  cleared_lines,
    output reg         update_score
);
    localparam S_SPAWN       = 3'b000;
    localparam S_PLAY        = 3'b001;
    localparam S_LOCK        = 3'b010;
    localparam S_CHECK_LINE  = 3'b011;
    localparam S_CLEAR_LINE  = 3'b100;
    localparam S_GAMEOVER    = 3'b101;

    reg [2:0] state;
    reg [4:0] check_row;
    reg       row_full;
    reg       temp_rot [0:3][0:3];

    reg [7:0] lfsr_reg;
    wire [2:0] rand_block_type = lfsr_reg[2:0];
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            lfsr_reg <= 8'hA5;
        else if (tick_i)
            lfsr_reg <= {lfsr_reg[6:0], lfsr_reg[3'd7] ^ lfsr_reg[3'd5] ^ lfsr_reg[3'd4] ^ lfsr_reg[3'd3]};
    end

    reg col_detected;
    task check_collision;
        input [3:0] bx;
        input [4:0] by;
        input       shape[0:3][0:3];
        integer i, j;
        begin
            col_detected = 0;
            for (i = 0; i < 4; i = i + 1) begin
                for (j = 0; j < 4; j = j + 1) begin
                    if (shape[i][j]) begin
                        if ((bx + i < 0) || (bx + i >= 10) || (by + j >= 20))
                            col_detected = 1;
                        else if ((bx + i >= 0) && (bx + i < 10) && (by + j >= 0) && (by + j < 20)) begin
                            if (board_out[bx + i][by + j])
                                col_detected = 1;
                        end
                    end
                end
            end
        end
    endtask

    reg [2:0] tick_cnt;
    integer i, j, x, y;
    always @(posedge clk or negedge rst_n) begin
        row_full = 0;
        col_detected = 0;
        for (i = 0; i < 4; i = i + 1)
            for (j = 0; j < 4; j = j + 1)
                temp_rot[j][3-i] = tetromino_out[i][j];

        if (!rst_n) begin
            state           <= S_SPAWN;
            game_over       <= 0;
            current_block_x <= 3;
            current_block_y <= 0;
            check_row       <= 0;
            cleared_lines   <= 0;
            update_score    <= 0;
            for (x = 0; x < 10; x = x + 1)
                for (y = 0; y < 20; y = y + 1)
                    board_out[x][y] <= 0;
            for (i = 0; i < 4; i = i + 1)
                for (j = 0; j < 4; j = j + 1)
                    tetromino_out[i][j] <= 0;
            tick_cnt <= 0;
        end else begin
            case (state)
                S_SPAWN: begin
                    current_block_x <= 3;
                    current_block_y <= 0;
                    cleared_lines   <= 0;
                    for (i = 0; i < 4; i = i + 1)
                        for (j = 0; j < 4; j = j + 1)
                            tetromino_out[i][j] <= 0;

                    case (rand_block_type == 7 ? lfsr_reg[5:3] : rand_block_type)
                        3'd0: begin tetromino_out[2'd0][2'd1] <= 1; tetromino_out[2'd1][2'd1] <= 1; tetromino_out[2'd2][2'd1] <= 1; tetromino_out[2'd3][2'd1] <= 1; end
                        3'd1: begin tetromino_out[2'd0][2'd0] <= 1; tetromino_out[2'd0][2'd1] <= 1; tetromino_out[2'd1][2'd1] <= 1; tetromino_out[2'd2][2'd1] <= 1; end
                        3'd2: begin tetromino_out[2'd2][2'd0] <= 1; tetromino_out[2'd0][2'd1] <= 1; tetromino_out[2'd1][2'd1] <= 1; tetromino_out[2'd2][2'd1] <= 1; end
                        3'd3: begin tetromino_out[2'd1][2'd0] <= 1; tetromino_out[2'd2][2'd0] <= 1; tetromino_out[2'd1][2'd1] <= 1; tetromino_out[2'd2][2'd1] <= 1; end
                        3'd4: begin tetromino_out[2'd1][2'd0] <= 1; tetromino_out[2'd2][2'd0] <= 1; tetromino_out[2'd0][2'd1] <= 1; tetromino_out[2'd1][2'd1] <= 1; end
                        3'd5: begin tetromino_out[2'd1][2'd0] <= 1; tetromino_out[2'd0][2'd1] <= 1; tetromino_out[2'd1][2'd1] <= 1; tetromino_out[2'd2][2'd1] <= 1; end
                        default: begin tetromino_out[2'd0][2'd0] <= 1; tetromino_out[2'd1][2'd0] <= 1; tetromino_out[2'd1][2'd1] <= 1; tetromino_out[2'd2][2'd1] <= 1; end
                    endcase

                    check_collision(4'd3, 5'd0, tetromino_out);
                    if (col_detected)
                        state <= S_GAMEOVER;
                    else
                        state <= S_PLAY;
                end

                S_PLAY: begin
                    if (tick_i && move_left) begin
                        check_collision(current_block_x - 1, current_block_y, tetromino_out);
                        if (!col_detected)
                            current_block_x <= current_block_x - 1;
                    end else if (tick_i && move_right) begin
                        check_collision(current_block_x + 1, current_block_y, tetromino_out);
                        if (!col_detected)
                            current_block_x <= current_block_x + 1;
                    end else if (tick_i && rotate) begin
                        check_collision(current_block_x, current_block_y, temp_rot);
                        if (!col_detected) begin
                            for (i = 0; i < 4; i = i + 1)
                                for (j = 0; j < 4; j = j + 1)
                                    tetromino_out[i][j] <= temp_rot[i][j];
                        end
                    end

                    if ((tick_i && drop_fast) || tick_cnt == 7) begin
                        check_collision(current_block_x, current_block_y + 1, tetromino_out);
                        if (col_detected)
                            state <= S_LOCK;
                        else
                            current_block_y <= current_block_y + 1;
                        tick_cnt <= 0;
                    end else if (tick_i)
                        tick_cnt <= tick_cnt + 1;
                end

                S_LOCK: begin
                    for (i = 0; i < 4; i = i + 1) begin
                        for (j = 0; j < 4; j = j + 1) begin
                            if (tetromino_out[i][j]) begin
                                if ((current_block_x + i >= 0) && (current_block_x + i < 10) &&
                                    (current_block_y + j >= 0) && (current_block_y + j < 20)) begin
                                    board_out[current_block_x + i][current_block_y + j] <= 1;
                                end
                            end
                        end
                    end
                    check_row <= 5'd19;
                    state     <= S_CHECK_LINE;
                end

                S_CHECK_LINE: begin
                    row_full = board_out[4'd0][check_row] && board_out[4'd1][check_row] &&
                               board_out[4'd2][check_row] && board_out[4'd3][check_row] &&
                               board_out[4'd4][check_row] && board_out[4'd5][check_row] &&
                               board_out[4'd6][check_row] && board_out[4'd7][check_row] &&
                               board_out[4'd8][check_row] && board_out[4'd9][check_row];
                    if (row_full)
                        state <= S_CLEAR_LINE;
                    else begin
                        if (check_row == 1)
                            update_score <= 1;
                        else
                            update_score <= 0;

                        if (check_row == 0)
                            state <= S_SPAWN;
                        else
                            check_row <= check_row - 1;
                    end
                end

                S_CLEAR_LINE: begin
                    cleared_lines <= cleared_lines + 1;
                    for (y = 19; y >= 0; y = y - 1) begin
                        if (y <= check_row) begin
                            for (x = 0; x < 10; x = x + 1) begin
                                if (y == 0)
                                    board_out[x][y] <= 0;
                                else
                                    board_out[x][y] <= board_out[x][y-1];
                            end
                        end
                    end
                    state <= S_CHECK_LINE;
                end

                S_GAMEOVER: begin
                    game_over <= 1;
                end

                default: state <= S_SPAWN;
            endcase
        end
    end

endmodule

// ====================================================================

module orig_tetris_raster_scaler (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        board[0:9][0:19],
    input  wire [3:0]  current_block_x,
    input  wire [4:0]  current_block_y,
    input  wire        tetromino[0:3][0:3],
    output reg         v_sync,
    output reg         pixel_data
);

    localparam H_ACTIVE   = 128;
    localparam V_ACTIVE   = 64;
    reg [7:0] h_count;
    reg [6:0] v_count;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            h_count <= 0;
            v_count <= 0;
            v_sync  <= 0;
        end else begin
            if (h_count == H_ACTIVE - 1) begin
                h_count <= 0;
                if (v_count == V_ACTIVE - 1) begin
                    v_count <= 0;
                    v_sync <= 1;
                end else begin
                    v_count <= v_count + 1;
                    v_sync <= 0;
                end
            end else begin
                h_count <= h_count + 1;
                v_sync <= 0;
            end
        end
    end

    localparam BLOCK_SIZE   = 3;
    localparam BOARD_X_OFF  = 10;
    localparam BOARD_Y_OFF  = 2;

    wire [6:0] pixel_x = h_count[6:0];
    wire [5:0] pixel_y = v_count[5:0];
    wire [3:0] grid_x = (pixel_x - BOARD_X_OFF) / BLOCK_SIZE;
    wire [4:0] grid_y = (pixel_y - BOARD_Y_OFF) / BLOCK_SIZE;
    wire [1:0] block_inner_x = grid_x - current_block_x;
    wire [1:0] block_inner_y = grid_y - current_block_y;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pixel_data <= 1'b0;
        end else begin
            if (pixel_x >= (BOARD_X_OFF - 1) && pixel_x <= (BOARD_X_OFF + 30) &&
                pixel_y >= (BOARD_Y_OFF - 1) && pixel_y <= (BOARD_Y_OFF + 60)) begin
                if (pixel_x == (BOARD_X_OFF - 1) || pixel_x == (BOARD_X_OFF + 30) ||
                    pixel_y == (BOARD_Y_OFF - 1) || pixel_y == (BOARD_Y_OFF + 60)) begin
                    pixel_data <= 1'b1;
                end else begin
                    if (board[grid_x][grid_y]) begin
                        pixel_data <= 1'b1;
                    end else if (grid_x >= current_block_x && grid_x < (current_block_x + 4) &&
                        grid_y >= current_block_y && grid_y < (current_block_y + 4)) begin
                        pixel_data <= tetromino[block_inner_x][block_inner_y];
                    end else begin
                        pixel_data <= 1'b0;
                    end
                end
            end else if (pixel_x == 42) begin
                pixel_data <= pixel_y[3'd0];
            end else begin
                pixel_data <= 1'b0;
            end
        end
    end

endmodule
