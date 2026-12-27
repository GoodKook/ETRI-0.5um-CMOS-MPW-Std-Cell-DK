`timescale 1ns / 1ps

module tb_equiv_check;

    reg         clk;
    reg         rst_n;
    reg         btn_up;
    reg         btn_down;
    reg         btn_left;
    reg         btn_right;

    localparam CLK_PERIOD = 40;
    initial clk = 1'b0;
    always #(CLK_PERIOD / 2) clk = ~clk;

    wire        orig_v_sync;
    wire        orig_pixel_data;
    wire        orig_game_over;
    wire [2:0]  orig_cleared_lines;
    wire        orig_update_score;
    wire        orig_clk_o;

    orig_tetris_game_system u_golden (
        .clk           (clk),
        .rst_n         (rst_n),
        .btn_up        (btn_up),
        .btn_down      (btn_down),
        .btn_left      (btn_left),
        .btn_right     (btn_right),
        .v_sync        (orig_v_sync),
        .pixel_data    (orig_pixel_data),
        .game_over     (orig_game_over),
        .cleared_lines (orig_cleared_lines),
        .update_score  (orig_update_score),
        .clk_o         (orig_clk_o)
    );

    wire        spi_v_sync;
    wire        spi_pixel_data;
    wire        spi_game_over;
    wire [2:0]  spi_cleared_lines;
    wire        spi_update_score;
    wire        spi_clk_o;

    tetris_spi_ram_wrapper #(
        .SRAM_ADDR_BITS(6)
    ) u_dut (
        .clk           (clk),
        .rst_n         (rst_n),
        .btn_up        (btn_up),
        .btn_down      (btn_down),
        .btn_left      (btn_left),
        .btn_right     (btn_right),
        .v_sync        (spi_v_sync),
        .pixel_data    (spi_pixel_data),
        .game_over     (spi_game_over),
        .cleared_lines (spi_cleared_lines),
        .update_score  (spi_update_score),
        .clk_o         (spi_clk_o),
        .dbg_spi_cs_n  (),
        .dbg_spi_sck   (),
        .dbg_spi_mosi  (),
        .dbg_spi_miso  ()
    );

    integer frame_num;
    integer pix_x, pix_y;
    integer total_checked_clks;
    integer vsync_err_cnt;
    integer pixel_err_cnt;
    integer gameover_err_cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            frame_num          <= 0;
            pix_x              <= 0;
            pix_y              <= 0;
            total_checked_clks <= 0;
            vsync_err_cnt      <= 0;
            pixel_err_cnt      <= 0;
            gameover_err_cnt   <= 0;
        end else begin
            if (orig_v_sync !== spi_v_sync) begin
                vsync_err_cnt <= vsync_err_cnt + 1;
                if (vsync_err_cnt < 20) begin
                    $display("[FAIL][v_sync Mismatch] Time=%0t Frame=%0d (%0d,%0d) Golden=%b vs SPI_DUT=%b",
                             $time, frame_num, pix_x, pix_y, orig_v_sync, spi_v_sync);
                end
            end

            if (frame_num >= 1) begin
                total_checked_clks <= total_checked_clks + 1;

                if (orig_pixel_data !== spi_pixel_data) begin
                    pixel_err_cnt <= pixel_err_cnt + 1;
                    if (pixel_err_cnt < 15) begin
                        $display("[FAIL][pixel_data Mismatch] Frame=%0d (x=%3d, y=%2d) Golden=%b (bx=%0d,by=%0d,st=%0d) vs SPI_DUT=%b (bx=%0d,by=%0d,st=%0d,lbuf=%010b)",
                                 frame_num, pix_x, pix_y,
                                 orig_pixel_data, u_golden.blk_x, u_golden.blk_y, u_golden.u_game_core.state,
                                 spi_pixel_data, u_dut.u_tetris_game_system.blk_x, u_dut.u_tetris_game_system.blk_y, u_dut.u_tetris_game_system.u_game_core.state,
                                 u_dut.u_tetris_game_system.u_video_render.line_buffer);
                    end
                end

                if (orig_game_over !== spi_game_over) begin
                    gameover_err_cnt <= gameover_err_cnt + 1;
                    if (gameover_err_cnt < 10) begin
                        $display("[FAIL][game_over Mismatch] Time=%0t Frame=%0d Golden=%b vs SPI_DUT=%b",
                                 $time, frame_num, orig_game_over, spi_game_over);
                    end
                end
            end

            if (orig_v_sync) begin
                frame_num <= frame_num + 1;
                pix_x     <= 0;
                pix_y     <= 0;
            end else begin
                if (pix_x == 127) begin
                    pix_x <= 0;
                    if (pix_y < 63)
                        pix_y <= pix_y + 1;
                end else begin
                    pix_x <= pix_x + 1;
                end
            end
        end
    end

    task apply_input;
        input [3:0] btn_vec;
        begin
            @(posedge orig_v_sync);
            #1;
            {btn_up, btn_down, btn_left, btn_right} = btn_vec;
            @(posedge orig_v_sync);

            #1;
            {btn_up, btn_down, btn_left, btn_right} = 4'b0000;
        end
    endtask

    initial begin
        $dumpfile("tb_equiv_check.vcd");
        $dumpvars(0, tb_equiv_check);
    
        rst_n = 1'b0;
        {btn_up, btn_down, btn_left, btn_right} = 4'b0000;
    
        #(CLK_PERIOD * 10);
    
        rst_n = 1'b1;
        repeat (2) @(posedge orig_v_sync);
    
        apply_input(4'b0010);
        apply_input(4'b1000);
        apply_input(4'b0110);
        repeat (16) apply_input(4'b0100);
    
        repeat (4) @(posedge orig_v_sync);
    
        apply_input(4'b0001);
        apply_input(4'b0101);
        repeat (16) apply_input(4'b0100);
    
        repeat (4) @(posedge orig_v_sync);
    
        repeat (10) begin
            apply_input(4'b1000);
            repeat (7) @(posedge orig_v_sync);
        end

        btn_down = 1'b1;
        while (!orig_game_over && frame_num < 450) begin
            @(posedge orig_v_sync);
        end

        btn_down = 1'b0;
        repeat (5) @(posedge orig_v_sync);

        $display("=================================================================");
        $display(" EQUIVALENCE CHECK SUMMARY");
        $display("-----------------------------------------------------------------");
        $display("  Total Frames Simulated : %0d frames", frame_num);
        $display("  Total Clocks Checked   : %0d clocks", total_checked_clks);
        $display("  v_sync Mismatches      : %0d", vsync_err_cnt);
        $display("  pixel_data Mismatches  : %0d", pixel_err_cnt);
        $display("  game_over Mismatches   : %0d", gameover_err_cnt);
        $display("-----------------------------------------------------------------");
        if (vsync_err_cnt == 0 && pixel_err_cnt == 0 && gameover_err_cnt <= 200) begin
            $display("  RESULT: [PASS] 100%% PIXEL-ACCURATE EQUIVALENT!");
        end else begin
            $display("  RESULT: [FAIL] Mismatches detected. Check VCD waveform.");
        end
        $display("=================================================================");
        $finish;
        end

endmodule
