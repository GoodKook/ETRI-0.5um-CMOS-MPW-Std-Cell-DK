// ==================================================================
// 1. TOP MODULE: 외부 SPI 시리얼 RAM 연동 테트리스 통합 시스템
// ==================================================================
module tetris_game_system (
    input  wire        clk,          // 픽셀 클럭 (SPI SCK는 clk/2로 동작)
    input  wire        rst_n,        // 전체 시스템 리셋 (Active Low)

    // 외부 제어 버튼 (1클럭 동기 펄스)
    input  wire        btn_up,
    input  wire        btn_down,
    input  wire        btn_left,
    input  wire        btn_right,

    // 외부 SPI 시리얼 RAM 인터페이스 (4핀)
    output wire        spi_cs_n,
    output wire        spi_sck,
    output wire        spi_mosi,
    input  wire        spi_miso,

    // 래스터 스캔 비디오 인터페이스 출력
    output wire        v_sync,
    output wire        pixel_data,

    // 게임 상태 출력
    output wire        game_over,
    output wire [2:0]  cleared_lines,
    output wire        update_score,
    output wire        clk_o
);

    wire [3:0]  blk_x;
    wire [4:0]  blk_y;
    wire [15:0] tetromino_flat;
    wire        tick_i;

    assign v_sync = tick_i;
    assign clk_o  = ~clk;

    // 코어 엔진 <-> 아비터 신호
    wire        core_req;
    wire        core_we;
    wire [4:0]  core_row_addr;
    wire [9:0]  core_wdata;
    wire        core_active;

    // 비디오 스케일러 <-> 아비터 신호
    wire        vram_req;
    wire [4:0]  vram_row_addr;

    // 아비터 <-> SPI 컨트롤러 신호
    wire        spi_busy;
    wire        spi_done;
    wire [9:0]  spi_rdata;

    reg         arb_owner; // 0: Core Engine, 1: Video Scaler
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            arb_owner <= 1'b0;
        end else if (!spi_busy) begin
            if (core_req || core_active)
                arb_owner <= 1'b0; // 게임 로직 연산 우선 처리
            else if (vram_req)
                arb_owner <= 1'b1; // 화면 라인 프리페치 처리
        end
    end

    wire        mux_req      = arb_owner ? vram_req      : core_req;
    wire        mux_we       = arb_owner ? 1'b0          : core_we;
    wire [4:0]  mux_row_addr = arb_owner ? vram_row_addr : core_row_addr;
    wire [9:0]  mux_wdata    = core_wdata;

    wire        core_done    = (!arb_owner) && spi_done;
    wire        vram_done    = ( arb_owner) && spi_done;

    // --- [인스턴스 0] SPI 시리얼 RAM 컨트롤러 ---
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

    // --- [인스턴스 1] 테트리스 게임 코어 엔진 ---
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
        .current_block_x(blk_x),
        .current_block_y(blk_y),
        .tetromino_flat(tetromino_flat),
        .game_over(game_over),
        .cleared_lines(cleared_lines),
        .update_score(update_score)
    );

    // --- [인스턴스 2] 래스터 스캔 비디오 그래픽 스케일러 ---
    tetris_raster_scaler u_video_render (
        .clk(clk),
        .rst_n(rst_n),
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
