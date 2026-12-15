# netgen LVS setup for ETRI NSPL 0.5um (SPICE models nmos4 / pmos4)
# usage: netgen -batch lvs "layout.spice CELL" "etri05_12t.spice CELL" etri05_setup.tcl out.txt
foreach dev {nmos4 pmos4} {
  foreach c {1 2} {
    catch {permute "-circuit$c $dev" drain source}
    catch {property "-circuit$c $dev" parallel enable}
    catch {property "-circuit$c $dev" tolerance {w 0.01} {l 0.01}}
    catch {property "-circuit$c $dev" delete as ad ps pd nrs nrd}
  }
}
