`timescale 1ns / 1ps

module tb_sdf_wrapper;
    // Input to DUT -----------------------------------
    reg     clk;
    reg     reset;
    reg     jump;
    reg     game_new;
    // Output from DUT -----------------------------------
    wire    v_sync;
    wire    pixel;
    wire    p_tick;
    wire    game_over;

    // P&R 완료된 게이트 레벨 넷리스트
    dino_run u_dut (
        .clk        (clk),
        .reset      (reset),
        .jump       (jump),
        .game_new   (game_new),
        .v_sync     (v_sync),
        .pixel      (pixel),
        .p_tick     (p_tick),
        .game_over  (game_over)
    );

    initial begin
`ifdef SDF_FILE
        $sdf_annotate(`SDF_FILE, u_dut, , "sdf_annotate.log", "MAXIMUM");
`endif
        $dumpfile("Sdino_run_verilog.vcd");
        $dumpvars(0, tb_sdf_wrapper);
        $vpi_cosim_start(
            clk,
            reset,
            jump,
            game_new,
            v_sync,
            pixel,
            p_tick,
            game_over);
    end

endmodule
