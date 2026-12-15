* ngspice functional testbench: AOI22X1
.lib '../models/05cmos_mosfet_corner.lib' TT
.include '../pex/AOI22X1.pex.spice'
VDD vdd 0 5
VSS vss 0 0
VA in_A 0 PWL(0 0 20n 0 20.3n 0 40n 0 40.3n 0 60n 0 60.3n 0 80n 0 80.3n 0 100n 0 100.3n 0 120n 0 120.3n 0 140n 0 140.3n 0 160n 0 160.3n 5 180n 5 180.3n 5 200n 5 200.3n 5 220n 5 220.3n 5 240n 5 240.3n 5 260n 5 260.3n 5 280n 5 280.3n 5 300n 5 300.3n 5)
VB in_B 0 PWL(0 0 20n 0 20.3n 0 40n 0 40.3n 0 60n 0 60.3n 0 80n 0 80.3n 5 100n 5 100.3n 5 120n 5 120.3n 5 140n 5 140.3n 5 160n 5 160.3n 0 180n 0 180.3n 0 200n 0 200.3n 0 220n 0 220.3n 0 240n 0 240.3n 5 260n 5 260.3n 5 280n 5 280.3n 5 300n 5 300.3n 5)
VC in_C 0 PWL(0 0 20n 0 20.3n 0 40n 0 40.3n 5 60n 5 60.3n 5 80n 5 80.3n 0 100n 0 100.3n 0 120n 0 120.3n 5 140n 5 140.3n 5 160n 5 160.3n 0 180n 0 180.3n 0 200n 0 200.3n 5 220n 5 220.3n 5 240n 5 240.3n 0 260n 0 260.3n 0 280n 0 280.3n 5 300n 5 300.3n 5)
VD in_D 0 PWL(0 0 20n 0 20.3n 5 40n 5 40.3n 0 60n 0 60.3n 5 80n 5 80.3n 0 100n 0 100.3n 5 120n 5 120.3n 0 140n 0 140.3n 5 160n 5 160.3n 0 180n 0 180.3n 5 200n 5 200.3n 0 220n 0 220.3n 5 240n 5 240.3n 0 260n 0 260.3n 5 280n 5 280.3n 0 300n 0 300.3n 5)
X1 in_A in_C in_B vdd out_Y in_D vss AOI22X1
CLY out_Y 0 10f
.meas tran v_y_0 FIND v(out_Y) AT=19n
.meas tran v_y_1 FIND v(out_Y) AT=39n
.meas tran v_y_2 FIND v(out_Y) AT=59n
.meas tran v_y_3 FIND v(out_Y) AT=79n
.meas tran v_y_4 FIND v(out_Y) AT=99n
.meas tran v_y_5 FIND v(out_Y) AT=119n
.meas tran v_y_6 FIND v(out_Y) AT=139n
.meas tran v_y_7 FIND v(out_Y) AT=159n
.meas tran v_y_8 FIND v(out_Y) AT=179n
.meas tran v_y_9 FIND v(out_Y) AT=199n
.meas tran v_y_10 FIND v(out_Y) AT=219n
.meas tran v_y_11 FIND v(out_Y) AT=239n
.meas tran v_y_12 FIND v(out_Y) AT=259n
.meas tran v_y_13 FIND v(out_Y) AT=279n
.meas tran v_y_14 FIND v(out_Y) AT=299n
.meas tran v_y_15 FIND v(out_Y) AT=319n
.tran 0.05n 320n
.end
