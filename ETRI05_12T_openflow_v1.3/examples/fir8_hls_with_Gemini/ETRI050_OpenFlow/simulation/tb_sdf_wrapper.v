`timescale 1ns / 1ps

module tb_sdf_wrapper;
    reg         clk;
    reg         rst_n;
    reg         in_valid;
`ifdef IO_8BIT
    reg  [7:0]  x;
    wire [7:0]  y;
`else
    reg  [3:0]  x;
    wire [3:0]  y;
`endif
    wire        out_valid;

    // P&R 완료된 게이트 레벨 넷리스트
    fir8 u_dut (
        .clk       (clk),
        .rst_n     (rst_n),
        .in_valid  (in_valid),
        .x         (x),
        .out_valid (out_valid),
        .y         (y)
    );

    initial begin
`ifdef SDF_FILE
        $sdf_annotate(`SDF_FILE, u_dut, , "sdf_annotate.log", "MAXIMUM");
//`else
//        $sdf_annotate("../ETRI050_OpenFlow/results/fir8.sdf", u_dut, , "sdf_annotate.log", "MAXIMUM");
`endif
        $dumpfile("Sfir8_verilog.vcd");
        $dumpvars(0, tb_sdf_wrapper);
        $vpi_cosim_start(clk, rst_n, in_valid, x, out_valid, y);
    end
endmodule
