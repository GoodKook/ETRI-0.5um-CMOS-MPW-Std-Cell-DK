// ====================================================================
// 2. CORE ENGINE MODULE: ETRI 0.5um MPW 초경량 검증 완료판
// - 버스 충돌 0% 보장 (S_SPAWN_FILL 전용 상태 분리)
// - 원본과 100% 동일한 부호 없는 4비트 X경계(bx=0 좌측 이동 차단) 일치
// - go_delay_cnt 만료 시 S_LOCK_WRITE 완료 후 S_SPAWN에서 S_GAMEOVER 안전 전이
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
    output wire        mem_we,
    output reg  [4:0]  mem_row_addr,
    output reg  [9:0]  mem_wdata,
    input  wire [9:0]  mem_rdata,
    input  wire        mem_done,
    output wire        core_active,
    output reg         init_done,

    output reg  [3:0]  current_block_x,
    output reg  [4:0]  current_block_y,
    output wire [15:0] tetromino_flat,
    output reg         game_over,
    output reg  [2:0]  cleared_lines,
    output reg         update_score
);

    localparam S_INIT_CLEAR  = 4'd0;
    localparam S_SPAWN       = 4'd1;
    localparam S_SPAWN_FILL  = 4'd2;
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

    // 5행 윈도우 캐시(50-FF) + 상단 3행 미러(30-FF)
    reg [9:0] win_buf_0, win_buf_1, win_buf_2, win_buf_3, win_buf_4;
    reg [9:0] top_row_0, top_row_1, top_row_2;

    // 16-FF 비트맵 대신 5-FF 상태(종류 3b + 회전 2b)만 저장
    reg [2:0] block_type;
    reg [1:0] rot_state;

    reg [3:0] dirty_mask;
    reg [2:0] cache_idx;
    reg       line_full_latched;
    reg [4:0] go_delay_cnt;

    reg [4:0] check_row;
    reg [4:0] shift_y;
    reg [2:0] tick_cnt;
    reg [4:0] lock_base_y;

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

    // 원본 orig_tetris_core_engine.v와 100% 동일한 비트 매핑 & 회전 조합 함수
    /* verilator lint_off ASCRANGE */
    function automatic [15:0] decode_tetromino;
        input [2:0] btype;
        input [1:0] rot;
        reg [0:3] g0, g1, g2, g3;
        reg [0:3] n0, n1, n2, n3;
        reg [15:0] init_shape;
        integer step;
        begin
            case (btype)
                3'd0:    init_shape = 16'b0010_0010_0010_0010; // I
                3'd1:    init_shape = 16'b0000_0010_0010_0011; // J
                3'd2:    init_shape = 16'b0000_0011_0010_0010; // L
                3'd3:    init_shape = 16'b0000_0011_0011_0000; // O
                3'd4:    init_shape = 16'b0000_0001_0011_0010; // S
                3'd5:    init_shape = 16'b0000_0010_0011_0010; // T
                default: init_shape = 16'b0000_0010_0011_0001; // Z
            endcase

            g0 = {init_shape[0],  init_shape[1],  init_shape[2],  init_shape[3]};
            g1 = {init_shape[4],  init_shape[5],  init_shape[6],  init_shape[7]};
            g2 = {init_shape[8],  init_shape[9],  init_shape[10], init_shape[11]};
            g3 = {init_shape[12], init_shape[13], init_shape[14], init_shape[15]};

            for (step = 0; step < 3; step = step + 1) begin
                if (step < {30'd0, rot}) begin
                    n0[3] = g0[0]; n1[3] = g0[1]; n2[3] = g0[2]; n3[3] = g0[3];
                    n0[2] = g1[0]; n1[2] = g1[1]; n2[2] = g1[2]; n3[2] = g1[3];
                    n0[1] = g2[0]; n1[1] = g2[1]; n2[1] = g2[2]; n3[1] = g2[3];
                    n0[0] = g3[0]; n1[0] = g3[1]; n2[0] = g3[2]; n3[0] = g3[3];
                    g0 = n0; g1 = n1; g2 = n2; g3 = n3;
                end
            end

            decode_tetromino = {
                g3[3], g3[2], g3[1], g3[0],
                g2[3], g2[2], g2[1], g2[0],
                g1[3], g1[2], g1[1], g1[0],
                g0[3], g0[2], g0[1], g0[0]
            };
        end
    endfunction
    /* verilator lint_on ASCRANGE */

    assign tetromino_flat = decode_tetromino(block_type, rot_state);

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
        input        [3:0]  bx;
        input        [4:0]  by;
        input        [0:0]  y_off;
        input        [15:0] shape_flat;
        integer fi, fj;
        reg [5:0] gx;
        reg [5:0] gy;
        reg [2:0] w_idx;
        reg [9:0] w_row;
        begin
            check_win_collision = 1'b0;
            for (fi = 0; fi < 4; fi = fi + 1) begin
                for (fj = 0; fj < 4; fj = fj + 1) begin
                    if (shape_flat[fi*4 + fj]) begin
                        gx    = {2'd0, bx} + fi[5:0];
                        gy    = {1'b0, by} + {5'd0, y_off} + fj[5:0];
                        w_idx = {2'd0, y_off} + fj[2:0];
                        w_row = get_win_row(w_idx);
                        if ((gx >= 6'd10) || (gy >= 6'd20))
                            check_win_collision = 1'b1;
                        else if (w_row[gx[3:0]])
                            check_win_collision = 1'b1;
                    end
                end
            end
        end
    endfunction

    // 수평/회전 입력 후보 단일 MUX 통합 (원본과 100% 동일한 부호 없는 4비트 연산)
    wire       horiz_act = tick_i && (move_left || move_right || rotate);
    reg  [3:0] cand_bx;
    reg  [1:0] cand_rot;
    always @(*) begin
        if (move_left) begin
            cand_bx  = current_block_x - 4'd1;
            cand_rot = rot_state;
        end else if (move_right) begin
            cand_bx  = current_block_x + 4'd1;
            cand_rot = rot_state;
        end else begin
            cand_bx  = current_block_x;
            cand_rot = rot_state + 2'd1;
        end
    end

    wire [15:0] cand_shape      = decode_tetromino(block_type, cand_rot);
    wire        horiz_valid     = horiz_act && !check_win_collision(cand_bx, current_block_y, 1'b0, cand_shape);
    wire [3:0]  next_bx_comb    = horiz_valid ? cand_bx    : current_block_x;
    wire [1:0]  next_rot_comb   = horiz_valid ? cand_rot   : rot_state;
    wire [15:0] next_shape_comb = horiz_valid ? cand_shape : tetromino_flat;

    // 4-bit 가로 마스크 통합 배럴 시프터
    function automatic [9:0] merge_single_row;
        input [9:0]  base_row;
        input [3:0]  bx;
        input [15:0] shape_flat;
        input [1:0]  ry;
        reg [3:0]  row_nibble;
        reg [12:0] shifted_mask;
        begin
            row_nibble   = {shape_flat[3*4 + ry], shape_flat[2*4 + ry], shape_flat[1*4 + ry], shape_flat[0*4 + ry]};
            shifted_mask = ({9'd0, row_nibble} << bx);
            merge_single_row = base_row | shifted_mask[9:0];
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

    // 상단 3행(Row 0, 1, 2) 미러 갱신
    reg [9:0] next_top_0, next_top_1, next_top_2;
    always @(*) begin
        next_top_0 = top_row_0;
        next_top_1 = top_row_1;
        next_top_2 = top_row_2;
        if (current_block_y == 5'd0) begin
            next_top_0 = merged_0;
            next_top_1 = merged_1;
            next_top_2 = merged_2;
        end else if (current_block_y == 5'd1) begin
            next_top_1 = merged_0;
            next_top_2 = merged_1;
        end else if (current_block_y == 5'd2) begin
            next_top_2 = merged_0;
        end
    end

    function automatic check_spawn_top3;
        input [15:0] shape_flat;
        input [9:0]  r0, r1, r2;
        integer ci, cj;
        reg [3:0] gx;
        begin
            check_spawn_top3 = 1'b0;
            for (ci = 0; ci < 4; ci = ci + 1) begin
                for (cj = 0; cj < 3; cj = cj + 1) begin
                    if (shape_flat[ci*4 + cj]) begin
                        gx = 4'd3 + ci[3:0];
                        if ((cj == 0 && r0[gx]) || (cj == 1 && r1[gx]) || (cj == 2 && r2[gx]))
                            check_spawn_top3 = 1'b1;
                    end
                end
            end
        end
    endfunction

// 원본 S_SPAWN의 check_collision(3, 0, tetromino_out)과 100% 동일하게 방금 착지한 블록 모양(next_shape_comb) 기준 스폰 충돌 판정
wire [9:0] cand_row3_bits = (current_block_y == 5'd0) ? merged_3 :
(current_block_y == 5'd1) ? merged_2 :
(current_block_y == 5'd2) ? merged_1 :
(current_block_y == 5'd3) ? merged_0 : 10'd0;
wire [3:0] lock_shape_r3_mask = {next_shape_comb[4'd15], next_shape_comb[4'd11], next_shape_comb[4'd7], next_shape_comb[4'd3]};
wire       next_row3_hit      = |(lock_shape_r3_mask & cand_row3_bits[6:3]);
wire early_gameover_comb = (!any_line_full) &&
(check_spawn_top3(next_shape_comb, next_top_0, next_top_1, next_top_2) || next_row3_hit);
// mem_we, mem_row_addr, mem_wdata 조합 MUX 직결
assign mem_we = (state == S_INIT_CLEAR) || (state == S_LOCK_WRITE) || (state == S_SHIFT_WRITE);
always @(*) begin
case (state)
S_INIT_CLEAR:  mem_row_addr = check_row;
S_SPAWN_FILL:  mem_row_addr = {2'd0, cache_idx};
S_FETCH_ONE:   mem_row_addr = current_block_y + 5'd4;
S_LOCK_WRITE:  mem_row_addr = lock_base_y + {2'd0, cache_idx};
S_CHECK_READ:  mem_row_addr = check_row;
S_SHIFT_READ:  mem_row_addr = shift_y - 5'd1;
S_SHIFT_WRITE: mem_row_addr = shift_y;
default:       mem_row_addr = 5'd0;
endcase
end
always @(*) begin
case (state)
S_INIT_CLEAR: mem_wdata = 10'd0;
S_LOCK_WRITE: begin
case (cache_idx[1:0])
2'd0:    mem_wdata = win_buf_0;
2'd1:    mem_wdata = win_buf_1;
2'd2:    mem_wdata = win_buf_2;
default: mem_wdata = win_buf_3;
endcase
end
S_SHIFT_WRITE: mem_wdata = win_buf_4;
default:       mem_wdata = 10'd0;
endcase
end
wire [2:0] spawn_btype_norm = (rand_block_type == 3'd7) ? lfsr_reg[5:3] : rand_block_type;
always @(posedge clk or negedge rst_n) begin
if (!rst_n) begin
state             <= S_INIT_CLEAR;
init_done         <= 1'b0;
game_over         <= 1'b0;
current_block_x   <= 4'd3;
current_block_y   <= 5'd0;
block_type        <= 3'd0;
rot_state         <= 2'd0;
check_row         <= 5'd0;
shift_y           <= 5'd0;
cleared_lines     <= 3'd0;
update_score      <= 1'b0;
tick_cnt          <= 3'd0;
cache_idx         <= 3'd0;
line_full_latched <= 1'b0;
go_delay_cnt      <= 5'd0;
dirty_mask        <= 4'd0;
mem_req           <= 1'b0;
lock_base_y       <= 5'd0;
win_buf_0 <= 10'd0; win_buf_1 <= 10'd0; win_buf_2 <= 10'd0; win_buf_3 <= 10'd0; win_buf_4 <= 10'd0;
top_row_0 <= 10'd0; top_row_1 <= 10'd0; top_row_2 <= 10'd0;
end else begin
mem_req      <= 1'b0;
update_score <= 1'b0;
if (go_delay_cnt != 5'd0) begin
if (go_delay_cnt == 5'd1)
game_over <= 1'b1;
go_delay_cnt <= go_delay_cnt - 5'd1;
end
case (state)
// 0. 리셋 후 SPI RAM 0~19행 초기화
S_INIT_CLEAR: begin
if (!mem_req && !mem_done) begin
mem_req <= 1'b1;
end else if (mem_done) begin
if (check_row == 5'd19) begin
init_done <= 1'b1;
state     <= S_SPAWN;
end else begin
check_row <= check_row + 5'd1;
end
end
end
// 1. 새 블록 스폰 & S_LOCK_WRITE 완료 후 game_over 또는 상단 충돌 시 S_GAMEOVER 안전 전이
S_SPAWN: begin
current_block_x <= 4'd3;
current_block_y <= 5'd0;
cleared_lines   <= 3'd0;
win_buf_0       <= top_row_0;
win_buf_1       <= top_row_1;
win_buf_2       <= top_row_2;
win_buf_3       <= 10'd0;
win_buf_4       <= 10'd0;
block_type      <= spawn_btype_norm;
rot_state       <= 2'd0;
if (game_over || check_spawn_top3(tetromino_flat, top_row_0, top_row_1, top_row_2)) begin
state <= S_GAMEOVER;
end else begin
cache_idx <= 3'd3;
state     <= S_SPAWN_FILL;
end
end
// 2. 스폰 직후 Row 3, 4만 SPI RAM에서 백그라운드 로드
S_SPAWN_FILL: begin
if (!mem_req && !mem_done) begin
mem_req <= 1'b1;
end else if (mem_done) begin
if (cache_idx == 3'd3) begin
win_buf_3 <= mem_rdata;
cache_idx <= 3'd4;
end else begin
win_buf_4 <= mem_rdata;
state     <= S_PLAY;
end
end
end
// 3. 플레이어 이동, 회전, 하강
S_PLAY: begin
if (horiz_valid) begin
current_block_x <= cand_bx;
rot_state       <= cand_rot;
end
if ((tick_i && drop_fast) || (tick_cnt == 3'd7)) begin
tick_cnt <= 3'd0;
if (check_win_collision(current_block_x, current_block_y, 1'b1, tetromino_flat)) begin
current_block_x   <= next_bx_comb;
rot_state         <= next_rot_comb;
lock_base_y       <= current_block_y;
win_buf_0         <= merged_0;
win_buf_1         <= merged_1;
win_buf_2         <= merged_2;
win_buf_3         <= merged_3;
dirty_mask        <= row_has_block;
line_full_latched <= any_line_full;
top_row_0 <= next_top_0;
top_row_1 <= next_top_1;
top_row_2 <= next_top_2;
if (early_gameover_comb)
go_delay_cnt <= 5'd23;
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
// 3-1. 하강 후 바닥 1행 백그라운드 프리페치
S_FETCH_ONE: begin
if ((current_block_y + 5'd4) < 5'd20) begin
if (!mem_req && !mem_done) begin
mem_req <= 1'b1;
end else if (mem_done) begin
win_buf_4 <= mem_rdata;
state     <= S_PLAY;
end
end else begin
win_buf_4 <= 10'd0;
state     <= S_PLAY;
end
end
// 4. 블록 고정: win_buf_0..3의 유효 행(dirty_mask)만 SPI RAM에 기록
S_LOCK_WRITE: begin
if (((lock_base_y + {2'd0, cache_idx}) < 5'd20) && dirty_mask[cache_idx[1:0]]) begin
if (!mem_req && !mem_done) begin
mem_req <= 1'b1;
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
// 5. 라인 삭제 검사 (win_buf_4를 row_buf 겸용으로 사용)
S_CHECK_READ: begin
if (!mem_req && !mem_done) begin
mem_req <= 1'b1;
end else if (mem_done) begin
win_buf_4 <= mem_rdata;
if (check_row == 5'd0)
top_row_0 <= mem_rdata;
else if (check_row == 5'd1)
top_row_1 <= mem_rdata;
else if (check_row == 5'd2)
top_row_2 <= mem_rdata;
state <= S_CHECK_EVAL;
end
end
S_CHECK_EVAL: begin
if (win_buf_4 == 10'h3FF) begin
cleared_lines <= cleared_lines + 3'd1;
shift_y       <= check_row;
state         <= S_SHIFT_READ;
end else if (win_buf_4 == 10'd0) begin
update_score <= 1'b1;
state        <= S_SPAWN;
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
win_buf_4 <= 10'd0;
state     <= S_SHIFT_WRITE;
end else begin
if (!mem_req && !mem_done) begin
mem_req <= 1'b1;
end else if (mem_done) begin
win_buf_4 <= mem_rdata;
state     <= S_SHIFT_WRITE;
end
end
end
S_SHIFT_WRITE: begin
if (!mem_req && !mem_done) begin
mem_req <= 1'b1;
end else if (mem_done) begin
if (shift_y == 5'd0)
top_row_0 <= win_buf_4;
else if (shift_y == 5'd1)
top_row_1 <= win_buf_4;
else if (shift_y == 5'd2)
top_row_2 <= win_buf_4;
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
