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
    // 3. 비디오 프레임 캡처 및 PPM 이미지 저장 로직 (128 x 64)
    // ----------------------------------------------------------------
    localparam IMG_W = 128;
    localparam IMG_H = 64;

    reg        frame_mem [0:(IMG_W * IMG_H)-1];
    integer    cap_x;
    integer    cap_y;
    integer    saved_frame_idx;
    integer    ppm_fd;
    integer    px, py;
    reg [8*32-1:0] ppm_filename;

    task save_ppm_frame;
        input integer f_idx;
        begin
            $sformat(ppm_filename, "frame_%03d.ppm", f_idx);
            ppm_fd = $fopen(ppm_filename, "w");
            if (ppm_fd != 0) begin
                // PPM P3 헤더 (ASCII RGB)
                $fwrite(ppm_fd, "P3\n%0d %0d\n255\n", IMG_W, IMG_H);
                for (py = 0; py < IMG_H; py = py + 1) begin
                    for (px = 0; px < IMG_W; px = px + 1) begin
                        if (frame_mem[py * IMG_W + px]) begin
                            // 활성 픽셀 (블록 및 테두리): 밝은 시안-화이트
                            $fwrite(ppm_fd, "220 250 255 ");
                        end else begin
                            // 배경 픽셀: 짙은 다크 블루
                            $fwrite(ppm_fd, "15 20 35 ");
                        end
                    end
                    $fwrite(ppm_fd, "\n");
                end
                $fclose(ppm_fd);
                $display("[Time %0t ns] Saved video frame -> %0s", $time, ppm_filename);
            end else begin
                $display("[ERROR] Failed to open file %0s", ppm_filename);
            end
        end
    endtask

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cap_x           <= 0;
            cap_y           <= 0;
            saved_frame_idx <= 0;
        end else begin
            // 현재 픽셀 샘플링 저장
            if (cap_x < IMG_W && cap_y < IMG_H) begin
                frame_mem[cap_y * IMG_W + cap_x] <= pixel_data;
            end

            // v_sync 발생 시 1프레임 종료 및 파일 기록
            if (v_sync) begin
                save_ppm_frame(saved_frame_idx);
                saved_frame_idx <= saved_frame_idx + 1;
                cap_x <= 0;
                cap_y <= 0;
            end else begin
                if (cap_x == IMG_W - 1) begin
                    cap_x <= 0;
                    if (cap_y < IMG_H - 1)
                        cap_y <= cap_y + 1;
                end else begin
                    cap_x <= cap_x + 1;
                end
            end
        end
    end

    // ----------------------------------------------------------------
    // 4. 버튼 입력 인가 태스크 (v_sync 1프레임 동안 동기 유지)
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
    // 5. 내부 SPI SRAM 메모리 상태 출력 태스크 (디버그용)
    // ----------------------------------------------------------------
    integer r;
    reg [9:0] row_val;
    task dump_spi_ram_board;
        begin
            $display("--------------------------------------------------");
            $display("[Time %0t ns] SPI SRAM Board Dump (Row 0 ~ 19):", $time);
            for (r = 0; r < 20; r = r + 1) begin
                row_val = {dut.u_spi_sram_slave.mem[r*2 + 1][1:0], dut.u_spi_sram_slave.mem[r*2]};
                $display("  Row %2d : %010b (0x%03h)", r, row_val, row_val);
            end
            $display("--------------------------------------------------");
        end
    endtask

    // ----------------------------------------------------------------
    // 6. 상태 변화 모니터링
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
    // 7. 메인 테스트 시퀀스
    // ----------------------------------------------------------------
    integer frame_cnt;
    initial begin
        $dumpfile("tb_tetris_spi_ram_wrapper.vcd");
        $dumpvars(0, tb_tetris_spi_ram_wrapper);

        rst_n     = 1'b0;
        btn_up    = 1'b0;
        btn_down  = 1'b0;
        btn_left  = 1'b0;
        btn_right = 1'b0;

        #(CLK_PERIOD * 10);
        rst_n = 1'b1;
        $display("[Time %0t ns] Reset Released. Waiting for SPI SRAM initialization...", $time);

        // 초기화 및 첫 블록 스폰 대기
        repeat (2) @(posedge v_sync);
        $display("[Time %0t ns] Initial frames elapsed. Starting player inputs...", $time);

        // 시나리오 1: 왼쪽 이동 -> 회전 -> 빠른 하강으로 첫 블록 착지
        press_button(3'd1); // Left
        press_button(3'd3); // Rotate
        repeat (18) press_button(3'd4); // Soft Drop

        repeat (3) @(posedge v_sync);
        dump_spi_ram_board();

        // 시나리오 2: 오른쪽 이동 후 빠른 하강으로 두 번째 블록 착지
        press_button(3'd2); // Right
        press_button(3'd2); // Right
        repeat (18) press_button(3'd4); // Soft Drop

        repeat (3) @(posedge v_sync);
        dump_spi_ram_board();

        // 시나리오 3: 연속 하강을 통해 Game Over 도달 확인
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
