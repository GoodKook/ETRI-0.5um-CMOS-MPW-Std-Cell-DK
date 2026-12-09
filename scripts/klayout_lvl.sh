#!/usr/bin/bash
if [[ $# -ne 1 ]]; then
    echo "KLayout LVL: GDS Top module name missing" >&2
    exit 2
fi
echo 'Klayout LVL (Electrical)......'
GDS_A=$1.gds TOP_A=$1 GDS_B=$1_final.gds TOP_B=$1 \
tclsh ~/ETRI050_DesignKit/tech/klayout/klayout_lvl.tcl

#tclsh ./klayout_lvl.tcl


