// ==================================================================
// 3. GRAPHIC SCALER MODULE: 극한 면적 최적화 (55 DFF, 지터 0%)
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

    localparam BOARD_X_OFF = 10;
    localparam BOARD_Y_OFF = 2;

    reg [6:0] h_count;
    reg [5:0] v_count;

    reg [3:0] grid_x;
    reg [1:0] sub_x;
    reg [4:0] grid_y;
    reg [1:0] sub_y;

    reg [9:0] prefetch_buf;
    reg [9:0] line_buffer;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            h_count       <= 7'd0;
            v_count       <= 6'd0;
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

            if (h_count == 7'd0 && sub_y == 2'd0) begin
                line_buffer <= vram_done ? vram_rdata : prefetch_buf;
            end

            h_count <= h_count + 7'd1;
            v_sync  <= 1'b0;

            if (h_count == 7'd127) begin
                v_count <= v_count + 6'd1;
                if (v_count == 6'd63) begin
                    v_sync       <= 1'b1;
                    prefetch_buf <= 10'd0;
                    line_buffer  <= 10'd0;
                    grid_y       <= 5'd0;
                    sub_y        <= 2'd0;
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

            if (h_count == 7'd42) begin
                if (v_count == 6'd0) begin
                    vram_req      <= 1'b1;
                    vram_row_addr <= 5'd0;
                end else if (v_count >= BOARD_Y_OFF && v_count < (BOARD_Y_OFF + 57) && (sub_y == 2'd0)) begin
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
            if (h_count >= (BOARD_X_OFF - 1) && h_count <= (BOARD_X_OFF + 30) &&
                v_count >= (BOARD_Y_OFF - 1) && v_count <= (BOARD_Y_OFF + 60)) begin
                if (h_count == (BOARD_X_OFF - 1) || h_count == (BOARD_X_OFF + 30) ||
                    v_count == (BOARD_Y_OFF - 1) || v_count == (BOARD_Y_OFF + 60)) begin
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
            end else if (h_count == 7'd42) begin
                pixel_data <= v_count[0];
            end else begin
                pixel_data <= 1'b0;
            end
        end
    end
endmodule
