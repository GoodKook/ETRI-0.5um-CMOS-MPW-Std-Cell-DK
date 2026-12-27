// ====================================================================
// 3. GRAPHIC SCALER MODULE: ETRI 0.5um MPW 초경량 비디오 드라이버
// - 최적화 1: line_buffer + line_shift 이중 버퍼 -> line_shift 단일 10-FF 통합 (-10 FF)
// - 최적화 2: vram_row_addr 출력 레지스터 제거 -> 조합 MUX 직결 (-5 FF)
// - 최적화 3: h_count[6:0], v_count[5:0] 정확 비트 폭 및 상위 비트 범위 검사
// ====================================================================
module tetris_raster_scaler (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        init_done,

    // SPI RAM 읽기 요청 인터페이스 (라인 프리페치용)
    output reg         vram_req,
    output wire [4:0]  vram_row_addr,
    input  wire [9:0]  vram_rdata,
    input  wire        vram_done,

    input  wire [3:0]  current_block_x,
    input  wire [4:0]  current_block_y,
    input  wire [15:0] tetromino_flat,
    output reg         v_sync,
    output reg         pixel_data
);

    localparam [6:0] H_MAX       = 7'd127;
    localparam [5:0] V_MAX       = 6'd63;
    localparam [6:0] BOARD_X_OFF = 7'd10;
    localparam [5:0] BOARD_Y_OFF = 6'd2;

    reg [6:0] h_count;
    reg [5:0] v_count;

    reg [3:0] grid_x;
    reg [1:0] sub_x;
    reg [4:0] grid_y;
    reg [1:0] sub_y;

    // 단일 10-FF 시프트 레지스터 (vram_done 시 로드 & 스캔 중 시프트)
    reg [9:0] line_shift;

    // [최적화 2] vram_row_addr 조합 MUX 직결 (-5 FF)
    assign vram_row_addr = (v_count == 6'd62) ? 5'd0 : (grid_y + 5'd1);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            h_count    <= 7'd0;
            v_count    <= 6'd0;
            v_sync     <= 1'b0;
            grid_x     <= 4'd0;
            sub_x      <= 2'd0;
            grid_y     <= 5'd0;
            sub_y      <= 2'd0;
            vram_req   <= 1'b0;
            line_shift <= 10'd0;
        end else begin
            vram_req <= 1'b0;

            // [최적화 1] vram_done은 h_count=84 부근(보드 우측 외곽)에 도착하므로 line_shift에 직접 로드
            if (vram_done) begin
                line_shift <= vram_rdata;
            end

            // 1. 수평/수직 카운터 및 v_sync 생성
            if (h_count == H_MAX) begin
                h_count <= 7'd0;
                if (v_count == V_MAX) begin
                    v_count <= 6'd0;
                    v_sync  <= 1'b1;
                end else begin
                    v_count <= v_count + 6'd1;
                    v_sync  <= 1'b0;
                end
            end else begin
                h_count <= h_count + 7'd1;
                v_sync  <= 1'b0;
            end

            // 2. Y 격자 좌표 추적
            if (h_count == H_MAX) begin
                if (v_count == V_MAX) begin
                    grid_y <= 5'd0;
                    sub_y  <= 2'd0;
                end else if (v_count >= (BOARD_Y_OFF - 6'd1) && v_count < (BOARD_Y_OFF + 6'd59)) begin
                    if (v_count == (BOARD_Y_OFF - 6'd1)) begin
                        grid_y <= 5'd0;
                        sub_y  <= 2'd0;
                    end else if (sub_y == 2'd2) begin
                        sub_y  <= 2'd0;
                        grid_y <= grid_y + 5'd1;
                    end else begin
                        sub_y <= sub_y + 2'd1;
                    end
                end
            end

            // 3. 무충돌 선행 프리페치
            if (init_done) begin
                if (h_count == 7'd0 && v_count == 6'd62) begin
                    vram_req <= 1'b1;
                end else if (h_count == 7'd0 && v_count >= BOARD_Y_OFF && v_count < (BOARD_Y_OFF + 6'd57) && sub_y == 2'd2) begin
                    vram_req <= 1'b1;
                end
            end

            // 4. X 격자 좌표 추적 및 시프트 레지스터 구동
            if (h_count < BOARD_X_OFF) begin
                grid_x <= 4'd0;
                sub_x  <= 2'd0;
            end else if (h_count < (BOARD_X_OFF + 7'd30)) begin
                if (sub_x == 2'd2) begin
                    sub_x      <= 2'd0;
                    grid_x     <= grid_x + 4'd1;
                    // 같은 10-bit 데이터를 3개 스캔라인(sub_y=0,1,2) 동안 순환 재사용
                    line_shift <= {line_shift[1'd0], line_shift[9:1]};
                end else begin
                    sub_x <= sub_x + 2'd1;
                end
            end
        end
    end

    wire [3:0] rel_x         = grid_x - current_block_x;
    wire [4:0] rel_y         = grid_y - current_block_y;
    wire       in_block_area = (rel_x[3:2] == 2'd0) && (rel_y[4:2] == 3'd0);
    wire [3:0] flat_bit_idx  = {rel_x[1:0], rel_y[1:0]};

    wire in_board_box = (h_count >= (BOARD_X_OFF - 7'd1)) && (h_count <= (BOARD_X_OFF + 7'd30)) &&
                        (v_count >= (BOARD_Y_OFF - 6'd1)) && (v_count <= (BOARD_Y_OFF + 6'd60));
    wire on_border    = (h_count == (BOARD_X_OFF - 7'd1)) || (h_count == (BOARD_X_OFF + 7'd30)) ||
                        (v_count == (BOARD_Y_OFF - 6'd1)) || (v_count == (BOARD_Y_OFF + 6'd60));

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pixel_data <= 1'b0;
        end else begin
            if (in_board_box) begin
                if (on_border) begin
                    pixel_data <= 1'b1;
                end else if (init_done) begin
                    if (line_shift[1'd0]) begin
                        pixel_data <= 1'b1;
                    end else if (in_block_area) begin
                        pixel_data <= tetromino_flat[flat_bit_idx];
                    end else begin
                        pixel_data <= 1'b0;
                    end
                end else begin
                    pixel_data <= 1'b0;
                end
            end else if (h_count == 7'd42) begin
                pixel_data <= v_count[3'd0];
            end else begin
                pixel_data <= 1'b0;
            end
        end
    end

endmodule
