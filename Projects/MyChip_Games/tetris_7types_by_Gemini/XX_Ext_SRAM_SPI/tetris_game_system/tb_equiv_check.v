`timescale 1ns / 1ps

module tb_equiv_check;

    reg         clk;
    reg         rst_n;
    reg         btn_up;
    reg         btn_down;
    reg         btn_left;
    reg         btn_right;

    localparam CLK_PERIOD = 40;
    initial clk = 1'b0;
    always #(CLK_PERIOD / 2) clk = ~clk;

    // 1. Golden Reference (원본 200-FF 내장형 RTL)
    wire        orig_v_sync;
    wire        orig_pixel_data;
    wire        orig_game_over;
    wire [2:0]  orig_cleared_lines;
    wire        orig_update_score;
    wire        orig_clk_o;

    orig_tetris_game_system u_golden (
        .clk           (clk),
        .rst_n         (rst_n),
        .btn_up        (btn_up),
        .btn_down      (btn_down),
        .btn_left      (btn_left),
        .btn_right     (btn_right),
        .v_sync        (orig_v_sync),
        .pixel_data    (orig_pixel_data),
        .game_over     (orig_game_over),
        .cleared_lines (orig_cleared_lines),
        .update_score  (orig_update_score),
        .clk_o         (orig_clk_o)
    );

    // 2. DUT (ETRI 0.5um MPW 초경량 SPI RAM 연동 RTL)
    wire        spi_v_sync;
    wire        spi_pixel_data;
    wire        spi_game_over;
    wire [2:0]  spi_cleared_lines;
    wire        spi_update_score;
    wire        spi_clk_o;

    tetris_spi_ram_wrapper #(
        .SRAM_ADDR_BITS(6)
    ) u_dut (
        .clk           (clk),
        .rst_n         (rst_n),
        .btn_up        (btn_up),
        .btn_down      (btn_down),
        .btn_left      (btn_left),
        .btn_right     (btn_right),
        .v_sync        (spi_v_sync),
        .pixel_data    (spi_pixel_data),
        .game_over     (spi_game_over),
        .cleared_lines (spi_cleared_lines),
        .update_score  (spi_update_score),
        .clk_o         (spi_clk_o),
        .dbg_spi_cs_n  (),
        .dbg_spi_sck   (),
        .dbg_spi_mosi  (),
        .dbg_spi_miso  ()
    );

    // 3. 매 클럭 출력 비교 및 7종 x 4회전 x 좌/우 벽 착지 커버리지 추적기
    integer frame_num;
    integer total_frames;
    integer pix_x, pix_y;
    integer total_checked_clks = 0;
    integer vsync_err_cnt      = 0;
    integer pixel_err_cnt      = 0;
    integer gameover_err_cnt   = 0;
    integer max_cleared_orig   = 0;
    integer max_cleared_spi    = 0;
    integer clear_events_orig  = 0;
    integer clear_events_spi   = 0;
    reg     prev_cleared_orig;
    reg     prev_cleared_spi;

    reg [6:0]  btype_seen_mask = 7'b0000000;
    reg [27:0] rot_seen_mask   = 28'd0;
    reg [13:0] wall_drop_mask  = 14'd0;
    integer    spawn_cnt_0 = 0;
    integer    spawn_cnt_1 = 0;
    integer    spawn_cnt_2 = 0;
    integer    spawn_cnt_3 = 0;
    integer    spawn_cnt_4 = 0;
    integer    spawn_cnt_5 = 0;
    integer    spawn_cnt_6 = 0;
    reg [3:0]  prev_core_state;

    wire [3:0] dut_state = u_dut.u_tetris_game_system.u_game_core.state;
    wire [2:0] dut_btype = u_dut.u_tetris_game_system.u_game_core.block_type;
    wire [1:0] dut_rot   = u_dut.u_tetris_game_system.u_game_core.rot_state;
    wire [3:0] dut_bx    = u_dut.u_tetris_game_system.blk_x;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            frame_num         <= 0;
            pix_x             <= 0;
            pix_y             <= 0;
            prev_cleared_orig <= 1'b0;
            prev_cleared_spi  <= 1'b0;
            prev_core_state   <= 4'd0;
        end else begin
            prev_core_state <= dut_state;

            // S_SPAWN(1) -> S_SPAWN_FILL(2) 전이 시 스폰된 테트로미노 종류 집계
            if ((prev_core_state == 4'd1) && (dut_state == 4'd2)) begin
                btype_seen_mask[dut_btype] <= 1'b1;
                case (dut_btype)
                    3'd0: spawn_cnt_0 <= spawn_cnt_0 + 1;
                    3'd1: spawn_cnt_1 <= spawn_cnt_1 + 1;
                    3'd2: spawn_cnt_2 <= spawn_cnt_2 + 1;
                    3'd3: spawn_cnt_3 <= spawn_cnt_3 + 1;
                    3'd4: spawn_cnt_4 <= spawn_cnt_4 + 1;
                    3'd5: spawn_cnt_5 <= spawn_cnt_5 + 1;
                    3'd6: spawn_cnt_6 <= spawn_cnt_6 + 1;
                endcase
            end

            // S_PLAY(3) 중 실제 사용된 (block_type, rot_state) 28종 커버리지 기록
            if (dut_state == 4'd3) begin
                rot_seen_mask[{dut_btype, dut_rot}] <= 1'b1;
            end

            // S_PLAY(3) -> S_LOCK_WRITE(5) 착지 순간 좌/우측 벽 밀착 착지 커버리지 기록
            if ((prev_core_state == 4'd3) && (dut_state == 4'd5)) begin
                if (dut_bx == 4'd0)
                    wall_drop_mask[{dut_btype, 1'b0}] <= 1'b1;
                if (dut_bx >= 4'd6)
                    wall_drop_mask[{dut_btype, 1'b1}] <= 1'b1;
            end

            if (orig_v_sync !== spi_v_sync) begin
                vsync_err_cnt <= vsync_err_cnt + 1;
                if (vsync_err_cnt < 15) begin
                    $display("[FAIL][v_sync Mismatch] Time=%0t Frame=%0d (%0d,%0d) Golden=%b vs SPI_DUT=%b",
                             $time, total_frames, pix_x, pix_y, orig_v_sync, spi_v_sync);
                end
            end

            prev_cleared_orig <= (orig_cleared_lines != 3'd0);
            prev_cleared_spi  <= (spi_cleared_lines != 3'd0);

            if ((orig_cleared_lines != 3'd0) && !prev_cleared_orig) begin
                clear_events_orig <= clear_events_orig + 1;
                $display("[EVENT][Golden ] Frame=%0d Line Cleared! cleared_lines=%0d", total_frames, orig_cleared_lines);
            end
            if ((spi_cleared_lines != 3'd0) && !prev_cleared_spi) begin
                clear_events_spi <= clear_events_spi + 1;
                $display("[EVENT][SPI_DUT] Frame=%0d Line Cleared! cleared_lines=%0d", total_frames, spi_cleared_lines);
            end

            if (orig_cleared_lines > max_cleared_orig)
                max_cleared_orig <= orig_cleared_lines;
            if (spi_cleared_lines > max_cleared_spi)
                max_cleared_spi <= spi_cleared_lines;

            // 리셋 후 SPI RAM 초기화 및 첫 블록 스폰 완료(frame_num >= 2) 이후 정밀 비교
            if (frame_num >= 2 && u_dut.u_tetris_game_system.u_game_core.init_done) begin
                total_checked_clks <= total_checked_clks + 1;

                if (orig_pixel_data !== spi_pixel_data) begin
                    pixel_err_cnt <= pixel_err_cnt + 1;
                    if (pixel_err_cnt < 15) begin
                        $display("[FAIL][pixel_data Mismatch] Frame=%0d (x=%3d, y=%2d) Golden=%b (bx=%0d,by=%0d) vs SPI_DUT=%b (bx=%0d,by=%0d,btype=%0d,rot=%0d,st=%0d)",
                                 total_frames, pix_x, pix_y,
                                 orig_pixel_data, u_golden.blk_x, u_golden.blk_y,
                                 spi_pixel_data, dut_bx, u_dut.u_tetris_game_system.blk_y, dut_btype, dut_rot, dut_state);
                    end
                end

                if (orig_game_over !== spi_game_over) begin
                    gameover_err_cnt <= gameover_err_cnt + 1;
                    if (gameover_err_cnt < 10) begin
                        $display("[FAIL][game_over Mismatch] Time=%0t Frame=%0d Golden=%b vs SPI_DUT=%b",
                                 $time, total_frames, orig_game_over, spi_game_over);
                    end
                end
            end

            if (orig_v_sync) begin
                frame_num    <= frame_num + 1;
                total_frames <= total_frames + 1;
                pix_x        <= 0;
                pix_y        <= 0;
            end else begin
                if (pix_x == 127) begin
                    pix_x <= 0;
                    if (pix_y < 63)
                        pix_y <= pix_y + 1;
                end else begin
                    pix_x <= pix_x + 1;
                end
            end
        end
    end

    // 1프레임 동기 버튼 인가 태스크 ({Up, Down, Left, Right})
    task apply_input;
        input [3:0] btn_vec;
        begin
            @(posedge orig_v_sync);
            #1;
            {btn_up, btn_down, btn_left, btn_right} = btn_vec;
            @(posedge orig_v_sync);
            #1;
            {btn_up, btn_down, btn_left, btn_right} = 4'b0000;
        end
    endtask

    // 다중 프레임 연속 버튼 유지 태스크
    task hold_input;
        input [3:0] btn_vec;
        input integer hold_frames;
        integer h_idx;
        begin
            for (h_idx = 0; h_idx < hold_frames; h_idx = h_idx + 1) begin
                apply_input(btn_vec);
            end
        end
    endtask

    // 지정 회전 후 좌측 끝(x=0) 또는 우측 끝(x=9) 벽까지 끝까지 밀어낸 상태로 착지시키는 태스크
    task slam_to_wall_and_drop;
        input integer target_rot;
        input integer wall_side; // -1: 좌측 벽 끝까지 밀어 착지, +1: 우측 벽 끝까지 밀어 착지
        integer r_idx;
        begin
            // 1. 중앙에서 360도 전 회전 먼저 통과시켜 모든 회전각 렌더링 확인
            for (r_idx = 0; r_idx < 4; r_idx = r_idx + 1)
                apply_input(4'b1000);

            // 2. 목표 회전각(0~3)으로 설정
            for (r_idx = 0; r_idx < target_rot; r_idx = r_idx + 1)
                apply_input(4'b1000);

            // 3. 좌측 벽(x=0) 또는 우측 벽(x=9) 끝까지 과이동(7~8회) 후 벽 근처 회전 시도
            if (wall_side < 0) begin
                hold_input(4'b0010, 7);
                apply_input(4'b1000);
                apply_input(4'b1000);
                apply_input(4'b1000);
                apply_input(4'b1000);
                hold_input(4'b0010, 3);
            end else begin
                hold_input(4'b0001, 8);
                apply_input(4'b1000);
                apply_input(4'b1000);
                apply_input(4'b1000);
                apply_input(4'b1000);
                hold_input(4'b0001, 3);
            end

            // 4. 벽 끝(x=0 또는 x=9)에 밀착된 상태 그대로 바닥까지 하강 착지
            hold_input(4'b0100, 16);
            repeat (3) @(posedge orig_v_sync);
        end
    endtask

    reg [15:0] tb_lfsr;
    integer    rand_step;
    integer    round_idx;
    reg [3:0]  rand_btn;

    initial begin
        // +DUMP_VCD 옵션이 주어졌을 때만 VCD 파형 파일 생성
        if ($test$plusargs("DUMP_VCD")) begin
$display("[INFO] +DUMP_VCD detected: Dumping waveforms to tb_equiv_check.vcd");
$dumpfile("tb_equiv_check.vcd");
$dumpvars(0, tb_equiv_check);
end else begin
$display("[INFO] VCD dump disabled (pass +DUMP_VCD to enable waveform capture)");
end
total_frames = 0;
rst_n = 1'b0;
{btn_up, btn_down, btn_left, btn_right} = 4'b0000;
tb_lfsr = 16'hACE1;
#(CLK_PERIOD * 10);
rst_n = 1'b1;
repeat (2) @(posedge orig_v_sync);
// ============================================================
// PHASE 1: 7종 테트로미노 x 4회전 x 좌/우측 벽 끝 밀착 착지 전수 검증
// ============================================================
$display("[INFO] PHASE 1: All 7 Tetrominoes x 4 Rotations x Left/Right Wall Slam Drop...");
for (round_idx = 0; round_idx < 40; round_idx = round_idx + 1) begin
if (orig_game_over) begin
rst_n = 1'b0;
#(CLK_PERIOD * 10);
rst_n = 1'b1;
repeat (3) @(posedge orig_v_sync);
end
slam_to_wall_and_drop(round_idx % 4, (round_idx % 2 == 0) ? -1 : +1);
end
// ============================================================
// PHASE 2: 동시 다중 버튼 우선순위 & 자동 하강 경합 검증
// ============================================================
$display("[INFO] PHASE 2: Multi-Button Priority & Auto-Drop Race Verification...");
rst_n = 1'b0;
#(CLK_PERIOD * 10);
rst_n = 1'b1;
repeat (3) @(posedge orig_v_sync);
apply_input(4'b0011); // Left + Right
apply_input(4'b1010); // Rotate + Left
apply_input(4'b1001); // Rotate + Right
apply_input(4'b0110); // Down + Left
apply_input(4'b0101); // Down + Right
apply_input(4'b1100); // Rotate + Down
apply_input(4'b1111); // All 4 buttons
hold_input(4'b0100, 14);
repeat (4) @(posedge orig_v_sync);
// ============================================================
// PHASE 3: 16-bit LFSR 의사난수 버튼 퍼징 180회 (7종 블록 혼합 스트레스)
// ============================================================
$display("[INFO] PHASE 3: 180-Step LFSR Fuzzing Across All Tetrominoes...");
for (rand_step = 0; rand_step < 180; rand_step = rand_step + 1) begin
if (orig_game_over) begin
rst_n = 1'b0;
#(CLK_PERIOD * 10);
rst_n = 1'b1;
repeat (3) @(posedge orig_v_sync);
end
tb_lfsr = {tb_lfsr[14:0], tb_lfsr[4'd15] ^ tb_lfsr[4'd13] ^ tb_lfsr[4'd12] ^ tb_lfsr[4'd10]};
case (tb_lfsr[3:0])
4'd0, 4'd1:   rand_btn = 4'b0000;
4'd2, 4'd3:   rand_btn = 4'b0010;
4'd4, 4'd5:   rand_btn = 4'b0001;
4'd6, 4'd7:   rand_btn = 4'b1000;
4'd8, 4'd9:   rand_btn = 4'b0100;
4'd10:        rand_btn = 4'b0110;
4'd11:        rand_btn = 4'b0101;
4'd12:        rand_btn = 4'b1010;
4'd13:        rand_btn = 4'b1001;
4'd14:        rand_btn = 4'b1100;
default:      rand_btn = 4'b0011;
endcase
apply_input(rand_btn);
end
// ============================================================
// PHASE 4: 최종 게임 오버 도달 타이밍 정밀 확인
// ============================================================
$display("[INFO] PHASE 4: Final Game-Over Cycle-Accurate Verification...");
btn_down = 1'b1;
while (!orig_game_over && frame_num < 1200) begin
@(posedge orig_v_sync);
end
btn_down = 1'b0;
repeat (6) @(posedge orig_v_sync);
// ============================================================
// 최종 7종 x 4회전 x 좌/우 벽 착지 커버리지 & 등가성 리포트 출력
// ============================================================
$display("=================================================================");
$display(" ALL-7 TETROMINO + WALL-SLAM DEEP EQUIVALENCE SUMMARY");
$display("-----------------------------------------------------------------");
$display("  Total Frames Simulated : %0d frames", total_frames);
$display("  Total Clocks Checked   : %0d clocks", total_checked_clks);
$display("  Tetromino Spawn Counts : I=%0d, J=%0d, L=%0d, O=%0d, S=%0d, T=%0d, Z=%0d",
spawn_cnt_0, spawn_cnt_1, spawn_cnt_2, spawn_cnt_3, spawn_cnt_4, spawn_cnt_5, spawn_cnt_6);
$display("  7-Type Coverage        : %b (7'b1111111 = 100%%)", btype_seen_mask);
$display("  28-Rotation Coverage   : %h (28'hfffffff = 100%%)", rot_seen_mask);
$display("  14-Wall-Drop Coverage  : %h (14'h3fff    = 100%%)", wall_drop_mask);
$display("  Line Clear Events      : Golden=%0d vs SPI_DUT=%0d", clear_events_orig, clear_events_spi);
$display("  Max Cleared Lines      : Golden=%0d vs SPI_DUT=%0d", max_cleared_orig, max_cleared_spi);
$display("  v_sync Mismatches      : %0d", vsync_err_cnt);
$display("  pixel_data Mismatches  : %0d", pixel_err_cnt);
$display("  game_over Mismatches   : %0d", gameover_err_cnt);
$display("-----------------------------------------------------------------");
if (vsync_err_cnt == 0 && pixel_err_cnt == 0 && gameover_err_cnt == 0 &&
clear_events_orig == clear_events_spi && max_cleared_orig == max_cleared_spi &&
btype_seen_mask == 7'b1111111 && rot_seen_mask == 28'hFFFFFFF &&
wall_drop_mask == 14'h3FFF) begin
$display("  RESULT: [PASS] 100%% EQUIVALENT ACROSS ALL 7 TYPES, 28 ROTS & WALLS!");
end else begin
$display("  RESULT: [FAIL] Mismatch or incomplete coverage detected.");
end
$display("=================================================================");
$finish;
end
endmodule
