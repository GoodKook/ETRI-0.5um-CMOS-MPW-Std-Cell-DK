// ====================================================================
// 2. CORE ENGINE MODULE: 원자적 착지 적재 및 블록 변형 차단 (80 DFF)
// ====================================================================
module tetris_core_engine (
    input  wire               clk,
    input  wire               rst_n,
    input  wire               tick_i,
    input  wire               move_left,
    input  wire               move_right,
    input  wire               rotate,
    input  wire               drop_fast,

    output reg                mem_req,
    output reg                mem_we,
    output reg         [4:0]  mem_row_addr,
    output wire        [9:0]  mem_wdata,
    input  wire        [9:0]  mem_rdata,
    input  wire               mem_done,

    output reg  signed [4:0]  current_block_x,
    output reg         [4:0]  current_block_y,
    output reg         [15:0] tetromino_flat,
    output reg                game_over,
    output reg         [2:0]  cleared_lines,
    output reg                update_score
);

    localparam S_INIT_CLEAR  = 4'd0;
    localparam S_SPAWN       = 4'd1;
    localparam S_COL_START   = 4'd2;
    localparam S_COL_WAIT    = 4'd3;
    localparam S_PLAY        = 4'd4;
    localparam S_LOCK_READ   = 4'd5;
    localparam S_LOCK_WAIT_R = 4'd6;
    localparam S_LOCK_WRITE  = 4'd7;
    localparam S_LOCK_WAIT_W = 4'd8;
    localparam S_CHECK_READ  = 4'd9;
    localparam S_CHECK_EVAL  = 4'd10;
    localparam S_SHIFT_READ  = 4'd11;
    localparam S_SHIFT_WRITE = 4'd12;
    localparam S_GAMEOVER    = 4'd13;

    localparam DIR_NONE = 2'd0;
    localparam DIR_LEFT = 2'd1;
    localparam DIR_RGHT = 2'd2;
    localparam DIR_DOWN = 2'd3;

    reg [3:0] state;
    reg [3:0] next_state_after_col;
    reg [1:0] move_dir;
    reg       is_rot_check;

    // --- LFSR 무작위 블록 생성기 ---
    reg [7:0] lfsr_reg;
    wire [2:0] raw_rand   = lfsr_reg[2:0];
    wire [2:0] block_type = (raw_rand == 3'd7) ? lfsr_reg[5:3] : raw_rand;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            lfsr_reg <= 8'hA5;
        else
            lfsr_reg <= {lfsr_reg[6:0], lfsr_reg[7] ^ lfsr_reg[5] ^ lfsr_reg[4] ^ lfsr_reg[3]};
    end

    // --- 7종 표준 테트로미노 16-bit 상수 패턴 ---
    reg [15:0] spawn_pattern;
    always @(*) begin
        case (block_type)
            3'd0:    spawn_pattern = 16'b0010_0010_0010_0010; // I
            3'd1:    spawn_pattern = 16'b0000_0010_0010_0011; // J
            3'd2:    spawn_pattern = 16'b0000_0011_0010_0010; // L
            3'd3:    spawn_pattern = 16'b0000_0110_0110_0000; // O
            3'd4:    spawn_pattern = 16'b0000_0001_0011_0010; // S
            3'd5:    spawn_pattern = 16'b0000_0010_0011_0010; // T
            default: spawn_pattern = 16'b0000_0010_0011_0001; // Z
        endcase
    end

    // --- 정확한 90도 시계방향 회전 배선 ---
    wire [15:0] rotated_raw = {
        tetromino_flat[12], tetromino_flat[8],  tetromino_flat[4],  tetromino_flat[0],
        tetromino_flat[13], tetromino_flat[9],  tetromino_flat[5],  tetromino_flat[1],
        tetromino_flat[14], tetromino_flat[10], tetromino_flat[6],  tetromino_flat[2],
        tetromino_flat[15], tetromino_flat[11], tetromino_flat[7],  tetromino_flat[3]
    };

    wire [15:0] rotated_flat      = (tetromino_flat == 16'b0000_0110_0110_0000) ? tetromino_flat : rotated_raw;
    wire [15:0] active_shape_flat = is_rot_check ? rotated_flat : tetromino_flat;

    wire signed [4:0] test_x = (move_dir == DIR_LEFT) ? (current_block_x - 5'sd1) :
                               (move_dir == DIR_RGHT) ? (current_block_x + 5'sd1) : current_block_x;
    wire signed [5:0] test_y = (move_dir == DIR_DOWN) ? ({1'b0, current_block_y} + 6'sd1) : {1'b0, current_block_y};

    reg [1:0] sub_idx;
    reg       col_detected;
    reg [4:0] check_row;
    reg [4:0] shift_y;
    reg [2:0] tick_cnt;
    reg [9:0] row_buf;

    wire [3:0] active_row_bits = {
        active_shape_flat[{2'd3, sub_idx}],
        active_shape_flat[{2'd2, sub_idx}],
        active_shape_flat[{2'd1, sub_idx}],
        active_shape_flat[{2'd0, sub_idx}]
    };

    wire [3:0] cur_row_bits = {
        tetromino_flat[{2'd3, sub_idx}],
        tetromino_flat[{2'd2, sub_idx}],
        tetromino_flat[{2'd1, sub_idx}],
        tetromino_flat[{2'd0, sub_idx}]
    };

    // --- 14-bit 배럴 시프트 정렬 충돌 판정 ---
    wire signed [5:0] by_pos      = test_y + {4'd0, sub_idx};
    wire signed [4:0] shift_amt_s = test_x + 5'sd2;
    wire        [3:0] shift_amt   = (shift_amt_s < 5'sd0)  ? 4'd0  :
                                    (shift_amt_s > 5'sd12) ? 4'd12 : shift_amt_s[3:0];

    wire [15:0] shifted_test  = {12'd0, active_row_bits} << shift_amt;
    wire        wall_hit      = ((|active_row_bits) && (shift_amt_s < 5'sd0)) ||
                                (|shifted_test[1:0]) || (|shifted_test[15:12]);
    wire        floor_hit     = (|active_row_bits) && (by_pos >= 6'sd20);
    wire        board_hit     = (by_pos >= 6'sd0) && (by_pos < 6'sd20) && mem_done &&
                                (|(mem_rdata & shifted_test[11:2]));

    wire        row_collision = wall_hit || floor_hit || board_hit;

    // --- 블록 고정(Lock) 병합 데이터 ---
    wire signed [4:0] lock_shift_s = current_block_x + 5'sd2;
    wire        [3:0] lock_shift   = (lock_shift_s < 5'sd0)  ? 4'd0  :
                                     (lock_shift_s > 5'sd12) ? 4'd12 : lock_shift_s[3:0];
    wire [15:0] shifted_lock = {12'd0, cur_row_bits} << lock_shift;

    assign mem_wdata = (state == S_INIT_CLEAR) ? 10'd0 :
                       ((state == S_LOCK_WRITE) || (state == S_LOCK_WAIT_W)) ? (row_buf | shifted_lock[11:2]) : row_buf;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state                <= S_INIT_CLEAR;
            next_state_after_col <= S_PLAY;
            move_dir             <= DIR_NONE;
            is_rot_check         <= 1'b0;
            game_over            <= 1'b0;
            current_block_x      <= 5'sd3;
            current_block_y      <= 5'd0;
            tetromino_flat       <= 16'd0;
            check_row            <= 5'd0;
            shift_y              <= 5'd0;
            cleared_lines        <= 3'd0;
            update_score         <= 1'b0;
            tick_cnt             <= 3'd0;
            sub_idx              <= 2'd0;
            col_detected         <= 1'b0;
            mem_req              <= 1'b0;
            mem_we               <= 1'b0;
            mem_row_addr         <= 5'd0;
            row_buf              <= 10'd0;
        end else begin
            update_score <= 1'b0;

            case (state)
                S_INIT_CLEAR: begin
                    mem_req      <= 1'b1;
                    mem_we       <= 1'b1;
                    mem_row_addr <= check_row;
                    if (mem_done) begin
                        mem_req <= 1'b0;
                        if (check_row == 5'd19) begin
                            state <= S_SPAWN;
                        end else begin
                            check_row <= check_row + 5'd1;
                        end
                    end
                end

                S_SPAWN: begin
                    current_block_x      <= 5'sd3;
                    current_block_y      <= 5'd0;
                    cleared_lines        <= 3'd0;
                    tetromino_flat       <= spawn_pattern;
                    move_dir             <= DIR_NONE;
                    is_rot_check         <= 1'b0;
                    sub_idx              <= 2'd0;
                    col_detected         <= 1'b0;
                    next_state_after_col <= S_SPAWN;
                    state                <= S_COL_START;
                end

                S_COL_START: begin
                    if ((by_pos >= 6'sd0) && (by_pos < 6'sd20)) begin
                        mem_req      <= 1'b1;
                        mem_we       <= 1'b0;
                        mem_row_addr <= by_pos[4:0];
                        state        <= S_COL_WAIT;
                    end else begin
                        state <= S_COL_WAIT;
                    end
                end

                S_COL_WAIT: begin
                    if (mem_done || (by_pos < 6'sd0) || (by_pos >= 6'sd20)) begin
                        mem_req <= 1'b0;
                        if (row_collision)
                            col_detected <= 1'b1;

                        if (sub_idx == 2'd3) begin
                            is_rot_check <= 1'b0;
                            move_dir     <= DIR_NONE;
                            if (next_state_after_col == S_SPAWN) begin
                                state <= (col_detected || row_collision) ? S_GAMEOVER : S_PLAY;
                            end else if (next_state_after_col == S_PLAY) begin
                                if (!(col_detected || row_collision)) begin
                                    current_block_x <= test_x;
                                    if (is_rot_check)
                                        tetromino_flat <= rotated_flat;
                                end
                                state <= S_PLAY;
                            end else if (next_state_after_col == S_LOCK_READ) begin
                                if (col_detected || row_collision) begin
                                    sub_idx <= 2'd0;
                                    state   <= S_LOCK_READ;
                                end else begin
                                    current_block_y <= test_y[4:0];
                                    state           <= S_PLAY;
                                end
                            end
                        end else begin
                            sub_idx <= sub_idx + 2'd1;
                            state   <= S_COL_START;
                        end
                    end
                end

                S_PLAY: begin
                    is_rot_check <= 1'b0;
                    move_dir     <= DIR_NONE;
                    if (tick_i && (tick_cnt != 3'd7))
                        tick_cnt <= tick_cnt + 3'd1;
                    if (tick_i && move_left) begin
                        move_dir             <= DIR_LEFT;
                        sub_idx              <= 2'd0;
                        col_detected         <= 1'b0;
                        next_state_after_col <= S_PLAY;
                        state                <= S_COL_START;
                    end else if (tick_i && move_right) begin
                        move_dir             <= DIR_RGHT;
                        sub_idx              <= 2'd0;
                        col_detected         <= 1'b0;
                        next_state_after_col <= S_PLAY;
                        state                <= S_COL_START;
                    end else if (tick_i && rotate) begin
                        is_rot_check         <= 1'b1;
                        sub_idx              <= 2'd0;
                        col_detected         <= 1'b0;
                        next_state_after_col <= S_PLAY;
                        state                <= S_COL_START;
                    end else if ((tick_i && drop_fast) || (tick_cnt == 3'd7)) begin
                        move_dir             <= DIR_DOWN;
                        sub_idx              <= 2'd0;
                        col_detected         <= 1'b0;
                        tick_cnt             <= 3'd0;
                        next_state_after_col <= S_LOCK_READ;
                        state                <= S_COL_START;
                    end
                end

                S_LOCK_READ: begin
                    if ((current_block_y + {3'd0, sub_idx}) < 5'd20 && (|cur_row_bits)) begin
                        mem_req      <= 1'b1;
                        mem_we       <= 1'b0;
                        mem_row_addr <= current_block_y + {3'd0, sub_idx};
                        state        <= S_LOCK_WAIT_R;
                    end else begin
                        mem_req <= 1'b0;
                        if (sub_idx == 2'd3) begin
                            check_row <= 5'd19;
                            state     <= S_CHECK_READ;
                        end else begin
                            sub_idx <= sub_idx + 2'd1;
                        end
                    end
                end

                S_LOCK_WAIT_R: begin
                    if (mem_done) begin
                        // [핵심 수정] mem_req를 1로 유지한 채 즉시 S_LOCK_WRITE로 진입하여 원자적 RMW 보장
                        row_buf      <= mem_rdata;
                        mem_we       <= 1'b1;
                        mem_row_addr <= current_block_y + {3'd0, sub_idx};
                        state        <= S_LOCK_WRITE;
                    end
                end

                S_LOCK_WRITE: begin
                    mem_req      <= 1'b1;
                    mem_we       <= 1'b1;
                    mem_row_addr <= current_block_y + {3'd0, sub_idx};
                    state        <= S_LOCK_WAIT_W;
                end

                S_LOCK_WAIT_W: begin
                    if (mem_done) begin
                        mem_req <= 1'b0;
                        if (sub_idx == 2'd3) begin
                            check_row <= 5'd19;
                            state     <= S_CHECK_READ;
                        end else begin
                            sub_idx <= sub_idx + 2'd1;
                            state   <= S_LOCK_READ;
                        end
                    end
                end

                S_CHECK_READ: begin
                    mem_req      <= 1'b1;
                    mem_we       <= 1'b0;
                    mem_row_addr <= check_row;
                    if (mem_done) begin
                        mem_req <= 1'b0;
                        row_buf <= mem_rdata;
                        state   <= S_CHECK_EVAL;
                        end
                end

                S_CHECK_EVAL: begin
                    if (row_buf == 10'h3FF) begin
                        cleared_lines <= cleared_lines + 3'd1;
                        shift_y       <= check_row;
                        state         <= S_SHIFT_READ;
                    end else begin
                        if (check_row == 5'd0) begin
                            update_score <= (cleared_lines > 3'd0);
                            state        <= S_SPAWN;
                        end else begin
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
                        mem_req      <= 1'b1;
                        mem_we       <= 1'b0;
                        mem_row_addr <= shift_y - 5'd1;
                        if (mem_done) begin
                            mem_req <= 1'b0;
                            row_buf <= mem_rdata;
                            state   <= S_SHIFT_WRITE;
                        end
                    end
                end

                S_SHIFT_WRITE: begin
                    mem_req      <= 1'b1;
                    mem_we       <= 1'b1;
                    mem_row_addr <= shift_y;
                    if (mem_done) begin
                        mem_req <= 1'b0;
                        if (shift_y == 5'd0) begin
                            state <= S_CHECK_READ;
                        end else begin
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

