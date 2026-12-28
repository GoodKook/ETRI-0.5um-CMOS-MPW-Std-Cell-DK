`timescale 1ns / 1ps

module tb_tetris_spi_ram_wrapper;

    // ----------------------------------------------------------------
    // 1. 테스트벤치 신호 선언
    // ----------------------------------------------------------------
    reg         clk;
    reg         rst_n;

    reg         btn_up;
    reg         btn_down;
    reg         btn_left;
    reg         btn_right;

    wire        v_sync;
    wire        pixel_data;
    wire        game_over;
    wire [2:0]  cleared_lines;
    wire        update_score;
    wire        clk_o;

    wire        dbg_spi_cs_n;
    wire        dbg_spi_sck;
    wire        dbg_spi_mosi;
    wire        dbg_spi_miso;

    // 클럭 생성 (25MHz -> 주기 40ns, 1프레임 = 128x64 = 8192 clk = 327.68us)
    localparam CLK_PERIOD = 40;
    initial clk = 1'b0;
    always #(CLK_PERIOD / 2) clk = ~clk;

    // ----------------------------------------------------------------
    // 2. DUT (Wrapper 모듈) 인스턴스화
    // ----------------------------------------------------------------
    tetris_spi_ram_wrapper #(
        .SRAM_ADDR_BITS(6)
    ) dut (
        .clk           (clk),
        .rst_n         (rst_n),
        .btn_up        (btn_up),
        .btn_down      (btn_down),
        .btn_left      (btn_left),
        .btn_right     (btn_right),
        .v_sync        (v_sync),
        .pixel_data    (pixel_data),
        .game_over     (game_over),
        .cleared_lines (cleared_lines),
        .update_score  (update_score),
        .clk_o         (clk_o),
        .dbg_spi_cs_n  (dbg_spi_cs_n),
        .dbg_spi_sck   (dbg_spi_sck),
        .dbg_spi_mosi  (dbg_spi_mosi),
        .dbg_spi_miso  (dbg_spi_miso)
    );

    // ----------------------------------------------------------------
    // 3. 버튼 입력 인가 태스크 (v_sync 1프레임 동안 동기 유지)
    // ----------------------------------------------------------------
    task press_button;
        input [2:0] btn_sel; // 1: Left, 2: Right, 3: Up(Rotate), 4: Down(Drop)
        begin
            @(posedge v_sync);
            #1;
            case (btn_sel)
                3'd1: btn_left  = 1'b1;
                3'd2: btn_right = 1'b1;
                3'd3: btn_up    = 1'b1;
                3'd4: btn_down  = 1'b1;
            endcase
            @(posedge v_sync);
            #1;
            btn_left  = 1'b0;
            btn_right = 1'b0;
            btn_up    = 1'b0;
            btn_down  = 1'b0;
        end
    endtask

    // ----------------------------------------------------------------
    // 4. 내부 SPI SRAM 메모리 상태 출력 태스크 (디버그용)
    // ----------------------------------------------------------------
    integer r;
    reg [9:0] row_val;
    task dump_spi_ram_board;
        begin
            $display("--------------------------------------------------");
            $display("[Time %0t ns] SPI SRAM Board Dump (Row 0 ~ 19):", $time);
            for (r = 0; r < 20; r = r + 1) begin
                // 행당 2바이트 저장: {mem[2*r+1][1:0], mem[2*r][7:0]}
                row_val = {dut.u_spi_sram_slave.mem[r*2 + 1][1:0], dut.u_spi_sram_slave.mem[r*2]};
                $display("  Row %2d : %010b (0x%03h)", r, row_val, row_val);
            end
            $display("--------------------------------------------------");
        end
    endtask

    // ----------------------------------------------------------------
    // 5. 상태 변화 모니터링
    // ----------------------------------------------------------------
    always @(posedge clk) begin
        if (update_score) begin
            $display("[Time %0t ns] Score Updated! Cleared Lines = %0d", $time, cleared_lines);
        end
        if (game_over) begin
            $display("==================================================");
            $display("[Time %0t ns] GAME OVER DETECTED!", $time);
            $display("==================================================");
        end
    end

    // ----------------------------------------------------------------
    // 5-1. 그래픽 프레임(.ppm) 이미지 자동 저장
    // ----------------------------------------------------------------
    integer img_fd = 0;
    integer img_idx = 0;
    integer pix_cnt = 0;
    reg [8*32-1:0] img_name;

    // 매 프레임(posedge v_sync) 시작 시 새 .ppm 파일 생성
    always @(posedge v_sync) begin
        if (rst_n) begin
            if (img_fd != 0) $fclose(img_fd);
            $sformat(img_name, "frame_%03d.ppm", img_idx);
            img_fd = $fopen(img_name, "w");
            $fwrite(img_fd, "P1\n128 64\n"); // 1-bit 흑백 비트맵(P1), 128x64 해상도
            pix_cnt = 0;
            img_idx = img_idx + 1;
        end
    end

    // 픽셀 클럭(clk_o)마다 8,192개 픽셀(128x64)을 순차 기록
    always @(posedge clk_o) begin
        if (rst_n && (img_fd != 0) && (pix_cnt < 8192)) begin
            $fwrite(img_fd, "%0d ", pixel_data ? 1 : 0);
            pix_cnt = pix_cnt + 1;
            if (pix_cnt == 8192) begin
                $fclose(img_fd);
                img_fd = 0;
            end
        end
    end

    // ----------------------------------------------------------------
    // 6. 메인 테스트 시퀀스
    // ----------------------------------------------------------------
    integer frame_cnt;
    initial begin
        // 파형 덤프 설정 (Icarus Verilog / GTKWave 용)
        $dumpfile("tb_tetris_spi_ram_wrapper.vcd");
        $dumpvars(0, tb_tetris_spi_ram_wrapper);

        // 초기 입력 설정
        rst_n     = 1'b0;
        btn_up    = 1'b0;
        btn_down  = 1'b0;
        btn_left  = 1'b0;
        btn_right = 1'b0;

        // 리셋 해제
        #(CLK_PERIOD * 10);
        rst_n = 1'b1;
        $display("[Time %0t ns] Reset Released. Waiting for SPI SRAM initialization...", $time);

        // 첫 번째 v_sync 대기 (초기화 및 첫 블록 스폰 완료 구간)
        repeat (2) @(posedge v_sync);
        $display("[Time %0t ns] Initial frames elapsed. Starting player inputs...", $time);

        // 테스트 시나리오 1: 왼쪽 이동 -> 회전 -> 빠른 하강으로 블록 1개 착지
        press_button(3'd1); // Left
        press_button(3'd3); // Rotate
        repeat (18) press_button(3'd4); // Soft Drop으로 바닥까지 하강

        // 블록 고정(S_LOCK) SPI 쓰기 완료를 위해 여유 프레임 대기
        repeat (3) @(posedge v_sync);
        dump_spi_ram_board();

        // 테스트 시나리오 2: 오른쪽 이동 후 빠른 하강으로 두 번째 블록 착지
        press_button(3'd2); // Right
        press_button(3'd2); // Right
        repeat (18) press_button(3'd4); // Soft Drop

        repeat (3) @(posedge v_sync);
        dump_spi_ram_board();

        // 테스트 시나리오 3: 연속 하강을 통해 Game Over 도달 확인 (최대 400 프레임 제한)
        $display("[Time %0t ns] Running fast-drop loop until Game Over...", $time);
        frame_cnt = 0;
        btn_down  = 1'b1;
        while (!game_over && frame_cnt < 400) begin
            @(posedge v_sync);
            frame_cnt = frame_cnt + 1;
        end
        btn_down = 1'b0;

        repeat (2) @(posedge v_sync);
        dump_spi_ram_board();

        if (game_over)
            $display("[PASS] Simulation finished successfully with Game Over at frame %0d.", frame_cnt);
        else
            $display("[WARN] Simulation reached max frame limit (%0d) before Game Over.", frame_cnt);

        $finish;
    end

endmodule
