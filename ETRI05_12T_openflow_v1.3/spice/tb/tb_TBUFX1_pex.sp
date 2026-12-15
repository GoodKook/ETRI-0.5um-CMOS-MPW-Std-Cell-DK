* ngspice functional testbench: TBUFX1
.lib '../models/05cmos_mosfet_corner.lib' TT
.include '../pex/TBUFX1.pex.spice'
VDD vdd 0 5
VSS vss 0 0
VA in_A 0 PWL(0 0 20n 0 20.3n 0 40n 0 40.3n 5 60n 5 60.3n 5)
VEN in_EN 0 PWL(0 0 20n 0 20.3n 5 40n 5 40.3n 0 60n 0 60.3n 5)
X1 in_EN vss vdd in_A out_Y TBUFX1
CLY out_Y 0 10f
RZY out_Y mid 10k
VMID mid 0 2.5
.meas tran v_y_0 FIND v(out_Y) AT=19n
.meas tran v_y_1 FIND v(out_Y) AT=39n
.meas tran v_y_2 FIND v(out_Y) AT=59n
.meas tran v_y_3 FIND v(out_Y) AT=79n
.tran 0.05n 80n
.end
