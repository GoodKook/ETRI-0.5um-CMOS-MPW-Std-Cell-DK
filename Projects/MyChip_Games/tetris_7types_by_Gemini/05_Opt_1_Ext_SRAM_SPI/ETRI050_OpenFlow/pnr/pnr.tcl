# OpenROAD: floorplan, power grid, placement, clock tree, routing for $::env(PROJECT) (run: openroad -no_init -exit pnr.tcl)
#set P ../..
set P $::env(DK_HOME)
set L $P/lib/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std
set PROJECT $::env(PROJECT)

set CELL_UTILIZATION $::env(CELL_UTILIZATION)
set CORE_DENSITY $::env(CORE_DENSITY)
set CORE_ASPECT_RATIO $::env(CORE_ASPECT_RATIO)
set CORE_SPACE $::env(CORE_SPACE)

set_thread_count 10

# read: OpenROAD copies of the LEFs (see the guide, 8.3), three timing corners, netlist, constraints, wire RC
read_lef $P/openroad/etri05_tech_openroad.lef
read_lef $P/openroad/etri05_std_openroad.lef
# timing corners: OpenROAD up to 26Q2 uses define_corners + read_liberty -corner; newer OpenROAD (OpenSTA scenes)
# reads the libraries first and names each corner with define_scene. The corner names are the same in both.
set libs [list tt ${L}_tt.lib ss ${L}_ss_4p50v_85c.lib ff ${L}_ff_5p50v_m40c.lib]
if {[info commands define_corners] ne ""} {
  define_corners {*}[dict keys $libs]
  dict for {c f} $libs { read_liberty -corner $c $f }
} else {
  dict for {c f} $libs { read_liberty $f }
  dict for {c f} $libs { define_scene $c -liberty $f }
}
read_verilog ./synthesis/$PROJECT.yosys.v
link_design $PROJECT
read_sdc ./constraints/$PROJECT.sdc
source $P/openroad/etri05_rc_corners.tcl

# floorplan: rows of the 'core' site, routing tracks, I/O pins on the boundary
initialize_floorplan -utilization $CELL_UTILIZATION \
                     -aspect_ratio $CORE_ASPECT_RATIO \
                     -core_space $CORE_SPACE \
                     -site core
#initialize_floorplan -die_area {0 0 1500 1000} \
#                     -core_area {20 20 1480 980} \
#                     -site core
make_tracks

## Assign pins by direction to specific edges
set_io_pin_constraint -pin_names {clk rst_n btn_up btn_down btn_left btn_right spi_miso} \
                      -group \
                      -region top:* \
                      -order
set_io_pin_constraint -pin_names {v_sync pixel_data game_over cleared_lines[*]} \
                      -group \
                      -region bottom:* \
                      -order
set_io_pin_constraint -pin_names {spi_cs_n spi_sck spi_mosi} \
                      -group \
                      -region bottom:* \
                      -order

#
#place_pins -hor_layers MET3 -ver_layers MET2 -corner_avoidance 9.0 -annealing
place_pins -hor_layers MET3 -ver_layers MET2 \
           -corner_avoidance 10.0 \
           -min_distance 20 -min_distance_in_tracks

#source ./pnr/pin_place.tcl
#source $P/scripts/pin_place.tcl

# power: MET1 rails on the cell rows, a MET2/MET3 ring, horizontal MET3 straps across the ring
add_global_connection -net VDD -pin_pattern {^VDD$} -power
add_global_connection -net VSS -pin_pattern {^VSS$} -ground
set_voltage_domain -name CORE -power VDD -ground VSS
define_pdn_grid -name core -voltage_domains CORE
add_pdn_ring -grid core -layers {MET3 MET2} -widths {6 6} -spacings {3 3} -core_offsets {4 4}
add_pdn_stripe -grid core -layer MET1 -width 2 -followpins -extend_to_core_ring
add_pdn_stripe -grid core -layer MET3 -width 6 -pitch 120 -offset 60 -extend_to_core_ring
add_pdn_connect -grid core -layers {MET1 MET2}
add_pdn_connect -grid core -layers {MET2 MET3}
pdngen

# placement and electrical repair (slew, load, fanout)
# 현재 시간을 기반으로 랜덤 시드 생성 (1 ~ 100000 사이 정수)
expr {srand([clock clicks])}
set rand_seed [expr {int(rand() * 100000) + 1}]
puts "Using random seed for placement: $rand_seed"

# global_placement에 -random_seed 옵션 추가
global_placement -density $CORE_DENSITY
#global_placement -density $CORE_DENSITY -random_seed $rand_seed
###global_placement -density $CORE_DENSITY

estimate_parasitics -placement
repair_design
detailed_placement

# clock tree, then hold repair at all three corners. Newer OpenROAD takes the range of its buffer
# characterization from Liberty max_transition only (else error CTS-0107); the ETRI Liberty has none, so pass
# the largest input transition and the max_capacitance of the root buffer from the TT Liberty (in s and F)
if {[info commands configure_cts_characterization] ne ""} {
  set f [open ${L}_tt.lib]; set t [read $f]; close $f
  regexp -indices {cell\s*\(\s*"?CLKBUFX4"?\s*\)} $t b
  set c [string range $t [lindex $b 1] [string first "\n  cell(" $t [lindex $b 1]]]
  set s 0; set cap 0
  foreach {- i} [regexp -all -inline {index_1\s*\(\s*"([^"]*)"} $c] { foreach v [split $i ,] { set s [expr {max($s, $v)}] } }
  foreach {- v} [regexp -all -inline {max_capacitance\s*:\s*([\d.eE+-]+)} $c] { set cap [expr {max($cap, $v)}] }
  configure_cts_characterization -max_slew [expr {$s * 1e-9}] -max_cap [expr {$cap * 1e-12}]
}
clock_tree_synthesis -root_buf CLKBUFX4 -buf_list {CLKBUFX1 CLKBUFX2 CLKBUFX4}
set_propagated_clock [all_clocks]
estimate_parasitics -placement
repair_timing -hold
detailed_placement
filler_placement {FILLX4 FILLX3 FILLX2 FILLX1}
check_placement

# routing on MET2 (vertical) and MET3 (horizontal); MET1 stays inside the cells
set_routing_layers -signal MET2-MET3 -clock MET2-MET3
global_route
# Newer OpenROAD (e.g. 26Q2) takes the detailed-routing range from set_routing_layers and rejects the two layer options
# of detailed_route (DRT-0509); older builds ignore set_routing_layers there and would also route on MET1, so they
# get the options. The report path is set once for the router and the count below.
set drt_layers {-bottom_routing_layer MET2 -top_routing_layer MET3}
if {[catch {info body detailed_route} b] || [string match {*deprecated*set_routing_layers*} $b]} { set drt_layers {} }
set route_drc_report ./pnr/route_drc.rpt
file mkdir [file dirname $route_drc_report]
detailed_route -output_drc $route_drc_report -verbose 1 {*}$drt_layers

# results
estimate_parasitics -global_routing
set k [expr {[info commands define_corners] ne "" ? "-corner" : "-scene"}]
foreach c {tt ss ff} {
  puts "corner $c: worst setup slack [format %.3f [worst_slack -max $k $c]], worst hold slack [format %.3f [worst_slack -min $k $c]]"
}
set n 0
if {[file exists $route_drc_report]} {
  set f [open $route_drc_report]; set n [llength [regexp -all -inline {violation type} [read $f]]]; close $f
}
puts "route violations $n"
write_def ./pnr/$PROJECT.def
write_verilog ./pnr/${PROJECT}_pnr.v
