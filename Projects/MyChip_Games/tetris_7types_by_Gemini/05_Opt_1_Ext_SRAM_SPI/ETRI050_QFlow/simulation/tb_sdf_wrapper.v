`timescale 1ns / 1ps

module tb_sdf_wrapper;
    // Input to DUT -----------------------------------
    reg         clk;
    reg         rst_n;
    reg         btn_up;
    reg         btn_down;
    reg         btn_left;
    reg         btn_right;
    // Output from DUT -----------------------------------
    wire        v_sync;
    wire        pixel_data;
    wire        game_over;
    wire [2:0]  cleared_lines;
    wire        update_score;
    wire        clk_o;
    // SPI RAM -----------------------------------
    wire        spi_cs_n;
    wire        spi_sck;
    wire        spi_miso;
    wire        spi_mosi;

    // P&R 완료된 게이트 레벨 넷리스트
    tetris_game_system u_dut (
        // Input to DUT -----------------------------------
        .clk(clk),
        .rst_n(rst_n),
        .btn_up(btn_up),
        .btn_down(btn_down),
        .btn_left(btn_left),
        .btn_right(btn_right),
        // Output from DUT -----------------------------------
        .v_sync(v_sync),
        .pixel_data(pixel_data),
        .game_over(game_over),
        .cleared_lines(cleared_lines),
        .update_score(update_score),
        .clk_o(clk_o),
        // SPI RAM -----------------------------------
        .spi_cs_n(spi_cs_n),
        .spi_sck(spi_sck),
        .spi_miso(spi_miso),
        .spi_mosi(spi_mosi)
    );

    // SPI 시리얼 RAM 슬레이브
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

    initial begin
`ifdef SDF_FILE
        $sdf_annotate(`SDF_FILE, u_dut, , "sdf_annotate.log", "MAXIMUM");
`endif
        $dumpfile("Stetris_game_system_verilog.vcd");
        $dumpvars(0, tb_sdf_wrapper);
        $vpi_cosim_start(
            // Input to DUT -----------------------------------
            clk,
            rst_n,
            btn_up,
            btn_down,
            btn_left,
            btn_right,
            // Output from DUT -----------------------------------
            v_sync,
            pixel_data,
            game_over,
            cleared_lines,
            update_score,
            clk_o
        );
    end

endmodule
