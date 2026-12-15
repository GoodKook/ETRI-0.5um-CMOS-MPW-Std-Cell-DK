* ngspice functional testbench: CLKBUFX2
.lib '../models/05cmos_mosfet_corner.lib' TT
.include '../pex/CLKBUFX2.pex.spice'
VDD vdd 0 5
VSS vss 0 0
VA in_A 0 PWL(0 0 20n 0 20.3n 5)
X1 in_A vss vdd out_Y CLKBUFX2
CLY out_Y 0 10f
.meas tran v_y_0 FIND v(out_Y) AT=19n
.meas tran v_y_1 FIND v(out_Y) AT=39n
.tran 0.05n 40n
.end
