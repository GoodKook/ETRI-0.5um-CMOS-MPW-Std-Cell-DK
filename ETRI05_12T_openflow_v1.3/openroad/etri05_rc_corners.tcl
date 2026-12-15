# OpenROAD wire RC of the three RC corners in one run, for define_corners tt ss ff
# (tt = typical RC, ss = worst RC, ff = best RC; each line as in etri05_rc_<corner>.tcl, with -corner)
set_layer_rc -layer MET1 -resistance 8e-05 -capacitance 0.000178292 -corner tt
set_layer_rc -layer MET2 -resistance 8e-05 -capacitance 0.000141767 -corner tt
set_layer_rc -layer MET3 -resistance 4.16667e-05 -capacitance 0.000148196 -corner tt
set_layer_rc -via VIA1 -resistance 0.002 -corner tt
set_layer_rc -via VIA2 -resistance 0.0015 -corner tt
set_wire_rc -signal -layer MET2 -corner tt
set_wire_rc -clock -layer MET2 -corner tt
set_layer_rc -layer MET1 -resistance 0.0001 -capacitance 0.000200871 -corner ss
set_layer_rc -layer MET2 -resistance 0.0001 -capacitance 0.000156387 -corner ss
set_layer_rc -layer MET3 -resistance 5e-05 -capacitance 0.000157174 -corner ss
set_layer_rc -via VIA1 -resistance 0.003 -corner ss
set_layer_rc -via VIA2 -resistance 0.0025 -corner ss
set_wire_rc -signal -layer MET2 -corner ss
set_wire_rc -clock -layer MET2 -corner ss
set_layer_rc -layer MET1 -resistance 6e-05 -capacitance 0.00015682 -corner ff
set_layer_rc -layer MET2 -resistance 6e-05 -capacitance 0.000127533 -corner ff
set_layer_rc -layer MET3 -resistance 2.5e-05 -capacitance 0.000138385 -corner ff
set_layer_rc -via VIA1 -resistance 0.001 -corner ff
set_layer_rc -via VIA2 -resistance 0.0005 -corner ff
set_wire_rc -signal -layer MET2 -corner ff
set_wire_rc -clock -layer MET2 -corner ff
