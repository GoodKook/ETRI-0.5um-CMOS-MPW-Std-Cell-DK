// ====================================================================
// 3. GRAPHIC SCALER MODULE: 무충돌 선행 프리페치 래스터 비디오 드라이버
// ====================================================================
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
    localparam BOARD_X_OFF = 10;
    localparam BOARD_Y_OFF = 2;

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

    reg [3:0] grid_x;
    reg [1:0] sub_x;
    reg [4:0] grid_y;
    reg [1:0] sub_y;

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

            if (vram_done) begin
                line_buffer <= vram_rdata;
            end

            // 수평/수직 카운터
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

            // 1) 이전 프레임 하단 블랭킹(v_count == 62)에서 다음 프레임 Row 0 선행 프리페치
            if (h_count == 8'd0 && v_count == 7'd62) begin
                vram_req      <= 1'b1;
                vram_row_addr <= 5'd0;
            end
            // 2) 각 블록 행의 마지막 픽셀 라인(sub_y == 2)에서 다음 행(grid_y + 1) 프리페치
            else if (h_count == 8'd0 && pixel_y >= BOARD_Y_OFF && pixel_y < (BOARD_Y_OFF + 57) && sub_y == 2'd2) begin
                vram_req      <= 1'b1;
                vram_row_addr <= grid_y + 5'd1;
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

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pixel_data <= 1'b0;
        end else begin
            if (pixel_x >= (BOARD_X_OFF - 1) && pixel_x <= (BOARD_X_OFF + 30) &&
                pixel_y >= (BOARD_Y_OFF - 1) && pixel_y <= (BOARD_Y_OFF + 60)) begin
                if (pixel_x == (BOARD_X_OFF - 1) || pixel_x == (BOARD_X_OFF + 30) ||
                    pixel_y == (BOARD_Y_OFF - 1) || pixel_y == (BOARD_Y_OFF + 60)) begin
                    pixel_data <= 1'b1;
                end else begin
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
                pixel_data <= pixel_y[3'd0];
            end else begin
                pixel_data <= 1'b0;
            end
        end
    end

endmodule
