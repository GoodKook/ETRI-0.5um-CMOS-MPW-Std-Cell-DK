#!/usr/bin/bash

if [[ $# -ne 1 ]]; then
    echo "Import GDS layout to Magic for Top Cell view"
    echo "usage: gds2mag.sh <magic>" >&2
    exit 2
fi

echo "************************************************************************"
echo "* Import GDS into Magic layout for Core view using ETRI-G Rule"
echo "************************************************************************"
if ! [ -f $1.gds ]; then
  echo "GDS file not exist"
  exit
fi
magic -dnull -noconsole << EOF
drc off
box 0 0 0 0
drc off
cif istyle lambda=0.30(ETRI-G)
cif ostyle lambda=0.30(ETRI-G)
gds read $1.gds
writeall force
quit -noprompt
EOF
