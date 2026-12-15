# magic (batch): read the routed $::env(PROJECT) GDS, run DRC on the whole block, extract it for LVS
gds read $::env(PROJECT).gds
load $::env(PROJECT)
select top cell
drc check
drc catchup
puts "DRC errors: [drc listall count total]"
extract all
ext2spice lvs
ext2spice -o ./verification/$::env(PROJECT)_ext.spice
quit -noprompt
