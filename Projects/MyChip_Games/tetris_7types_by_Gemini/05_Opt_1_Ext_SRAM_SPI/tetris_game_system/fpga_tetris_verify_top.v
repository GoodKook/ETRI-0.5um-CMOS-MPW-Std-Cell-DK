// ==================================================================
// FPGA VERIFICATION TOP: 테트리스 시스템 + 내부 합성 SPI RAM 연결 래퍼
// ==================================================================
module fpga_tetris_verify_top (
    input  wire clk,         // FPGA 보드 시스템 클럭 (예: 27MHz / 50MHz)
    input  wire rst_n,

    // 온보드 버튼 입력
    input  wire btn_up,
    input  wire btn_down,
    input  wire btn_left,
    input  wire btn_right,

    // 디스플레이 및 상태 LED 출력
    output wire v_sync,
    output wire pixel_data,
    output wire game_over,
    output wire [2:0] cleared_lines,
    output wire update_score,
    output wire clk_o
);

    // 내부 SPI 연결 와이어 (외부 핀 대신 FPGA 내부 라우팅으로 검증)
    wire spi_cs_n;
    wire spi_sck;
    wire spi_mosi;
    wire spi_miso;

    // 1. 테트리스 게임 시스템 (DUT)
    tetris_game_system u_tetris_dut (
        .clk           (clk),
        .rst_n         (rst_n),
        .btn_up        (btn_up),
        .btn_down      (btn_down),
        .btn_left      (btn_left),
        .btn_right     (btn_right),
        .spi_cs_n      (spi_cs_n),
        .spi_sck       (spi_sck),
        .spi_mosi      (spi_mosi),
        .spi_miso      (spi_miso),
        .v_sync        (v_sync),
        .pixel_data    (pixel_data),
        .game_over     (game_over),
        .cleared_lines (cleared_lines),
        .update_score  (update_score),
        .clk_o         (clk_o)
    );

    // 2. 합성 가능한 SPI 시리얼 RAM 슬레이브
    spi_sram_slave #(
        .ADDR_BITS(6)        // 64 Bytes
    ) u_spi_ram_emu (
        .clk           (clk),
        .rst_n         (rst_n),
        .spi_cs_n      (spi_cs_n),
        .spi_sck       (spi_sck),
        .spi_mosi      (spi_mosi),
        .spi_miso      (spi_miso)
    );

endmodule
