// ==================================================================
// 3. GRAPHIC SCALER MODULE: 342-Clock 여유 프리페치 (지터 0% 보장)
// ==================================================================
module tetris_raster_scaler (
    input  wire               clk,
    input  wire               rst_n,

    output reg                vram_req,
    output reg         [4:0]  vram_row_addr,
    input  wire        [9:0]  vram_rdata,
    input  wire               vram_done,

    input  wire signed [4:0]  current_block_x,
    input  wire        [4:0]  current_block_y,
    input  wire        [15:0] tetromino_flat,
    output reg                v_sync,
    output reg                pixel_data
);

    localparam H_ACTIVE    = 128;
    localparam V_ACTIVE    = 64;
    localparam BOARD_X_OFF = 10;
    localparam BOARD_Y_OFF = 2;

    reg [7:0] h_count;
    reg [6:0] v_count;

    reg [3:0] grid_x;
    reg [1:0] sub_x;
    reg [4:0] grid_y;
    reg [1:0] sub_y;

    reg [9:0] prefetch_buf;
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
            prefetch_buf  <= 10'd0;
            line_buffer   <= 10'd0;
        end else begin
            if (vram_done) begin
                vram_req     <= 1'b0;
                prefetch_buf <= vram_rdata;
            end

            // 오직 새로운 격자 행이 시작되는 순간(h_count == 0 && sub_y == 0)에만 스캔 버퍼 갱신
            if (h_count == 8'd0 && sub_y == 2'd0) begin
                line_buffer <= vram_done ? vram_rdata : prefetch_buf;
            end

            if (h_count == H_ACTIVE - 1) begin
                h_count <= 8'd0;
                if (v_count == V_ACTIVE - 1) begin
                    v_count      <= 7'd0;
                    v_sync       <= 1'b1;
                    prefetch_buf <= 10'd0;
                    line_buffer  <= 10'd0;
                end else begin
                    v_count <= v_count + 7'd1;
                    v_sync  <= 1'b0;
                end
            end else begin
                h_count <= h_count + 8'd1;
                v_sync  <= 1'b0;
            end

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

            // [핵심 수정] sub_y == 0, h_count == 42에서 다음 격자 행(grid_y + 1) 요청
            // 다음 격자 시작(sub_y == 0, h_count == 0)까지 342클럭 확보 -> 코어 트랜잭션 1개(160클럭) 대기 후에도 100% 완료!
            if (h_count == 8'd42) begin
                if (pixel_y == 6'd0) begin
                    vram_req      <= 1'b1;
                    vram_row_addr <= 5'd0;
                end else if (pixel_y >= BOARD_Y_OFF && pixel_y < (BOARD_Y_OFF + 57) && (sub_y == 2'd0)) begin
                    vram_req      <= 1'b1;
                    vram_row_addr <= grid_y + 5'd1;
                end
            end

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

    wire signed [5:0] s_grid_x      = {2'b00, grid_x};
    wire signed [5:0] diff_x        = s_grid_x - {current_block_x[4], current_block_x};
    wire        [1:0] block_inner_x = diff_x[1:0];
    wire        [1:0] block_inner_y = grid_y - current_block_y;
    wire        [3:0] flat_bit_idx  = {block_inner_x, block_inner_y};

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
                    end else if ((diff_x >= 6'sd0) && (diff_x < 6'sd4) &&
                                 (grid_y >= current_block_y) && (grid_y < (current_block_y + 4))) begin
                        pixel_data <= tetromino_flat[flat_bit_idx];
                    end else begin
                        pixel_data <= 1'b0;
                    end
                end
            end else if (pixel_x == 42) begin
                pixel_data <= pixel_y[0];
            end else begin
                pixel_data <= 1'b0;
            end
        end
    end
endmodule
