* ngspice functional testbench: DFFSRX1
.lib '../models/05cmos_mosfet_corner.lib' TT
.include '../pex/DFFSRX1.pex.spice'
VDD vdd 0 5
VSS vss 0 0
VCLK in_CLK 0 PWL(0 0 20n 0 20.3n 0 40n 0 40.3n 0 60n 0 60.3n 0 80n 0 80.3n 0 100n 0 100.3n 0 120n 0 120.3n 0 140n 0 140.3n 5 160n 5 160.3n 0 180n 0 180.3n 5 200n 5 200.3n 0 220n 0 220.3n 5 240n 5 240.3n 0 260n 0 260.3n 5 280n 5 280.3n 0 300n 0 300.3n 5 320n 5 320.3n 0 340n 0 340.3n 5 360n 5 360.3n 0 380n 0 380.3n 5)
VD in_D 0 PWL(0 5 20n 5 20.3n 5 40n 5 40.3n 0 60n 0 60.3n 0 80n 0 80.3n 5 100n 5 100.3n 5 120n 5 120.3n 5 140n 5 140.3n 5 160n 5 160.3n 0 180n 0 180.3n 0 200n 0 200.3n 5 220n 5 220.3n 5 240n 5 240.3n 5 260n 5 260.3n 5 280n 5 280.3n 0 300n 0 300.3n 0 320n 0 320.3n 0 340n 0 340.3n 0 360n 0 360.3n 5 380n 5 380.3n 5)
VR in_R 0 PWL(0 0 20n 0 20.3n 5 40n 5 40.3n 5 60n 5 60.3n 5 80n 5 80.3n 0 100n 0 100.3n 5 120n 5 120.3n 5 140n 5 140.3n 5 160n 5 160.3n 5 180n 5 180.3n 5 200n 5 200.3n 5 220n 5 220.3n 5 240n 5 240.3n 5 260n 5 260.3n 5 280n 5 280.3n 5 300n 5 300.3n 5 320n 5 320.3n 5 340n 5 340.3n 5 360n 5 360.3n 5 380n 5 380.3n 5)
VS in_S 0 PWL(0 5 20n 5 20.3n 5 40n 5 40.3n 0 60n 0 60.3n 5 80n 5 80.3n 0 100n 0 100.3n 5 120n 5 120.3n 5 140n 5 140.3n 5 160n 5 160.3n 5 180n 5 180.3n 5 200n 5 200.3n 5 220n 5 220.3n 5 240n 5 240.3n 5 260n 5 260.3n 5 280n 5 280.3n 5 300n 5 300.3n 5 320n 5 320.3n 5 340n 5 340.3n 5 360n 5 360.3n 5 380n 5 380.3n 5)
X1 in_CLK in_D in_S in_R vdd vss out_Q DFFSRX1
CLQ out_Q 0 10f
.meas tran v_q_0 FIND v(out_Q) AT=19n
.meas tran v_q_1 FIND v(out_Q) AT=39n
.meas tran v_q_2 FIND v(out_Q) AT=59n
.meas tran v_q_3 FIND v(out_Q) AT=79n
.meas tran v_q_4 FIND v(out_Q) AT=99n
.meas tran v_q_7 FIND v(out_Q) AT=159n
.meas tran v_q_9 FIND v(out_Q) AT=199n
.meas tran v_q_11 FIND v(out_Q) AT=239n
.meas tran v_q_13 FIND v(out_Q) AT=279n
.meas tran v_q_15 FIND v(out_Q) AT=319n
.meas tran v_q_17 FIND v(out_Q) AT=359n
.meas tran v_q_19 FIND v(out_Q) AT=399n
.tran 0.05n 400n
.end
