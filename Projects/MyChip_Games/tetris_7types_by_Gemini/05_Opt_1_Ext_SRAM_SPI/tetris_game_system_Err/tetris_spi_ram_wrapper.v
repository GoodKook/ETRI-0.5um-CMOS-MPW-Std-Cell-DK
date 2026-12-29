// ==================================================================
// WRAPPER MODULE: tetris_game_system + spi_sram_slave 통합 래퍼
// ==================================================================
module tetris_spi_ram_wrapper #(
    parameter SRAM_ADDR_BITS = 6   // 2^6 = 64 Bytes (20행 x 2바이트 = 40 Bytes 수용)
)(
    input  wire        clk,           // 시스템 클럭
    input  wire        rst_n,         // Active-Low 리셋

    // 사용자 입력 버튼
    input  wire        btn_up,
    input  wire        btn_down,
    input  wire        btn_left,
    input  wire        btn_right,

    // 비디오 및 게임 상태 출력
    output wire        v_sync,
    output wire        pixel_data,
    output wire        game_over,
    output wire [2:0]  cleared_lines,
    output wire        update_score,
    output wire        clk_o,

    // SPI 통신 파형 관찰용 모니터 출력 (필요 없으면 상위에서 미연결 처리)
    output wire        dbg_spi_cs_n,
    output wire        dbg_spi_sck,
    output wire        dbg_spi_mosi,
    output wire        dbg_spi_miso
);

    // 내부 SPI 연결 와이어
    wire w_spi_cs_n;
    wire w_spi_sck;
    wire w_spi_mosi;
    wire w_spi_miso;

    // 디버그 모니터링 핀 매핑
    assign dbg_spi_cs_n = w_spi_cs_n;
    assign dbg_spi_sck  = w_spi_sck;
    assign dbg_spi_mosi = w_spi_mosi;
    assign dbg_spi_miso = w_spi_miso;

    // ----------------------------------------------------------------
    // 1. 테트리스 게임 시스템 인스턴스 (Master)
    // ----------------------------------------------------------------
    tetris_game_system u_tetris_game_system (
        .clk           (clk),
        .rst_n         (rst_n),
        .btn_up        (btn_up),
        .btn_down      (btn_down),
        .btn_left      (btn_left),
        .btn_right     (btn_right),
        .spi_cs_n      (w_spi_cs_n),
        .spi_sck       (w_spi_sck),
        .spi_mosi      (w_spi_mosi),
        .spi_miso      (w_spi_miso),
        .v_sync        (v_sync),
        .pixel_data    (pixel_data),
        .game_over     (game_over),
        .cleared_lines (cleared_lines),
        .update_score  (update_score),
        .clk_o         (clk_o)
    );

    // ----------------------------------------------------------------
    // 2. 합성 가능한 SPI 시리얼 SRAM 슬레이브 인스턴스 (Slave)
    // ----------------------------------------------------------------
    spi_sram_slave #(
        .ADDR_BITS     (SRAM_ADDR_BITS)
    ) u_spi_sram_slave (
        .clk           (clk),
        .rst_n         (rst_n),
        .spi_cs_n      (w_spi_cs_n),
        .spi_sck       (w_spi_sck),
        .spi_mosi      (w_spi_mosi),
        .spi_miso      (w_spi_miso)
    );

endmodule
