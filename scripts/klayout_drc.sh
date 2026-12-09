#!/usr/bin/bash
if [[ $# -ne 1 ]]; then
    echo "KLayout DRC: GDS Top module name missing" >&2
    exit 2
fi
echo 'Klayout DRC using generated(Rule Book) script ......'
klayout -b  -r ~/ETRI050_DesignKit/tech/klayout/etri05_rule.drc \
            -rd gdsfile=$1.gds \
            -rd resultsfile=$1_rule_drc_report.lyrdb
echo 'GDS View: klayout '$1'.gds -m '$1'_rule_drc_report.lyrdb'

echo 'Klayout DRC using converted(Assura) script ......'
klayout -b  -r ~/ETRI050_DesignKit/tech/klayout/etri05_assura.drc \
            -rd gdsfile=$1.gds \
            -rd resultsfile=$1_assura_drc_report.lyrdb
echo 'GDS View: klayout '$1'.gds -m '$1'_assura_drc_report.lyrdb'
