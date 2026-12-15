* ngspice functional testbench: NAND3X1
.lib '../models/05cmos_mosfet_corner.lib' TT
.include '../pex/NAND3X1.pex.spice'
VDD vdd 0 5
VSS vss 0 0
VA in_A 0 PWL(0 0 20n 0 20.3n 0 40n 0 40.3n 0 60n 0 60.3n 0 80n 0 80.3n 5 100n 5 100.3n 5 120n 5 120.3n 5 140n 5 140.3n 5)
VB in_B 0 PWL(0 0 20n 0 20.3n 0 40n 0 40.3n 5 60n 5 60.3n 5 80n 5 80.3n 0 100n 0 100.3n 0 120n 0 120.3n 5 140n 5 140.3n 5)
VC in_C 0 PWL(0 0 20n 0 20.3n 5 40n 5 40.3n 0 60n 0 60.3n 5 80n 5 80.3n 0 100n 0 100.3n 5 120n 5 120.3n 0 140n 0 140.3n 5)
X1 in_A in_B out_Y in_C vss vdd NAND3X1
CLY out_Y 0 10f
.meas tran v_y_0 FIND v(out_Y) AT=19n
.meas tran v_y_1 FIND v(out_Y) AT=39n
.meas tran v_y_2 FIND v(out_Y) AT=59n
.meas tran v_y_3 FIND v(out_Y) AT=79n
.meas tran v_y_4 FIND v(out_Y) AT=99n
.meas tran v_y_5 FIND v(out_Y) AT=119n
.meas tran v_y_6 FIND v(out_Y) AT=139n
.meas tran v_y_7 FIND v(out_Y) AT=159n
.tran 0.05n 160n
.end
