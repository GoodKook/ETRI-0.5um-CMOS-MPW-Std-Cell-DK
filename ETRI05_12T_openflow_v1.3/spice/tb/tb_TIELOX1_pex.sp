* ngspice functional testbench: TIELOX1
.lib '../models/05cmos_mosfet_corner.lib' TT
.include '../pex/TIELOX1.pex.spice'
VDD vdd 0 5
VSS vss 0 0
X1 vss vdd out_Y TIELOX1
CLY out_Y 0 10f
.meas tran v_y_0 FIND v(out_Y) AT=19n
.meas tran v_y_1 FIND v(out_Y) AT=39n
.tran 0.05n 40n
.end
