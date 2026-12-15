* ngspice functional testbench: LATCHX1
.lib '../models/05cmos_mosfet_corner.lib' TT
.include '../pex/LATCHX1.pex.spice'
VDD vdd 0 5
VSS vss 0 0
VCLK in_CLK 0 PWL(0 5 20n 5 20.3n 5 40n 5 40.3n 0 60n 0 60.3n 5 80n 5 80.3n 0 100n 0 100.3n 0 120n 0 120.3n 5 140n 5 140.3n 0)
VD in_D 0 PWL(0 5 20n 5 20.3n 0 40n 0 40.3n 0 60n 0 60.3n 5 80n 5 80.3n 5 100n 5 100.3n 0 120n 0 120.3n 0 140n 0 140.3n 5)
X1 in_D in_CLK out_Q vss vdd LATCHX1
CLQ out_Q 0 10f
.meas tran v_q_0 FIND v(out_Q) AT=19n
.meas tran v_q_1 FIND v(out_Q) AT=39n
.meas tran v_q_2 FIND v(out_Q) AT=59n
.meas tran v_q_3 FIND v(out_Q) AT=79n
.meas tran v_q_4 FIND v(out_Q) AT=99n
.meas tran v_q_5 FIND v(out_Q) AT=119n
.meas tran v_q_6 FIND v(out_Q) AT=139n
.meas tran v_q_7 FIND v(out_Q) AT=159n
.tran 0.05n 160n
.end
