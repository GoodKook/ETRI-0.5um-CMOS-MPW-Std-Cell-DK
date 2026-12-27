// ====================================================================
// 2. CORE ENGINE MODULE: SPI RAM 기반 테트리스 코어 엔진 (최종 패치판)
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

    output reg  [3:0]  current_block_x,
    output reg  [4:0]  current_block_y,
    output wire [15:0] tetromino_flat,
    output reg         game_over,
    output reg  [2:0]  cleared_lines,
    output reg         update_score
);

    localparam S_INIT_CLEAR  = 4'd0;
    localparam S_SPAWN       = 4'd1;
    localparam S_COL_START   = 4'd2;
    localparam S_COL_WAIT    = 4'd3;
    localparam S_PLAY        = 4'd4;
    localparam S_LOCK_READ   = 4'd5;
    localparam S_LOCK_WRITE  = 4'd6;
    localparam S_CHECK_READ  = 4'd7;
    localparam S_CHECK_EVAL  = 4'd8;
    localparam S_SHIFT_READ  = 4'd9;
    localparam S_SHIFT_WRITE = 4'd10;
    localparam S_GAMEOVER    = 4'd11;

    reg [3:0] state;
    reg [3:0] next_state_after_col;

    assign core_active = (state != S_PLAY) && (state != S_GAMEOVER);

    reg tetromino [0:3][0:3];
    assign tetromino_flat = {
        tetromino[2'd3][2'd3], tetromino[2'd3][2'd2], tetromino[2'd3][2'd1], tetromino[2'd3][2'd0],
        tetromino[2'd2][2'd3], tetromino[2'd2][2'd2], tetromino[2'd2][2'd1], tetromino[2'd2][2'd0],
        tetromino[2'd1][2'd3], tetromino[2'd1][2'd2], tetromino[2'd1][2'd1], tetromino[2'd1][2'd0],
        tetromino[2'd0][2'd3], tetromino[2'd0][2'd2], tetromino[2'd0][2'd1], tetromino[2'd0][2'd0]
    };

    // --- LFSR 무작위 블록 생성기 ---
    reg [7:0] lfsr_reg;
    wire [2:0] rand_block_type = lfsr_reg[2:0];
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            lfsr_reg <= 8'hA5;
        else
            lfsr_reg <= {lfsr_reg[6:0], lfsr_reg[3'd7] ^ lfsr_reg[3'd5] ^ lfsr_reg[3'd4] ^ lfsr_reg[3'd3]};
    end

    reg signed [4:0] test_x;
    reg signed [5:0] test_y;
    reg              test_shape [0:3][0:3];
    reg [1:0]        sub_idx;
    reg              col_detected;
    reg              pending_drop;

    reg [4:0] check_row;
    reg [4:0] shift_y;
    reg [2:0] tick_cnt;
    reg [9:0] row_buf;

    // 90도 회전 조합 로직
    reg temp_rot [0:3][0:3];
    integer r_i, r_j;
    always @(*) begin
        for (r_i = 0; r_i < 4; r_i = r_i + 1)
            for (r_j = 0; r_j < 4; r_j = r_j + 1)
                temp_rot[r_j][3 - r_i] = tetromino[r_i][r_j];
    end

    // 행 단위 충돌 체크 조합 로직
    reg row_collision;
    integer cx;
    reg signed [5:0] bx_pos, by_pos;
    /* verilator lint_off LATCH */
    always @(*) begin
        row_collision = 1'b0;
        by_pos = test_y + {4'd0, sub_idx};
        for (cx = 0; cx < 4; cx = cx + 1) begin
            if (test_shape[cx][sub_idx]) begin
                bx_pos = test_x + cx;
                if ((bx_pos < 0) || (bx_pos >= 10) || (by_pos >= 20)) begin
                    row_collision = 1'b1;
                end else if (by_pos >= 0) begin
                    if (mem_rdata[bx_pos[3:0]])
                        row_collision = 1'b1;
                end
            end
        end
    end
    /* verilator lint_on LATCH */

    integer i, j;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state                <= S_INIT_CLEAR;
            next_state_after_col <= S_SPAWN;
            game_over            <= 1'b0;
            current_block_x      <= 4'd3;
            current_block_y      <= 5'd0;
            check_row            <= 5'd0;
            shift_y              <= 5'd0;
            cleared_lines        <= 3'd0;
            update_score         <= 1'b0;
            tick_cnt             <= 3'd0;
            sub_idx              <= 2'd0;
            col_detected         <= 1'b0;
            pending_drop         <= 1'b0;
            mem_req              <= 1'b0;
            mem_we               <= 1'b0;
            mem_row_addr         <= 5'd0;
            mem_wdata            <= 10'd0;
            row_buf              <= 10'd0;
            test_x               <= 5'sd3;
            test_y               <= 6'sd0;

            for (i = 0; i < 4; i = i + 1) begin
                for (j = 0; j < 4; j = j + 1) begin
                    tetromino[i][j]  <= 1'b0;
                    test_shape[i][j] <= 1'b0;
                end
            end
        end else begin
            mem_req      <= 1'b0;
            update_score <= 1'b0;

            case (state)
                // 0. 리셋 후 SPI RAM 0~19행 초기화
                S_INIT_CLEAR: begin
                    if (!mem_req && !mem_done) begin
                        mem_req      <= 1'b1;
                        mem_we       <= 1'b1;
                        mem_row_addr <= check_row;
                        mem_wdata    <= 10'd0;
                    end else if (mem_done) begin
                        if (check_row == 5'd19) begin
                            state <= S_SPAWN;
                        end else begin
                            check_row <= check_row + 5'd1;
                        end
                    end
                end

                // 1. 새 블록 생성 및 스폰
                S_SPAWN: begin
                    current_block_x <= 4'd3;
                    current_block_y <= 5'd0;
                    cleared_lines   <= 3'd0;
                    pending_drop    <= 1'b0;

                    for (i = 0; i < 4; i = i + 1) begin
                        for (j = 0; j < 4; j = j + 1) begin
                            tetromino[i][j]  <= 1'b0;
                            test_shape[i][j] <= 1'b0;
                        end
                    end

                    case (rand_block_type == 3'd7 ? lfsr_reg[5:3] : rand_block_type)
                        3'd0: begin // I
                            tetromino[2'd0][2'd1] <= 1; tetromino[2'd1][2'd1] <= 1; tetromino[2'd2][2'd1] <= 1; tetromino[2'd3][2'd1] <= 1;
                            test_shape[2'd0][2'd1] <= 1; test_shape[2'd1][2'd1] <= 1; test_shape[2'd2][2'd1] <= 1; test_shape[2'd3][2'd1] <= 1;
                        end
                        3'd1: begin // J
                            tetromino[2'd0][2'd0] <= 1; tetromino[2'd0][2'd1] <= 1; tetromino[2'd1][2'd1] <= 1; tetromino[2'd2][2'd1] <= 1;
                            test_shape[2'd0][2'd0] <= 1; test_shape[2'd0][2'd1] <= 1; test_shape[2'd1][2'd1] <= 1; test_shape[2'd2][2'd1] <= 1;
                        end
                        3'd2: begin // L
                            tetromino[2'd2][2'd0] <= 1; tetromino[2'd0][2'd1] <= 1; tetromino[2'd1][2'd1] <= 1; tetromino[2'd2][2'd1] <= 1;
                            test_shape[2'd2][2'd0] <= 1; test_shape[2'd0][2'd1] <= 1; test_shape[2'd1][2'd1] <= 1; test_shape[2'd2][2'd1] <= 1;
                        end
                        3'd3: begin // O
                            tetromino[2'd1][2'd0] <= 1; tetromino[2'd2][2'd0] <= 1; tetromino[2'd1][2'd1] <= 1; tetromino[2'd2][2'd1] <= 1;
                            test_shape[2'd1][2'd0] <= 1; test_shape[2'd2][2'd0] <= 1; test_shape[2'd1][2'd1] <= 1; test_shape[2'd2][2'd1] <= 1;
                        end
                        3'd4: begin // S
                            tetromino[2'd1][2'd0] <= 1; tetromino[2'd2][2'd0] <= 1; tetromino[2'd0][2'd1] <= 1; tetromino[2'd1][2'd1] <= 1;
                            test_shape[2'd1][2'd0] <= 1; test_shape[2'd2][2'd0] <= 1; test_shape[2'd0][2'd1] <= 1; test_shape[2'd1][2'd1] <= 1;
                        end
                        3'd5: begin // T
                            tetromino[2'd1][2'd0] <= 1; tetromino[2'd0][2'd1] <= 1; tetromino[2'd1][2'd1] <= 1; tetromino[2'd2][2'd1] <= 1;
                            test_shape[2'd1][2'd0] <= 1; test_shape[2'd0][2'd1] <= 1; test_shape[2'd1][2'd1] <= 1; test_shape[2'd2][2'd1] <= 1;
                        end
                        default: begin // Z
                            tetromino[2'd0][2'd0] <= 1; tetromino[2'd1][2'd0] <= 1; tetromino[2'd1][2'd1] <= 1; tetromino[2'd2][2'd1] <= 1;
                            test_shape[2'd0][2'd0] <= 1; test_shape[2'd1][2'd0] <= 1; test_shape[2'd1][2'd1] <= 1; test_shape[2'd2][2'd1] <= 1;
                        end
                    endcase

                    test_x               <= 5'sd3;
                    test_y               <= 6'sd0;
                    sub_idx              <= 2'd0;
                    col_detected         <= 1'b0;
                    next_state_after_col <= S_SPAWN;
                    state                <= S_COL_START;
                end

                // 2-1. 충돌 검사 행 읽기 요청
                S_COL_START: begin
                    if ((test_y + {4'd0, sub_idx}) >= 0 && (test_y + {4'd0, sub_idx}) < 20) begin
                        mem_req      <= 1'b1;
                        mem_we       <= 1'b0;
                        mem_row_addr <= test_y[4:0] + {3'd0, sub_idx};
                        state        <= S_COL_WAIT;
                    end else begin
                        if (row_collision)
                            col_detected <= 1'b1;
                        if (sub_idx == 2'd3)
                            state <= S_COL_WAIT;
                        else
                            sub_idx <= sub_idx + 2'd1;
                    end
                end

                // 2-2. 충돌 검사 결과 판정 및 후속 전이
                S_COL_WAIT: begin
                    if (mem_done || (test_y + {4'd0, sub_idx}) < 0 || (test_y + {4'd0, sub_idx}) >= 20) begin
                        if (row_collision)
                            col_detected <= 1'b1;
                        if (sub_idx == 2'd3) begin
                            if (next_state_after_col == S_SPAWN) begin
                                state <= (col_detected || row_collision) ? S_GAMEOVER : S_PLAY;
                            end else if (next_state_after_col == S_PLAY) begin
                                if (!(col_detected || row_collision)) begin
                                    current_block_x <= test_x[3:0];
                                    for (i = 0; i < 4; i = i + 1)
                                        for (j = 0; j < 4; j = j + 1)
                                            tetromino[i][j] <= test_shape[i][j];
                                end
                                if (pending_drop) begin
                                    pending_drop         <= 1'b0;
                                    test_x               <= (!(col_detected || row_collision)) ? test_x : {1'b0, current_block_x};
                                    test_y               <= {1'b0, current_block_y} + 6'sd1;
                                    for (i = 0; i < 4; i = i + 1)
                                        for (j = 0; j < 4; j = j + 1)
                                            test_shape[i][j] <= (!(col_detected || row_collision)) ? test_shape[i][j] : tetromino[i][j];
                                    sub_idx              <= 2'd0;
                                    col_detected         <= 1'b0;
                                    next_state_after_col <= S_LOCK_READ;
                                    state                <= S_COL_START;
                                end else begin
                                    state <= S_PLAY;
                                end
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

                // 3. 플레이어 조작 및 하강 처리
                S_PLAY: begin
                    if (tick_i && (move_left || move_right || rotate)) begin
                        if (move_left) begin
                            test_x <= {1'b0, current_block_x} - 5'sd1;
                            test_y <= {1'b0, current_block_y};
                            for (i = 0; i < 4; i = i + 1)
                                for (j = 0; j < 4; j = j + 1)
                                    test_shape[i][j] <= tetromino[i][j];
                        end else if (move_right) begin
                            test_x <= {1'b0, current_block_x} + 5'sd1;
                            test_y <= {1'b0, current_block_y};
                            for (i = 0; i < 4; i = i + 1)
                                for (j = 0; j < 4; j = j + 1)
                                    test_shape[i][j] <= tetromino[i][j];
                        end else begin
                            test_x <= {1'b0, current_block_x};
                            test_y <= {1'b0, current_block_y};
                            for (i = 0; i < 4; i = i + 1)
                                for (j = 0; j < 4; j = j + 1)
                                    test_shape[i][j] <= temp_rot[i][j];
                        end
                        if ((tick_i && drop_fast) || (tick_cnt == 3'd7)) begin
                            pending_drop <= 1'b1;
                            tick_cnt     <= 3'd0;
                        end else begin
                            pending_drop <= 1'b0;
                            tick_cnt     <= tick_cnt + 3'd1;
                        end
                        sub_idx              <= 2'd0;
                        col_detected         <= 1'b0;
                        next_state_after_col <= S_PLAY;
                        state                <= S_COL_START;
                    end else if ((tick_i && drop_fast) || (tick_cnt == 3'd7)) begin
                        pending_drop         <= 1'b0;
                        test_x               <= {1'b0, current_block_x};
                        test_y               <= {1'b0, current_block_y} + 6'sd1;
                        for (i = 0; i < 4; i = i + 1)
                            for (j = 0; j < 4; j = j + 1)
                                test_shape[i][j] <= tetromino[i][j];
                        sub_idx              <= 2'd0;
                        col_detected         <= 1'b0;
                        tick_cnt             <= 3'd0;
                        next_state_after_col <= S_LOCK_READ;
                        state                <= S_COL_START;
                    end else if (tick_i) begin
                        tick_cnt <= tick_cnt + 3'd1;
                    end
                end

                // 4-1. 블록 고정: 기존 보드 행 읽기
                S_LOCK_READ: begin
                    if ((current_block_y + {3'd0, sub_idx}) < 5'd20) begin
                        if (!mem_req && !mem_done) begin
                            mem_req      <= 1'b1;
                            mem_we       <= 1'b0;
                            mem_row_addr <= current_block_y + {3'd0, sub_idx};
                        end else if (mem_done) begin
                            row_buf <= mem_rdata;
                            state   <= S_LOCK_WRITE;
                        end
                    end else begin
                        if (sub_idx == 2'd3) begin
                            check_row <= 5'd19;
                            state     <= S_CHECK_READ;
                        end else begin
                            sub_idx <= sub_idx + 2'd1;
                        end
                    end
                end

                // 4-2. 블록 고정: 4개 열(0~3) 비트 OR 병합 후 쓰기
                S_LOCK_WRITE: begin
                    if (!mem_req && !mem_done) begin
                        mem_req      <= 1'b1;
                        mem_we       <= 1'b1;
                        mem_row_addr <= current_block_y + {3'd0, sub_idx};
                        mem_wdata    <= row_buf |
                                        ((tetromino[2'd0][sub_idx] && (current_block_x + 4'd0 < 4'd10)) ? (10'd1 << (current_block_x + 4'd0)) : 10'd0) |
                                        ((tetromino[2'd1][sub_idx] && (current_block_x + 4'd1 < 4'd10)) ? (10'd1 << (current_block_x + 4'd1)) : 10'd0) |
                                        ((tetromino[2'd2][sub_idx] && (current_block_x + 4'd2 < 4'd10)) ? (10'd1 << (current_block_x + 4'd2)) : 10'd0) |
                                        ((tetromino[2'd3][sub_idx] && (current_block_x + 4'd3 < 4'd10)) ? (10'd1 << (current_block_x + 4'd3)) : 10'd0);
                    end else if (mem_done) begin
                        if (sub_idx == 2'd3) begin
                            check_row <= 5'd19;
                            state     <= S_CHECK_READ;
                        end else begin
                            sub_idx <= sub_idx + 2'd1;
                            state   <= S_LOCK_READ;
                        end
                    end
                end

                // 5-1. 라인 검사: 행 읽기
                S_CHECK_READ: begin
                    if (!mem_req && !mem_done) begin
                        mem_req      <= 1'b1;
                        mem_we       <= 1'b0;
                        mem_row_addr <= check_row;
                    end else if (mem_done) begin
                        row_buf <= mem_rdata;
                        state   <= S_CHECK_EVAL;
                    end
                end

                // 5-2. 라인 가득 참 여부 판정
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

                // 6-1. 라인 삭제: 윗줄 읽기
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

                // 6-2. 라인 삭제: 아랫줄 덮어쓰기
                S_SHIFT_WRITE: begin
                    if (!mem_req && !mem_done) begin
                        mem_req      <= 1'b1;
                        mem_we       <= 1'b1;
                        mem_row_addr <= shift_y;
                        mem_wdata    <= row_buf;
                    end else if (mem_done) begin
                        if (shift_y == 5'd0) begin
                            state <= S_CHECK_READ;
                        end else begin
                            shift_y <= shift_y - 5'd1;
                            state   <= S_SHIFT_READ;
                        end
                    end
                end

                // 7. 게임 오버
                S_GAMEOVER: begin
                    game_over <= 1'b1;
                end

                default: state <= S_INIT_CLEAR;
            endcase
        end
    end

endmodule
