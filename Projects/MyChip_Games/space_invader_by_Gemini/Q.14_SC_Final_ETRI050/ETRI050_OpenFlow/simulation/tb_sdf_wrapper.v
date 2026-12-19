`timescale 1ns / 1ps

module tb_sdf_wrapper;
    reg         clk;
    reg         rst_n;
    reg         btn_left;
    reg         btn_right;
    reg         btn_fire;

    wire        clk_o;
    wire        v_sync;
    wire        lcd_data;

    // P&R 완료된 게이트 레벨 넷리스트
    space_invaders_engine_glcd u_dut (
        .clk       (clk),
        .rst_n     (rst_n),
        .btn_left  (btn_left),
        .btn_right (btn_right),
        .btn_fire  (btn_fire),
        .clk_o     (clk_o),
        .v_sync    (v_sync),
        .lcd_data  (lcd_data)
    );

    initial begin
`ifdef SDF_FILE
        $sdf_annotate(`SDF_FILE, u_dut, , "sdf_annotate.log", "MAXIMUM");
`endif
        $dumpfile("Sfir8_verilog.vcd");
        $dumpvars(0, tb_sdf_wrapper);
        $vpi_cosim_start(
            clk,
            rst_n,
            btn_left,
            btn_right,
            btn_fire,
            clk_o,
            v_sync,
            lcd_data);
    end

endmodule
