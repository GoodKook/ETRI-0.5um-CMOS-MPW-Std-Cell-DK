// ====================================================================
// 2. CORE ENGINE MODULE: Dirty-Row 최적화 + 5행 스칼라 윈도우 캐시 엔진
// ====================================================================
module tetris_core_engine (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        tick_i,
    input  wire        move_left,
    input  wire        move_right,
    input  wire        rotate,
    input  wire        drop_fast,

    // SPI RAM 컨트롤러 요청 인터페이스
    output reg         mem_req,
    output reg         mem_we,
    output reg  [4:0]  mem_row_addr,
    output reg  [9:0]  mem_wdata,
    input  wire [9:0]  mem_rdata,
    input  wire        mem_done,
    output wire        core_active,
    output reg         init_done,

    output reg  [3:0]  current_block_x,
    output reg  [4:0]  current_block_y,
    output reg  [15:0] tetromino_flat,
    output reg         game_over,
    output reg  [2:0]  cleared_lines,
    output reg         update_score
);

    localparam S_INIT_CLEAR  = 4'd0;
    localparam S_SPAWN       = 4'd1;
    localparam S_SPAWN_CHK   = 4'd2;
    localparam S_PLAY        = 4'd3;
    localparam S_FETCH_ONE   = 4'd4;
    localparam S_LOCK_WRITE  = 4'd5;
    localparam S_CHECK_READ  = 4'd6;
    localparam S_CHECK_EVAL  = 4'd7;
    localparam S_SHIFT_READ  = 4'd8;
    localparam S_SHIFT_WRITE = 4'd9;
    localparam S_GAMEOVER    = 4'd10;

    reg [3:0] state;
    assign core_active = (state != S_PLAY) && (state != S_GAMEOVER);

    // 5행 윈도우 캐시 & 상단 5행 미러 캐시 & 착지 4행 버퍼
    reg [9:0] win_buf_0, win_buf_1, win_buf_2, win_buf_3, win_buf_4;
    reg [9:0] top_row_0, top_row_1, top_row_2, top_row_3, top_row_4;
    reg [9:0] lock_row_0, lock_row_1, lock_row_2, lock_row_3;
    reg [3:0] dirty_mask;

    reg [2:0] cache_idx;
    reg       line_full_latched;

    // LFSR 무작위 블록 생성기 (tick_i 동기)
    reg  [7:0] lfsr_reg;
    wire [7:0] next_lfsr       = {lfsr_reg[6:0], lfsr_reg[3'd7] ^ lfsr_reg[3'd5] ^ lfsr_reg[3'd4] ^ lfsr_reg[3'd3]};
    wire [2:0] rand_block_type = lfsr_reg[2:0];

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            lfsr_reg <= 8'hA5;
        else if (tick_i)
            lfsr_reg <= next_lfsr;
    end

    function automatic [15:0] get_tetromino_shape;
        input [2:0] btype;
        begin
            case (btype)
                3'd0:    get_tetromino_shape = 16'b0010_0010_0010_0010; // I
                3'd1:    get_tetromino_shape = 16'b0000_0010_0010_0011; // J
                3'd2:    get_tetromino_shape = 16'b0000_0011_0010_0010; // L
                3'd3:    get_tetromino_shape = 16'b0000_0011_0011_0000; // O
                3'd4:    get_tetromino_shape = 16'b0000_0001_0011_0010; // S
                3'd5:    get_tetromino_shape = 16'b0000_0010_0011_0010; // T
                default: get_tetromino_shape = 16'b0000_0010_0011_0001; // Z
            endcase
        end
    endfunction

    function automatic [15:0] rotate_tetromino;
        input [15:0] orig;
        integer rx, ry;
        begin
            rotate_tetromino = 16'd0;
            for (rx = 0; rx < 4; rx = rx + 1)
                for (ry = 0; ry < 4; ry = ry + 1)
                    rotate_tetromino[ry*4 + (3 - rx)] = orig[rx*4 + ry];
        end
    endfunction

    wire [15:0] temp_rot_flat = rotate_tetromino(tetromino_flat);

    function automatic [9:0] get_win_row;
        input [2:0] idx;
        begin
            case (idx)
                3'd0:    get_win_row = win_buf_0;
                3'd1:    get_win_row = win_buf_1;
                3'd2:    get_win_row = win_buf_2;
                3'd3:    get_win_row = win_buf_3;
                default: get_win_row = win_buf_4;
            endcase
        end
    endfunction

    function automatic check_win_collision;
        input signed [4:0]  bx;
        input        [4:0]  by;
        input        [0:0]  y_off;
        input        [15:0] shape_flat;
        integer fi, fj;
        reg signed [5:0] gx;
        reg        [5:0] gy;
        reg        [2:0] w_idx;
        reg        [9:0] w_row;
        begin
            check_win_collision = 1'b0;
            for (fi = 0; fi < 4; fi = fi + 1) begin
                for (fj = 0; fj < 4; fj = fj + 1) begin
                    if (shape_flat[fi*4 + fj]) begin
                        gx    = bx + fi;
                        gy    = {1'b0, by} + {5'd0, y_off} + fj[5:0];
                        w_idx = {2'd0, y_off} + fj[2:0];
                        w_row = get_win_row(w_idx);
                        if ((gx < 0) || (gx >= 10) || (gy >= 20))
                            check_win_collision = 1'b1;
                        else if (w_row[gx[3:0]])
                            check_win_collision = 1'b1;
                    end
                end
            end
        end
    endfunction

    wire signed [4:0] cur_bx_signed = {current_block_x[3'd3], current_block_x};

    reg [3:0]  next_bx_comb;
    reg [15:0] next_shape_comb;
    always @(*) begin
        next_bx_comb    = current_block_x;
        next_shape_comb = tetromino_flat;
        if (tick_i && move_left) begin
            if (!check_win_collision(cur_bx_signed - 5'sd1, current_block_y, 1'b0, tetromino_flat))
                next_bx_comb = current_block_x - 4'd1;
        end else if (tick_i && move_right) begin
            if (!check_win_collision(cur_bx_signed + 5'sd1, current_block_y, 1'b0, tetromino_flat))
                next_bx_comb = current_block_x + 4'd1;
        end else if (tick_i && rotate) begin
            if (!check_win_collision(cur_bx_signed, current_block_y, 1'b0, temp_rot_flat))
                next_shape_comb = temp_rot_flat;
        end
    end

    wire signed [4:0] next_bx_signed = {next_bx_comb[3'd3], next_bx_comb};

    function automatic [9:0] merge_single_row;
        input [9:0]  base_row;
        input [3:0]  bx;
        input [15:0] shape_flat;
        input [1:0]  ry;
        reg signed [4:0] s_bx;
        begin
            s_bx = {bx[3'd3], bx};
            merge_single_row = base_row |
                ((shape_flat[0*4 + ry] && (s_bx + 5'sd0 >= 5'sd0) && (s_bx + 5'sd0 < 5'sd10)) ? (10'd1 << (bx + 4'd0)) : 10'd0) |
                ((shape_flat[1*4 + ry] && (s_bx + 5'sd1 >= 5'sd0) && (s_bx + 5'sd1 < 5'sd10)) ? (10'd1 << (bx + 4'd1)) : 10'd0) |
                ((shape_flat[2*4 + ry] && (s_bx + 5'sd2 >= 5'sd0) && (s_bx + 5'sd2 < 5'sd10)) ? (10'd1 << (bx + 4'd2)) : 10'd0) |
                ((shape_flat[3*4 + ry] && (s_bx + 5'sd3 >= 5'sd0) && (s_bx + 5'sd3 < 5'sd10)) ? (10'd1 << (bx + 4'd3)) : 10'd0);
        end
    endfunction

    wire [9:0] merged_0 = merge_single_row(win_buf_0, next_bx_comb, next_shape_comb, 2'd0);
    wire [9:0] merged_1 = merge_single_row(win_buf_1, next_bx_comb, next_shape_comb, 2'd1);
    wire [9:0] merged_2 = merge_single_row(win_buf_2, next_bx_comb, next_shape_comb, 2'd2);
    wire [9:0] merged_3 = merge_single_row(win_buf_3, next_bx_comb, next_shape_comb, 2'd3);

    wire [3:0] row_has_block = {
        (next_shape_comb[4'd3] | next_shape_comb[4'd7] | next_shape_comb[4'd11] | next_shape_comb[4'd15]),
        (next_shape_comb[4'd2] | next_shape_comb[4'd6] | next_shape_comb[4'd10] | next_shape_comb[4'd14]),
        (next_shape_comb[4'd1] | next_shape_comb[4'd5] | next_shape_comb[4'd9]  | next_shape_comb[4'd13]),
        (next_shape_comb[4'd0] | next_shape_comb[4'd4] | next_shape_comb[4'd8]  | next_shape_comb[4'd12])
    };

    wire any_line_full = (((current_block_y + 5'd0) < 5'd20) && (merged_0 == 10'h3FF)) ||
                         (((current_block_y + 5'd1) < 5'd20) && (merged_1 == 10'h3FF)) ||
                         (((current_block_y + 5'd2) < 5'd20) && (merged_2 == 10'h3FF)) ||
                         (((current_block_y + 5'd3) < 5'd20) && (merged_3 == 10'h3FF));

    reg [4:0] check_row;
    reg [4:0] shift_y;
    reg [2:0] tick_cnt;
    reg [9:0] row_buf;
    reg [4:0] lock_base_y;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state             <= S_INIT_CLEAR;
            init_done         <= 1'b0;
            game_over         <= 1'b0;
            current_block_x   <= 4'd3;
            current_block_y   <= 5'd0;
            tetromino_flat    <= 16'd0;
            check_row         <= 5'd0;
            shift_y           <= 5'd0;
            cleared_lines     <= 3'd0;
            update_score      <= 1'b0;
            tick_cnt          <= 3'd0;
            cache_idx         <= 3'd0;
            line_full_latched <= 1'b0;
            dirty_mask        <= 4'd0;
            mem_req           <= 1'b0;
            mem_we            <= 1'b0;
            mem_row_addr      <= 5'd0;
            mem_wdata         <= 10'd0;
            row_buf           <= 10'd0;
            lock_base_y       <= 5'd0;

            win_buf_0  <= 10'd0; win_buf_1  <= 10'd0; win_buf_2  <= 10'd0; win_buf_3  <= 10'd0; win_buf_4  <= 10'd0;
            top_row_0  <= 10'd0; top_row_1  <= 10'd0; top_row_2  <= 10'd0; top_row_3  <= 10'd0; top_row_4  <= 10'd0;
            lock_row_0 <= 10'd0; lock_row_1 <= 10'd0; lock_row_2 <= 10'd0; lock_row_3 <= 10'd0;
        end else begin
            mem_req      <= 1'b0;
            update_score <= 1'b0;

            case (state)
                S_INIT_CLEAR: begin
                    if (!mem_req && !mem_done) begin
                        mem_req      <= 1'b1;
                        mem_we       <= 1'b1;
                        mem_row_addr <= check_row;
                        mem_wdata    <= 10'd0;
                    end else if (mem_done) begin
                        if (check_row == 5'd19) begin
                            init_done <= 1'b1;
                            state     <= S_SPAWN;
                        end else begin
                            check_row <= check_row + 5'd1;
                        end
                    end
                end

                S_SPAWN: begin
                    current_block_x <= 4'd3;
                    current_block_y <= 5'd0;
                    cleared_lines   <= 3'd0;
                    win_buf_0       <= top_row_0;
                    win_buf_1       <= top_row_1;
                    win_buf_2       <= top_row_2;
                    win_buf_3       <= top_row_3;
                    win_buf_4       <= top_row_4;
                    tetromino_flat  <= get_tetromino_shape(rand_block_type == 3'd7 ? lfsr_reg[5:3] : rand_block_type);
                    state           <= S_SPAWN_CHK;
                end

                S_SPAWN_CHK: begin
                    if (check_win_collision(5'sd3, 5'd0, 1'b0, tetromino_flat))
                        state <= S_GAMEOVER;
                    else
                        state <= S_PLAY;
                end

                S_PLAY: begin
                    if (tick_i && move_left) begin
                        if (!check_win_collision(cur_bx_signed - 5'sd1, current_block_y, 1'b0, tetromino_flat))
                            current_block_x <= current_block_x - 4'd1;
                    end else if (tick_i && move_right) begin
                        if (!check_win_collision(cur_bx_signed + 5'sd1, current_block_y, 1'b0, tetromino_flat))
                            current_block_x <= current_block_x + 4'd1;
                    end else if (tick_i && rotate) begin
                        if (!check_win_collision(cur_bx_signed, current_block_y, 1'b0, temp_rot_flat))
                            tetromino_flat <= temp_rot_flat;
                    end
                    if ((tick_i && drop_fast) || (tick_cnt == 3'd7)) begin
                        tick_cnt <= 3'd0;
                        if (check_win_collision(next_bx_signed, current_block_y, 1'b1, next_shape_comb)) begin
                            current_block_x   <= next_bx_comb;
                            tetromino_flat    <= next_shape_comb;
                            lock_base_y       <= current_block_y;
                            lock_row_0        <= merged_0;
                            lock_row_1        <= merged_1;
                            lock_row_2        <= merged_2;
                            lock_row_3        <= merged_3;
                            dirty_mask        <= row_has_block;
                            line_full_latched <= any_line_full;
                            if (current_block_y == 5'd0) begin
                                top_row_0 <= merged_0; top_row_1 <= merged_1; top_row_2 <= merged_2; top_row_3 <= merged_3;
                            end else if (current_block_y == 5'd1) begin
                                top_row_1 <= merged_0; top_row_2 <= merged_1; top_row_3 <= merged_2; top_row_4 <= merged_3;
                            end else if (current_block_y == 5'd2) begin
                                top_row_2 <= merged_0; top_row_3 <= merged_1; top_row_4 <= merged_2;
                            end else if (current_block_y == 5'd3) begin
                                top_row_3 <= merged_0; top_row_4 <= merged_1;
                            end else if (current_block_y == 5'd4) begin
                                top_row_4 <= merged_0;
                            end
                            cache_idx <= 3'd0;
                            state     <= S_LOCK_WRITE;
                        end else begin
                            current_block_x <= next_bx_comb;
                            current_block_y <= current_block_y + 5'd1;
                            win_buf_0       <= win_buf_1;
                            win_buf_1       <= win_buf_2;
                            win_buf_2       <= win_buf_3;
                            win_buf_3       <= win_buf_4;
                            win_buf_4       <= 10'd0;
                            state           <= S_FETCH_ONE;
                        end
                    end else if (tick_i) begin
                        tick_cnt <= tick_cnt + 3'd1;
                    end
                end

                S_FETCH_ONE: begin
                    if ((current_block_y + 5'd4) < 5'd20) begin
                        if (!mem_req && !mem_done) begin
                            mem_req      <= 1'b1;
                            mem_we       <= 1'b0;
                            mem_row_addr <= current_block_y + 5'd4;
                        end else if (mem_done) begin
                            win_buf_4 <= mem_rdata;
                            state     <= S_PLAY;
                        end
                    end else begin
                        win_buf_4 <= 10'd0;
                        state     <= S_PLAY;
                    end
                end

                S_LOCK_WRITE: begin
                    if (((lock_base_y + {2'd0, cache_idx}) < 5'd20) && dirty_mask[cache_idx[1:0]]) begin
                        if (!mem_req && !mem_done) begin
                            mem_req      <= 1'b1;
                            mem_we       <= 1'b1;
                            mem_row_addr <= lock_base_y + {2'd0, cache_idx};
                            case (cache_idx[1:0])
                                2'd0:    mem_wdata <= lock_row_0;
                                2'd1:    mem_wdata <= lock_row_1;
                                2'd2:    mem_wdata <= lock_row_2;
                                default: mem_wdata <= lock_row_3;
                            endcase
                        end else if (mem_done) begin
                            if (cache_idx == 3'd3) begin
                                if (!line_full_latched) begin
                                    update_score <= 1'b1;
                                    state        <= S_SPAWN;
                                end else begin
                                    check_row <= 5'd19;
                                    state     <= S_CHECK_READ;
                                end
                            end else begin
                                cache_idx <= cache_idx + 3'd1;
                            end
                        end
                    end else begin
                        if (cache_idx == 3'd3) begin
                            if (!line_full_latched) begin
                                update_score <= 1'b1;
                                state        <= S_SPAWN;
                            end else begin
                                check_row <= 5'd19;
                                state     <= S_CHECK_READ;
                            end
                        end else begin
                            cache_idx <= cache_idx + 3'd1;
                        end
                    end
                end

                S_CHECK_READ: begin
                    if (!mem_req && !mem_done) begin
                        mem_req      <= 1'b1;
                        mem_we       <= 1'b0;
                        mem_row_addr <= check_row;
                    end else if (mem_done) begin
                        row_buf <= mem_rdata;
                        case (check_row)
                            5'd0: top_row_0 <= mem_rdata;
                            5'd1: top_row_1 <= mem_rdata;
                            5'd2: top_row_2 <= mem_rdata;
                            5'd3: top_row_3 <= mem_rdata;
                            5'd4: top_row_4 <= mem_rdata;
                            default: ;
                        endcase
                        state <= S_CHECK_EVAL;
                    end
                end

                S_CHECK_EVAL: begin
                    if (row_buf == 10'h3FF) begin
                        cleared_lines <= cleared_lines + 3'd1;
                        shift_y       <= check_row;
                        state         <= S_SHIFT_READ;
                    end else begin
                        if (check_row == 5'd1)
                            update_score <= 1'b1;
                        if (check_row == 5'd0)
                            state <= S_SPAWN;
                        else begin
                            check_row <= check_row - 5'd1;
                            state     <= S_CHECK_READ;
                        end
                    end
                end

                S_SHIFT_READ: begin
                    if (shift_y == 5'd0) begin
                        row_buf <= 10'd0;
                        state   <= S_SHIFT_WRITE;
                    end else begin
                        if (!mem_req && !mem_done) begin
                            mem_req      <= 1'b1;
                            mem_we       <= 1'b0;
                            mem_row_addr <= shift_y - 5'd1;
                        end else if (mem_done) begin
                            row_buf <= mem_rdata;
                            state   <= S_SHIFT_WRITE;
                        end
                    end
                end

                S_SHIFT_WRITE: begin
                    if (!mem_req && !mem_done) begin
                        mem_req      <= 1'b1;
                        mem_we       <= 1'b1;
                        mem_row_addr <= shift_y;
                        mem_wdata    <= row_buf;
                    end else if (mem_done) begin
                        case (shift_y)
                            5'd0: top_row_0 <= row_buf;
                            5'd1: top_row_1 <= row_buf;
                            5'd2: top_row_2 <= row_buf;
                            5'd3: top_row_3 <= row_buf;
                            5'd4: top_row_4 <= row_buf;
                            default: ;
                        endcase
                        if (shift_y == 5'd0)
                            state <= S_CHECK_READ;
                        else begin
                            shift_y <= shift_y - 5'd1;
                            state   <= S_SHIFT_READ;
                        end
                    end
                end

                S_GAMEOVER: begin
                    game_over <= 1'b1;
                end

                default: state <= S_INIT_CLEAR;
            endcase
        end
    end

endmodule
