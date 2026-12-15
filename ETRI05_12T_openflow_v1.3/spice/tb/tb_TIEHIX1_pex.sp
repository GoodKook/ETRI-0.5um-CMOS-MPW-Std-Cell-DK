* ngspice functional testbench: TIEHIX1
.lib '../models/05cmos_mosfet_corner.lib' TT
.include '../pex/TIEHIX1.pex.spice'
VDD vdd 0 5
VSS vss 0 0
X1 vss vdd out_Y TIEHIX1
CLY out_Y 0 10f
.meas tran v_y_0 FIND v(out_Y) AT=19n
.meas tran v_y_1 FIND v(out_Y) AT=39n
.tran 0.05n 40n
.end
