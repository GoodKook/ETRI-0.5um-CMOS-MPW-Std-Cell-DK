* ngspice functional testbench: DFFPOSX1
.lib '../models/05cmos_mosfet_corner.lib' TT
.include '../pex/DFFPOSX1.pex.spice'
VDD vdd 0 5
VSS vss 0 0
VCLK in_CLK 0 PWL(0 0 20n 0 20.3n 5 40n 5 40.3n 0 60n 0 60.3n 5 80n 5 80.3n 0 100n 0 100.3n 5 120n 5 120.3n 0 140n 0 140.3n 5 160n 5 160.3n 0 180n 0 180.3n 5 200n 5 200.3n 0 220n 0 220.3n 5 240n 5 240.3n 0 260n 0 260.3n 5)
VD in_D 0 PWL(0 5 20n 5 20.3n 5 40n 5 40.3n 0 60n 0 60.3n 0 80n 0 80.3n 5 100n 5 100.3n 5 120n 5 120.3n 5 140n 5 140.3n 5 160n 5 160.3n 0 180n 0 180.3n 0 200n 0 200.3n 0 220n 0 220.3n 0 240n 0 240.3n 5 260n 5 260.3n 5)
X1 in_D in_CLK vss vdd out_Q DFFPOSX1
CLQ out_Q 0 10f
.meas tran v_q_1 FIND v(out_Q) AT=39n
.meas tran v_q_3 FIND v(out_Q) AT=79n
.meas tran v_q_5 FIND v(out_Q) AT=119n
.meas tran v_q_7 FIND v(out_Q) AT=159n
.meas tran v_q_9 FIND v(out_Q) AT=199n
.meas tran v_q_11 FIND v(out_Q) AT=239n
.meas tran v_q_13 FIND v(out_Q) AT=279n
.tran 0.05n 280n
.end
