* ngspice functional testbench: XNOR2X1
.lib '../models/05cmos_mosfet_corner.lib' TT
.include '../pex/XNOR2X1.pex.spice'
VDD vdd 0 5
VSS vss 0 0
VA in_A 0 PWL(0 0 20n 0 20.3n 0 40n 0 40.3n 5 60n 5 60.3n 5)
VB in_B 0 PWL(0 0 20n 0 20.3n 5 40n 5 40.3n 0 60n 0 60.3n 5)
X1 in_A out_Y in_B vss vdd XNOR2X1
CLY out_Y 0 10f
.meas tran v_y_0 FIND v(out_Y) AT=19n
.meas tran v_y_1 FIND v(out_Y) AT=39n
.meas tran v_y_2 FIND v(out_Y) AT=59n
.meas tran v_y_3 FIND v(out_Y) AT=79n
.tran 0.05n 80n
.end
