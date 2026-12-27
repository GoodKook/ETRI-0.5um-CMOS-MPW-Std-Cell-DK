// ====================================================================
// 6. WRAPPER MODULE: tetris_game_system + spi_sram_slave 통합 래퍼
// ====================================================================
module tetris_spi_ram_wrapper #(
    parameter SRAM_ADDR_BITS = 6
)(
    input  wire        clk,
    input  wire        rst_n,

    input  wire        btn_up,
    input  wire        btn_down,
    input  wire        btn_left,
    input  wire        btn_right,

    output wire        v_sync,
    output wire        pixel_data,
    output wire        game_over,
    output wire [2:0]  cleared_lines,
    output wire        update_score,
    output wire        clk_o,

    output wire        dbg_spi_cs_n,
    output wire        dbg_spi_sck,
    output wire        dbg_spi_mosi,
    output wire        dbg_spi_miso
);

    wire w_spi_cs_n;
    wire w_spi_sck;
    wire w_spi_mosi;
    wire w_spi_miso;

    assign dbg_spi_cs_n = w_spi_cs_n;
    assign dbg_spi_sck  = w_spi_sck;
    assign dbg_spi_mosi = w_spi_mosi;
    assign dbg_spi_miso = w_spi_miso;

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
