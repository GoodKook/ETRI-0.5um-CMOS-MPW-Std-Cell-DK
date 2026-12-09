#!/usr/bin/bash
if [[ $# -ne 1 ]]; then
    echo "KLayout ERC: GDS Top module name missing" >&2
    exit 2
fi
echo 'Klayout ERC using generated script ......'
klayout -b  -r ~/ETRI050_DesignKit/tech/klayout/etri05_erc.drc \
           -rd input_gds=$1.gds \
           -rd output_rdb=$1_erc_report.lyrdb
echo 'GDS View: klayout '$1'.gds -m '$1'_erc_report.lyrdb'

