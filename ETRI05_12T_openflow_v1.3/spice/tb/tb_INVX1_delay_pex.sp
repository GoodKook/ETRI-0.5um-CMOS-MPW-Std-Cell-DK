* INVX1 delay vs Liberty sanity check
.lib '../models/05cmos_mosfet_corner.lib' TT
.include '../pex/INVX1.pex.spice'
.temp 25
VDD vdd 0 5
VIN a 0 PULSE(0 5 2n 0.583333n 0.583333n 20n 40n)
X1 a vdd 0 y INVX1
CL y 0 0.0522p
.tran 0.005n 50n
.meas tran tphl TRIG v(a) VAL=2.5 RISE=1 TARG v(y) VAL=2.5 FALL=1
.meas tran tplh TRIG v(a) VAL=2.5 FALL=1 TARG v(y) VAL=2.5 RISE=1
.end
