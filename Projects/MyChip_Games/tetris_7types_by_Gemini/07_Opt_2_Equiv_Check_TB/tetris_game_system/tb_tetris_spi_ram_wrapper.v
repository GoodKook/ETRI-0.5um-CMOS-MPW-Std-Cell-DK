`timescale 1ns / 1ps

module tb_tetris_spi_ram_wrapper;

    reg         clk;
    reg         rst_n;
    reg         btn_up;
    reg         btn_down;
    reg         btn_left;
    reg         btn_right;

    wire        v_sync;
    wire        pixel_data;
    wire        game_over;
    wire [2:0]  cleared_lines;
    wire        update_score;
    wire        clk_o;

    wire        dbg_spi_cs_n;
    wire        dbg_spi_sck;
    wire        dbg_spi_mosi;
    wire        dbg_spi_miso;

    localparam CLK_PERIOD = 40;
    initial clk = 1'b0;
    always #(CLK_PERIOD / 2) clk = ~clk;

    tetris_spi_ram_wrapper #(
        .SRAM_ADDR_BITS(6)
    ) dut (
        .clk           (clk),
        .rst_n         (rst_n),
        .btn_up        (btn_up),
        .btn_down      (btn_down),
        .btn_left      (btn_left),
        .btn_right     (btn_right),
        .v_sync        (v_sync),
        .pixel_data    (pixel_data),
        .game_over     (game_over),
        .cleared_lines (cleared_lines),
        .update_score  (update_score),
        .clk_o         (clk_o),
        .dbg_spi_cs_n  (dbg_spi_cs_n),
        .dbg_spi_sck   (dbg_spi_sck),
        .dbg_spi_mosi  (dbg_spi_mosi),
        .dbg_spi_miso  (dbg_spi_miso)
    );

    localparam IMG_W = 128;
    localparam IMG_H = 64;

    reg        frame_mem [0:(IMG_W * IMG_H)-1];
    integer    cap_x;
    integer    cap_y;
    integer    saved_frame_idx;
    integer    ppm_fd;
    integer    px, py;
    reg [8*32-1:0] ppm_filename;

    task save_ppm_frame;
        input integer f_idx;
        begin
            $sformat(ppm_filename, "frame_%03d.ppm", f_idx);
            ppm_fd = $fopen(ppm_filename, "w");
            if (ppm_fd != 0) begin
                $fwrite(ppm_fd, "P3\n%0d %0d\n255\n", IMG_W, IMG_H);
                for (py = 0; py < IMG_H; py = py + 1) begin
                    for (px = 0; px < IMG_W; px = px + 1) begin
                        if (frame_mem[py * IMG_W + px]) begin
                            $fwrite(ppm_fd, "220 250 255 ");
                        end else begin
                            $fwrite(ppm_fd, "15 20 35 ");
                        end
                    end
                    $fwrite(ppm_fd, "\n");
                end
                $fclose(ppm_fd);
            end
        end
    endtask

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cap_x           <= 0;
            cap_y           <= 0;
            saved_frame_idx <= 0;
        end else begin
            if (cap_x < IMG_W && cap_y < IMG_H) begin
                frame_mem[cap_y * IMG_W + cap_x] <= pixel_data;
            end

            if (v_sync) begin
                save_ppm_frame(saved_frame_idx);
                saved_frame_idx <= saved_frame_idx + 1;
                cap_x <= 0;
                cap_y <= 0;
            end else begin
                if (cap_x == IMG_W - 1) begin
                    cap_x <= 0;
                    if (cap_y < IMG_H - 1)
                        cap_y <= cap_y + 1;
                end else begin
                    cap_x <= cap_x + 1;
                end
            end
        end
    end

    task press_button;
        input [2:0] btn_sel;
        begin
            @(posedge v_sync);
            #1;
            case (btn_sel)
                3'd1: btn_left  = 1'b1;
                3'd2: btn_right = 1'b1;
                3'd3: btn_up    = 1'b1;
                3'd4: btn_down  = 1'b1;
            endcase
            @(posedge v_sync);
            #1;
            btn_left  = 1'b0;
            btn_right = 1'b0;
            btn_up    = 1'b0;
            btn_down  = 1'b0;
        end
    endtask

    integer r;
    reg [9:0] row_val;
    task dump_spi_ram_board;
        begin
            $display("--------------------------------------------------");
            $display("[Time %0t ns] SPI SRAM Board Dump (Row 0 ~ 19):", $time);
            for (r = 0; r < 20; r = r + 1) begin
                row_val = {dut.u_spi_sram_slave.mem[r*2 + 1][1:0], dut.u_spi_sram_slave.mem[r*2]};
                $display("  Row %2d : %010b (0x%03h)", r, row_val, row_val);
            end
            $display("--------------------------------------------------");
        end
    endtask

    integer frame_cnt;
    initial begin
        $dumpfile("tb_tetris_spi_ram_wrapper.vcd");
        $dumpvars(0, tb_tetris_spi_ram_wrapper);

        rst_n     = 1'b0;
        btn_up    = 1'b0;
        btn_down  = 1'b0;
        btn_left  = 1'b0;
        btn_right = 1'b0;

        #(CLK_PERIOD * 10);
        rst_n = 1'b1;

        repeat (2) @(posedge v_sync);

        press_button(3'd1);
        press_button(3'd3);
        repeat (18) press_button(3'd4);

        repeat (3) @(posedge v_sync);
        dump_spi_ram_board();

        press_button(3'd2);
        press_button(3'd2);
        repeat (18) press_button(3'd4);

        repeat (3) @(posedge v_sync);
        dump_spi_ram_board();

        frame_cnt = 0;
        btn_down  = 1'b1;
        while (!game_over && frame_cnt < 400) begin
            @(posedge v_sync);
            frame_cnt = frame_cnt + 1;
        end
        btn_down = 1'b0;

        repeat (2) @(posedge v_sync);
        dump_spi_ram_board();
        $finish;
    end

endmodule
