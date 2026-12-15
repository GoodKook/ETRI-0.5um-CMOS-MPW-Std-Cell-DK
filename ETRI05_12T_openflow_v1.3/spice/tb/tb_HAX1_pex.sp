* ngspice functional testbench: HAX1
.lib '../models/05cmos_mosfet_corner.lib' TT
.include '../pex/HAX1.pex.spice'
VDD vdd 0 5
VSS vss 0 0
VA in_A 0 PWL(0 0 20n 0 20.3n 0 40n 0 40.3n 5 60n 5 60.3n 5)
VB in_B 0 PWL(0 0 20n 0 20.3n 5 40n 5 40.3n 0 60n 0 60.3n 5)
X1 out_CO in_B in_A vss vdd out_S HAX1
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
.tran 0.05n 80n
.end
