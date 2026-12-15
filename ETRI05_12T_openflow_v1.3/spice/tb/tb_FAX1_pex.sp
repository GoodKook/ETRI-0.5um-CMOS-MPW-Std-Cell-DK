* ngspice functional testbench: FAX1
.lib '../models/05cmos_mosfet_corner.lib' TT
.include '../pex/FAX1.pex.spice'
VDD vdd 0 5
VSS vss 0 0
VA in_A 0 PWL(0 0 20n 0 20.3n 0 40n 0 40.3n 0 60n 0 60.3n 0 80n 0 80.3n 5 100n 5 100.3n 5 120n 5 120.3n 5 140n 5 140.3n 5)
VB in_B 0 PWL(0 0 20n 0 20.3n 0 40n 0 40.3n 5 60n 5 60.3n 5 80n 5 80.3n 0 100n 0 100.3n 0 120n 0 120.3n 5 140n 5 140.3n 5)
VCI in_CI 0 PWL(0 0 20n 0 20.3n 5 40n 5 40.3n 0 60n 0 60.3n 5 80n 5 80.3n 0 100n 0 100.3n 5 120n 5 120.3n 0 140n 0 140.3n 5)
X1 out_CO in_A in_B in_CI vss vdd out_S FAX1
CLS out_S 0 10f
CLCO out_CO 0 10f
.meas tran v_s_0 FIND v(out_S) AT=19n
.meas tran v_co_0 FIND v(out_CO) AT=19n
.meas tran v_s_1 FIND v(out_S) AT=39n
.meas tran v_co_1 FIND v(out_CO) AT=39n
.meas tran v_s_2 FIND v(out_S) AT=59n
.meas tran v_co_2 FIND v(out_CO) AT=59n
.meas tran v_s_3 FIND v(out_S) AT=79n
.meas tran v_co_3 FIND v(out_CO) AT=79n
.meas tran v_s_4 FIND v(out_S) AT=99n
.meas tran v_co_4 FIND v(out_CO) AT=99n
.meas tran v_s_5 FIND v(out_S) AT=119n
.meas tran v_co_5 FIND v(out_CO) AT=119n
.meas tran v_s_6 FIND v(out_S) AT=139n
.meas tran v_co_6 FIND v(out_CO) AT=139n
.meas tran v_s_7 FIND v(out_S) AT=159n
.meas tran v_co_7 FIND v(out_CO) AT=159n
.tran 0.05n 160n
.end
