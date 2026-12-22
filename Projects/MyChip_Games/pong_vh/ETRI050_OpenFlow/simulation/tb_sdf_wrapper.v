`timescale 1ns / 1ps

module tb_sdf_wrapper;
    // Input to DUT -----------------------------------
    reg     clk;
    reg     reset;
    reg     btn_up;
    reg     btn_down;
    reg     btn_left;
    reg     btn_right;
    reg     game_new;
    // Output from DUT -----------------------------------
    wire    v_sync;
    wire    pixel;
    wire    p_tick;
    wire    game_over;

    // P&R 완료된 게이트 레벨 넷리스트
    pong_vh u_dut (
        .clk            (clk),
        .reset          (reset),
        .btn_up         (btn_up),
        .btn_down       (btn_down),
        .btn_left       (btn_left),
        .btn_right      (btn_right),
        .game_new       (game_new),
        .v_sync         (v_sync),
        .pixel          (pixel),
        .p_tick         (p_tick),
        .game_over      (game_over)
    );

    initial begin
`ifdef SDF_FILE
        $sdf_annotate(`SDF_FILE, u_dut, , "sdf_annotate.log", "MAXIMUM");
`endif
        $dumpfile("Spong_vh_verilog.vcd");
        $dumpvars(0, tb_sdf_wrapper);
        $vpi_cosim_start(
            clk,
            reset,
            btn_up,
            btn_down,
            btn_left,
            btn_right,
            game_new,
            v_sync,
            pixel,
            p_tick,
            game_over);
    end

endmodule
