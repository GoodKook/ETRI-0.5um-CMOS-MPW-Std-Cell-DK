// ==================================================================
// 3. GRAPHIC SCALER MODULE: 라인 버퍼 프리페치 지원 래스터 비디오 드라이버
// ==================================================================
module tetris_raster_scaler (
    input  wire        clk,
    input  wire        rst_n,

    // SPI RAM 읽기 요청 인터페이스 (라인 프리페치용)
    output reg         vram_req,
    output reg  [4:0]  vram_row_addr,
    input  wire [9:0]  vram_rdata,
    input  wire        vram_done,

    input  wire [3:0]  current_block_x,
    input  wire [4:0]  current_block_y,
    input  wire [15:0] tetromino_flat,
    output reg         v_sync,
    output reg         pixel_data
);

    localparam H_ACTIVE    = 128;
    localparam V_ACTIVE    = 64;
    localparam BLOCK_SIZE  = 3;
    localparam BOARD_X_OFF = 10;
    localparam BOARD_Y_OFF = 2;

    // 16-bit 평탄화 입력을 2D 배열로 복원
    wire tetromino [0:3][0:3];
    genvar gx, gy;
    generate
        for (gx = 0; gx < 4; gx = gx + 1) begin : UNPACK_X
            for (gy = 0; gy < 4; gy = gy + 1) begin : UNPACK_Y
                assign tetromino[gx][gy] = tetromino_flat[gx*4 + gy];
            end
        end
    endgenerate

    reg [7:0] h_count;
    reg [6:0] v_count;

    // 나눗셈기(/ 3) 대체용 3분주 격자 카운터
    reg [3:0] grid_x;
    reg [1:0] sub_x;
    reg [4:0] grid_y;
    reg [1:0] sub_y;

    // 현재 스캔 중인 행의 10-bit 보드 캐시 버퍼
    reg [9:0] line_buffer;

    wire [6:0] pixel_x = h_count[6:0];
    wire [5:0] pixel_y = v_count[5:0];

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            h_count       <= 8'd0;
            v_count       <= 7'd0;
            v_sync        <= 1'b0;
            grid_x        <= 4'd0;
            sub_x         <= 2'd0;
            grid_y        <= 5'd0;
            sub_y         <= 2'd0;
            vram_req      <= 1'b0;
            vram_row_addr <= 5'd0;
            line_buffer   <= 10'd0;
        end else begin
            vram_req <= 1'b0;

            // SPI RAM에서 읽어온 10-bit 행 데이터를 라인 버퍼에 갱신
            if (vram_done) begin
                line_buffer <= vram_rdata;
            end

            // 수평/수직 카운터 및 나눗셈 없는 격자 좌표 계산
            if (h_count == H_ACTIVE - 1) begin
                h_count <= 8'd0;
                if (v_count == V_ACTIVE - 1) begin
                    v_count <= 7'd0;
                    v_sync  <= 1'b1;
                end else begin
                    v_count <= v_count + 7'd1;
                    v_sync  <= 1'b0;
                end
            end else begin
                h_count <= h_count + 8'd1;
                v_sync  <= 1'b0;
            end

            // Y 격자 좌표 추적 (BOARD_Y_OFF = 2 부터 시작)
            if (h_count == H_ACTIVE - 1) begin
                if (v_count == V_ACTIVE - 1) begin
                    grid_y <= 5'd0;
                    sub_y  <= 2'd0;
                end else if (v_count >= (BOARD_Y_OFF - 1) && v_count < (BOARD_Y_OFF + 59)) begin
                    if (v_count == (BOARD_Y_OFF - 1)) begin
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

            // 매 수평 라인 시작(h_count == 0) 시, 유효 보드 행이라면 SPI RAM 프리페치 요청
            if (h_count == 8'd0 && pixel_y >= BOARD_Y_OFF && pixel_y < (BOARD_Y_OFF + 60)) begin
                vram_req      <= 1'b1;
                vram_row_addr <= grid_y;
            end

            // X 격자 좌표 추적 (BOARD_X_OFF = 10 부터 시작)
            if (h_count < BOARD_X_OFF) begin
                grid_x <= 4'd0;
                sub_x  <= 2'd0;
            end else if (h_count < (BOARD_X_OFF + 30)) begin
                if (sub_x == 2'd2) begin
                    sub_x  <= 2'd0;
                    grid_x <= grid_x + 4'd1;
                end else begin
                    sub_x <= sub_x + 2'd1;
                end
            end
        end
    end

    wire [1:0] block_inner_x = grid_x - current_block_x;
    wire [1:0] block_inner_y = grid_y - current_block_y;

    // 픽셀 출력 로직 (외부 배열 대신 10-bit line_buffer 참조)
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pixel_data <= 1'b0;
        end else begin
            if (pixel_x >= (BOARD_X_OFF - 1) && pixel_x <= (BOARD_X_OFF + 30) &&
                pixel_y >= (BOARD_Y_OFF - 1) && pixel_y <= (BOARD_Y_OFF + 60)) begin
                // 보드 외곽 테두리
                if (pixel_x == (BOARD_X_OFF - 1) || pixel_x == (BOARD_X_OFF + 30) ||
                    pixel_y == (BOARD_Y_OFF - 1) || pixel_y == (BOARD_Y_OFF + 60)) begin
                    pixel_data <= 1'b1;
                end else begin
                    // 라인 버퍼에 저장된 고정 블록 또는 현재 낙하 중인 블록 렌더링
                    if (line_buffer[grid_x]) begin
                        pixel_data <= 1'b1;
                    end else if (grid_x >= current_block_x && grid_x < (current_block_x + 4) &&
                                 grid_y >= current_block_y && grid_y < (current_block_y + 4)) begin
                        pixel_data <= tetromino[block_inner_x][block_inner_y];
                    end else begin
                        pixel_data <= 1'b0;
                    end
                end
            end else if (pixel_x == 42) begin
                pixel_data <= pixel_y[0]; // 경계 영역 점선 가이드
            end else begin
                pixel_data <= 1'b0;
            end
        end
    end

endmodule
