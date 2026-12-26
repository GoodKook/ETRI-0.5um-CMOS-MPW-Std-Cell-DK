// ====================================================================
// 2. CORE ENGINE MODULE: SPI RAM 기반 테트리스 코어 엔진 (200-FF 제거)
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
    output wire        core_active,   // 코어가 메모리를 사용 중임을 알림

    output reg  [3:0]  current_block_x,
    output reg  [4:0]  current_block_y,
    output wire [15:0] tetromino_flat, // 4x4 평탄화 출력 (합성 호환)
    output reg         game_over,
    output reg  [2:0]  cleared_lines,
    output reg         update_score
);

    // 상태 정의
    localparam S_INIT_CLEAR  = 4'd0;  // 리셋 후 외부 SPI RAM 0~19행 초기화
    localparam S_SPAWN       = 4'd1;
    localparam S_COL_START   = 4'd2;  // 충돌 검사 시작 (4개 행 순차 읽기)
    localparam S_COL_WAIT    = 4'd3;
    localparam S_PLAY        = 4'd4;
    localparam S_LOCK_READ   = 4'd5;  // 블록 고정: 기존 행 읽기
    localparam S_LOCK_WRITE  = 4'd6;  // 블록 고정: 병합 후 쓰기
    localparam S_CHECK_READ  = 4'd7;  // 가득 찬 라인 검사: 행 읽기
    localparam S_CHECK_EVAL  = 4'd8;
    localparam S_SHIFT_READ  = 4'd9;  // 라인 삭제: 윗줄(y-1) 읽기
    localparam S_SHIFT_WRITE = 4'd10; // 라인 삭제: 아랫줄(y)에 쓰기
    localparam S_GAMEOVER    = 4'd11;

    reg [3:0] state;
    reg [3:0] next_state_after_col; // 충돌 검사 완료 후 복귀할 상태

    // 코어가 IDLE(S_PLAY 대기 또는 S_GAMEOVER)이 아니면 버스 점유
    assign core_active = (state != S_PLAY) && (state != S_GAMEOVER);

    // 4x4 테트리미노 레지스터 및 1D 평탄화 매핑
    reg tetromino [0:3][0:3];
    assign tetromino_flat = {
        tetromino[3][3], tetromino[3][2], tetromino[3][1], tetromino[3][0],
        tetromino[2][3], tetromino[2][2], tetromino[2][1], tetromino[2][0],
        tetromino[1][3], tetromino[1][2], tetromino[1][1], tetromino[1][0],
        tetromino[0][3], tetromino[0][2], tetromino[0][1], tetromino[0][0]
    };

    // --- LFSR 무작위 블록 생성기 ---
    reg [7:0] lfsr_reg;
    wire [2:0] rand_block_type = lfsr_reg[2:0];
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            lfsr_reg <= 8'hA5;
        else
            lfsr_reg <= {lfsr_reg[6:0], lfsr_reg[7] ^ lfsr_reg[5] ^ lfsr_reg[4] ^ lfsr_reg[3]};
    end

    // 충돌 검사용 임시 파라미터
    reg signed [4:0] test_x;
    reg signed [5:0] test_y;
    reg              test_shape [0:3][0:3];
    reg [1:0]        sub_idx;      // 0~3 (4x4의 y 오프셋 또는 lock 카운터)
    reg              col_detected;

    // 연산용 레지스터
    reg [4:0] check_row;
    reg [4:0] shift_y;
    reg [2:0] tick_cnt;
    reg [9:0] row_buf;

    // 회전 행렬 조합 로직
    reg temp_rot [0:3][0:3];
    integer r_i, r_j;
    always @(*) begin
        for (r_i = 0; r_i < 4; r_i = r_i + 1)
            for (r_j = 0; r_j < 4; r_j = r_j + 1)
                temp_rot[r_j][3 - r_i] = tetromino[r_i][r_j];
    end

    // 현재 행(sub_idx)에 대한 충돌 체크 조합 함수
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
                // 1. 벽면 및 바닥 경계 이탈 체크
                if ((bx_pos < 0) || (bx_pos >= 10) || (by_pos >= 20)) begin
                    row_collision = 1'b1;
                end
                // 2. 메모리에서 읽어온 행 데이터와 충돌 체크
                else if (by_pos >= 0) begin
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
            state           <= S_INIT_CLEAR;
            game_over       <= 1'b0;
            current_block_x <= 4'd3;
            current_block_y <= 5'd0;
            check_row       <= 5'd0;
            shift_y         <= 5'd0;
            cleared_lines   <= 3'd0;
            update_score    <= 1'b0;
            tick_cnt        <= 3'd0;
            sub_idx         <= 2'd0;
            col_detected    <= 1'b0;
            mem_req         <= 1'b0;
            mem_we          <= 1'b0;
            mem_row_addr    <= 5'd0;
            mem_wdata       <= 10'd0;
            row_buf         <= 10'd0;

            for (i = 0; i < 4; i = i + 1)
                for (j = 0; j < 4; j = j + 1)
                    tetromino[i][j] <= 1'b0;
        end else begin
            mem_req <= 1'b0; // 기본값 펄스 해제

            case (state)
                // 0. 리셋 직후 외부 SPI RAM의 0~19행을 0으로 클리어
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

                    for (i = 0; i < 4; i = i + 1)
                        for (j = 0; j < 4; j = j + 1) begin
                            tetromino[i][j]  <= 1'b0;
                            test_shape[i][j] <= 1'b0;
                        end

                    case (rand_block_type == 3'd7 ? lfsr_reg[5:3] : rand_block_type)
                        3'd0: begin // I
                            tetromino[0][1] <= 1; tetromino[1][1] <= 1; tetromino[2][1] <= 1; tetromino[3][1] <= 1;
                            test_shape[0][1] <= 1; test_shape[1][1] <= 1; test_shape[2][1] <= 1; test_shape[3][1] <= 1;
                        end
                        3'd1: begin // J
                            tetromino[0][0] <= 1; tetromino[0][1] <= 1; tetromino[1][1] <= 1; tetromino[2][1] <= 1;
                            test_shape[0][0] <= 1; test_shape[0][1] <= 1; test_shape[1][1] <= 1; test_shape[2][1] <= 1;
                        end
                        3'd2: begin // L
                            tetromino[2][0] <= 1; tetromino[0][1] <= 1; tetromino[1][1] <= 1; tetromino[2][1] <= 1;
                            test_shape[2][0] <= 1; test_shape[0][1] <= 1; test_shape[1][1] <= 1; test_shape[2][1] <= 1;
                        end
                        3'd3: begin // O
                            tetromino[1][0] <= 1; tetromino[2][0] <= 1; tetromino[1][1] <= 1; tetromino[2][1] <= 1;
                            test_shape[1][0] <= 1; test_shape[2][0] <= 1; test_shape[1][1] <= 1; test_shape[2][1] <= 1;
                        end
                        3'd4: begin // S
                            tetromino[1][0] <= 1; tetromino[2][0] <= 1; tetromino[0][1] <= 1; tetromino[1][1] <= 1;
                            test_shape[1][0] <= 1; test_shape[2][0] <= 1; test_shape[0][1] <= 1; test_shape[1][1] <= 1;
                        end
                        3'd5: begin // T
                            tetromino[1][0] <= 1; tetromino[0][1] <= 1; tetromino[1][1] <= 1; tetromino[2][1] <= 1;
                            test_shape[1][0] <= 1; test_shape[0][1] <= 1; test_shape[1][1] <= 1; test_shape[2][1] <= 1;
                        end
                        default: begin // Z
                            tetromino[0][0] <= 1; tetromino[1][0] <= 1; tetromino[1][1] <= 1; tetromino[2][1] <= 1;
                            test_shape[0][0] <= 1; test_shape[1][0] <= 1; test_shape[1][1] <= 1; test_shape[2][1] <= 1;
                        end
                    endcase

                    test_x               <= 5'sd3;
                    test_y               <= 6'sd0;
                    sub_idx              <= 2'd0;
                    col_detected         <= 1'b0;
                    next_state_after_col <= S_SPAWN; // 스폰 직후 체크 표시
                    state                <= S_COL_START;
                end

                // 2-1. SPI RAM에서 4개 행을 순차적으로 읽어 충돌 검사 요청
                S_COL_START: begin
                    // 해당 행이 보드 범위(0~19) 내이면 RAM 읽기 요청, 아니면 바로 판정
                    if ((test_y + {4'd0, sub_idx}) >= 0 && (test_y + {4'd0, sub_idx}) < 20) begin
                        mem_req      <= 1'b1;
                        mem_we       <= 1'b0;
                        mem_row_addr <= test_y[4:0] + {3'd0, sub_idx};
                        state        <= S_COL_WAIT;
                    end else begin
                        if (row_collision)
                            col_detected <= 1'b1;
                        if (sub_idx == 2'd3)
                            state <= S_COL_WAIT; // 완료 처리로 이동
                        else
                            sub_idx <= sub_idx + 2'd1;
                    end
                end

                // 2-2. SPI RAM 읽기 완료 대기 및 충돌 누적 판정
                S_COL_WAIT: begin
                    if (mem_done || (test_y + {4'd0, sub_idx}) < 0 || (test_y + {4'd0, sub_idx}) >= 20) begin
                        if (row_collision)
                            col_detected <= 1'b1;

                        if (sub_idx == 2'd3) begin
                            // 4개 행 검사 종료 -> 결과에 따른 상태 분기
                            if (next_state_after_col == S_SPAWN) begin
                                state <= (col_detected || row_collision) ? S_GAMEOVER : S_PLAY;
                            end else if (next_state_after_col == S_PLAY) begin
                                if (!(col_detected || row_collision)) begin
                                    current_block_x <= test_x[3:0];
                                    for (i = 0; i < 4; i = i + 1)
                                        for (j = 0; j < 4; j = j + 1)
                                            tetromino[i][j] <= test_shape[i][j];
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

                // 3. 플레이어 입력 및 하강 대기 (메모리 버스 비점유 구간)
                S_PLAY: begin
                    update_score <= 1'b0;
                    if (tick_i && move_left) begin
                        test_x <= {1'b0, current_block_x} - 5'sd1;
                        test_y <= {1'b0, current_block_y};
                        for (i = 0; i < 4; i = i + 1)
                            for (j = 0; j < 4; j = j + 1)
                                test_shape[i][j] <= tetromino[i][j];
                        sub_idx              <= 2'd0;
                        col_detected         <= 1'b0;
                        next_state_after_col <= S_PLAY;
                        state                <= S_COL_START;
                    end else if (tick_i && move_right) begin
                        test_x <= {1'b0, current_block_x} + 5'sd1;
                        test_y <= {1'b0, current_block_y};
                        for (i = 0; i < 4; i = i + 1)
                            for (j = 0; j < 4; j = j + 1)
                                test_shape[i][j] <= tetromino[i][j];
                        sub_idx              <= 2'd0;
                        col_detected         <= 1'b0;
                        next_state_after_col <= S_PLAY;
                        state                <= S_COL_START;
                    end else if (tick_i && rotate) begin
                        test_x <= {1'b0, current_block_x};
                        test_y <= {1'b0, current_block_y};
                        for (i = 0; i < 4; i = i + 1)
                            for (j = 0; j < 4; j = j + 1)
                                test_shape[i][j] <= temp_rot[i][j];
                        sub_idx              <= 2'd0;
                        col_detected         <= 1'b0;
                        next_state_after_col <= S_PLAY;
                        state                <= S_COL_START;
                    end else if ((tick_i && drop_fast) || (tick_cnt == 3'd7)) begin
                        test_x <= {1'b0, current_block_x};
                        test_y <= {1'b0, current_block_y} + 6'sd1;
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

                // 4-1. 블록 고정: 보드의 해당 행 기존 데이터 Read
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

                // 4-2. 블록 고정: 현재 테트리미노 비트 OR 병합 후 Write
                S_LOCK_WRITE: begin
                    if (!mem_req && !mem_done) begin
                        mem_req      <= 1'b1;
                        mem_we       <= 1'b1;
                        mem_row_addr <= current_block_y + {3'd0, sub_idx};
                        // 4칸 비트 병합
                        mem_wdata    <= row_buf |
                                    ((tetromino[0][sub_idx] && (current_block_x + 0 < 10)) ? (10'd1 << (current_block_x + 0)) : 10'd0) |
                                    ((tetromino[1][sub_idx] && (current_block_x + 1 < 10)) ? (10'd1 << (current_block_x + 1)) : 10'd0) |
                                    ((tetromino[2][sub_idx] && (current_block_x + 2 < 10)) ? (10'd1 << (current_block_x + 2)) : 10'd0) |
                                    ((tetromino[3][sub_idx] && (current_block_x + 3 < 10)) ? (10'd1 << (current_block_x + 3)) : 10'd0);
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

                // 5-1. 가득 찬 라인 검사: 행 읽기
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

                // 5-2. 가득 찬 라인 판정 (10비트 모두 1인지 확인: 10'h3FF)
                S_CHECK_EVAL: begin
                    if (row_buf == 10'h3FF) begin
                        cleared_lines <= cleared_lines + 3'd1;
                        shift_y       <= check_row;
                        state         <= S_SHIFT_READ;
                    end else begin
                        if (check_row == 5'd1)
                            update_score <= 1'b1;
                    else
                        update_score <= 1'b0;
                        if (check_row == 5'd0)
                            state <= S_SPAWN;
                        else begin
                            check_row <= check_row - 5'd1;
                            state     <= S_CHECK_READ;
                        end
                    end
                end

                // 6-1. 라인 삭제: 윗줄(shift_y - 1) 읽기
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

                // 6-2. 라인 삭제: 현재 줄(shift_y)에 덮어쓰기
                S_SHIFT_WRITE: begin
                    if (!mem_req && !mem_done) begin
                        mem_req      <= 1'b1;
                        mem_we       <= 1'b1;
                        mem_row_addr <= shift_y;
                        mem_wdata    <= row_buf;
                    end else if (mem_done) begin
                        if (shift_y == 5'd0) begin
                            // 같은 check_row를 다시 검사 (연속 줄 삭제 대응)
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
