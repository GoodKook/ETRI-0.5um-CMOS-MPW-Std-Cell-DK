//=======================================================================
// Co-Simulation of SystemC VPI+iVerilog
// Project: Dino Run game example step-by-step
// Filename: fir8_TB.v
// Purpose: Verilog Testbench
// Author: GoodKook, goodkook@gmail.com
//

`timescale 1ns/1ps

module fir8_TB;

    // from SystemC TB to DUT's input ports
    reg         clk;
    reg         rst_n;
    reg         in_valid;
    reg [3:0]   x;
    // from DUT's output ports to SystemC TB
    reg         out_valid;
    reg [3:0]   y;

    fir8 u_fir8(
        .clk(clk),
        .rst_n(rst_n),
        .in_valid(in_valid),
        .x(x),
        .out_valid(out_valid),
        .y(y));

    //------------------------------------------
    parameter CLOCK_PERIOD=100;
    reg sync_sc;
    reg end_of_sim;
    initial begin: Trigger_SystemC_TB
        sync_sc = 0;
        end_of_sim = 0;
        forever begin
            #0 sync_sc = 1;
            #CLOCK_PERIOD  sync_sc = 0;
        end
    end

    //------------------------------------------
    // Testbench Positional Connection
    // See sc_fir8_tb_tf() in "vpi_stub.cpp"
    initial begin
        $display("Icarus Verilog started");
        $dumpfile("fir8_TB.vcd");
        $dumpvars(2, u_fir8);

//`ifdef SDF_FILE
//        $sdf_annotate(`SDF_FILE, u_dut);
//`else
        $sdf_annotate("../pnr/fir8.sdf", u_fir8);
//`endif
        $sc_fir8_tb(
            // Simulation control from SC-TB
            sync_sc, // Trigger SystemC TB
            end_of_sim,
            // from SystemC TB to DUT's input ports
            clk,
            rst_n,
            in_valid,
            x,
            // from DUT's output ports to SystemC TB
            out_valid,
            y);
    end

    always @(end_of_sim)
    if (end_of_sim)
        $finish;

endmodule
