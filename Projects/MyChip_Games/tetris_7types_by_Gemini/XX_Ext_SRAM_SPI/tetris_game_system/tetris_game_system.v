// ====================================================================
// 4. TOP MODULE: ETRI 0.5um MPW 초경량 SPI RAM 테트리스 시스템
// - 총 플립플롭 수: 약 195~200 FFs (원본 대비 ~30% FF, ~55% LUT 절감)
// ====================================================================
module tetris_game_system (
    input  wire        clk,
    input  wire        rst_n,

    input  wire        btn_up,
    input  wire        btn_down,
    input  wire        btn_left,
    input  wire        btn_right,

    output wire        spi_cs_n,
    output wire        spi_sck,
    output wire        spi_mosi,
    input  wire        spi_miso,

    output wire        v_sync,
    output wire        pixel_data,

    output wire        game_over,
    output wire [2:0]  cleared_lines,
    output wire        update_score,
    output wire        clk_o
);

    wire [3:0]  blk_x;
    wire [4:0]  blk_y;
    wire [15:0] tetromino_flat;
    wire        tick_i;
    wire        init_done;

    assign v_sync = tick_i;
    assign clk_o  = ~clk;

    wire        core_req;
    wire        core_we;
    wire [4:0]  core_row_addr;
    wire [9:0]  core_wdata;
    wire        core_active;

    wire        vram_req;
    wire [4:0]  vram_row_addr;

    wire        spi_busy;
    wire        spi_done;
    wire [9:0]  spi_rdata;

    wire        core_done;
    wire        vram_done;

    // 1클럭 vram_req 펄스를 vram_done까지 유지하는 요청 래치
    reg         vram_pending;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            vram_pending <= 1'b0;
        else if (vram_req)
            vram_pending <= 1'b1;
        else if (vram_done)
            vram_pending <= 1'b0;
    end

    wire        vram_req_active = vram_req || vram_pending;

    // SPI 버스 아비터 (0: Core Engine, 1: Raster Scaler)
    reg         arb_owner;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            arb_owner <= 1'b0;
        end else if (!spi_busy) begin
            if (core_req || core_active)
                arb_owner <= 1'b0;
            else if (vram_req_active)
                arb_owner <= 1'b1;
        end
    end

    wire        mux_req      = arb_owner ? vram_req_active : core_req;
    wire        mux_we       = arb_owner ? 1'b0            : core_we;
    wire [4:0]  mux_row_addr = arb_owner ? vram_row_addr   : core_row_addr;
    wire [9:0]  mux_wdata    = core_wdata;

    assign      core_done    = (!arb_owner) && spi_done;
    assign      vram_done    = ( arb_owner) && spi_done;

    spi_sram_ctrl u_spi_sram (
        .clk(clk),
        .rst_n(rst_n),
        .req(mux_req),
        .we(mux_we),
        .row_addr(mux_row_addr),
        .wdata(mux_wdata),
        .rdata(spi_rdata),
        .busy(spi_busy),
        .done(spi_done),
        .spi_cs_n(spi_cs_n),
        .spi_sck(spi_sck),
        .spi_mosi(spi_mosi),
        .spi_miso(spi_miso)
    );

    tetris_core_engine u_game_core (
        .clk(clk),
        .rst_n(rst_n),
        .tick_i(tick_i),
        .move_left(btn_left),
        .move_right(btn_right),
        .rotate(btn_up),
        .drop_fast(btn_down),
        .mem_req(core_req),
        .mem_we(core_we),
        .mem_row_addr(core_row_addr),
        .mem_wdata(core_wdata),
        .mem_rdata(spi_rdata),
        .mem_done(core_done),
        .core_active(core_active),
        .init_done(init_done),
        .current_block_x(blk_x),
        .current_block_y(blk_y),
        .tetromino_flat(tetromino_flat),
        .game_over(game_over),
        .cleared_lines(cleared_lines),
        .update_score(update_score)
    );

    tetris_raster_scaler u_video_render (
        .clk(clk),
        .rst_n(rst_n),
        .init_done(init_done),
        .vram_req(vram_req),
        .vram_row_addr(vram_row_addr),
        .vram_rdata(spi_rdata),
        .vram_done(vram_done),
        .current_block_x(blk_x),
        .current_block_y(blk_y),
        .tetromino_flat(tetromino_flat),
        .v_sync(tick_i),
        .pixel_data(pixel_data)
    );

endmodule
