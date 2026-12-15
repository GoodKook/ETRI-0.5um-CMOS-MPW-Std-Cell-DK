# netgen: layout netlist of the routed block vs the routed gate netlist (cells from the package SPICE)
# $::env(PROJECT)_pnr.spice is $::env(PROJECT)_pnr.v with the power pins connected (verilog2spice.py); the filler cells in it have
# no devices and are flattened away by netgen
set DK_HOME $::env(DK_HOME)
set lay [readnet spice ./verification/$::env(PROJECT)_ext.spice]
set sch [readnet spice $DK_HOME/spice/etri05_12t.spice]
readnet spice ./verification/$::env(PROJECT)_pnr.spice $sch
# logically interchangeable inputs: some cells draw their series stacks in another order than the
# schematic, so netgen may pair A with B inside the cell; declaring the inputs permutable keeps the block level
# comparison consistent
foreach {cell groups} {NAND2X1 {{A B}} NOR2X1 {{A B}} AND2X1 {{A B}} OR2X1 {{A B}} XOR2X1 {{A B}} XNOR2X1 {{A B}}
                       NAND3X1 {{A B C}} NOR3X1 {{A B C}} AOI21X1 {{A B}} OAI21X1 {{A B}}
                       AOI22X1 {{A B} {C D}} OAI22X1 {{A B} {C D}}} {
  foreach g $groups {
    foreach p [lrange $g 1 end] {
      foreach f [list $lay $sch] { catch {permute "$cell $f" [lindex $g 0] $p} }
    }
  }
}
lvs "$lay $::env(PROJECT)" "$sch $::env(PROJECT)" $DK_HOME/netgen/etri05_setup.tcl ./verification/lvs_block.out
