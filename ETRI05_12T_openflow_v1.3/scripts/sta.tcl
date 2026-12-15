# OpenSTA: one Liberty corner (LIB), a netlist (NETLIST) and, after layout, wire parasitics (SPEF)
set LIB $::env(LIB)
set NETLIST $::env(NETLIST)
set PROJECT $::env(PROJECT)
set SPEF $::env(SPEF)

read_liberty $LIB
read_verilog $NETLIST
link_design $PROJECT
read_sdc ./constraints/$PROJECT.sdc
# after layout: wire parasitics, and the clock arrives through the clock tree (propagated, not ideal)
if {[info exists $SPEF] && $SPEF ne ""} {
  read_spef $SPEF
  set_propagated_clock [all_clocks]
}
# 1) the critical flip-flop-to-flip-flop path (the multiplier itself)
report_checks -path_delay max -from [all_registers -clock_pins] -to [all_registers -data_pins] -fields {slew cap fanout} -digits 3
# 2) worst path of every path group (incl. inputs, outputs and the asynchronous reset), setup and hold
report_checks -path_delay max -digits 3
report_checks -path_delay min -digits 3
puts "worst setup slack [format %.3f [worst_slack -max]]"
puts "worst hold slack [format %.3f [worst_slack -min]]"
foreach {kind dly} {setup max hold min} {
  set p [find_timing_paths -from [all_registers -clock_pins] -to [all_registers -data_pins] -path_delay $dly]
  puts "reg-to-reg $kind slack [format %.3f [get_property [lindex $p 0] slack]]"
}
