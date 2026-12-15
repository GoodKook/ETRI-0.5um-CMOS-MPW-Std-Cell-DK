#!/usr/bin/env python3
"""Write the routed DEF as GDS with the KLayout Python module (pip install klayout): routing and vias from the
DEF, cell layouts from the package GDS, layer numbers from the package layer map.
usage: python3 def2gds.py <block.def> <tech.lef> <cells.lef> <cells.gds> <layermap> <top> <out.gds>"""
import os
import re
import sys
import klayout.db as db

dfile, tlef, clef, cgds, lmap, top, out = sys.argv[1:8]
nums = {}
for line in open(lmap, encoding="utf-8", errors="replace"):
    t = line.split()
    if len(t) >= 4 and t[1] == "drawing":
        nums[t[0]] = (int(t[2]), int(t[3]))
# KLayout LEF/DEF map file: every purpose of a routing or cut layer (wires, special wires, pins, vias)
# goes to that layer's drawing layer, pin names to its text layer; obstructions and outlines are not written
mapfile = os.path.abspath(out + ".map")   # absolute: KLayout resolves a relative map path from the DEF folder
with open(mapfile, "w") as f:
    for name in ("MET1", "VIA1", "MET2", "VIA2", "MET3"):
        ln, dt = nums[name]
        f.write(f"{name} NET,SPNET,PIN,LEFPIN,VIA,FILL {ln} {dt}\n")
    for name in ("MET1", "MET2", "MET3"):          # pin names on the text layers magic reads as ports
        if name + "TXT" in nums:
            f.write(f"NAME {name}/PIN {nums[name + 'TXT'][0]} {nums[name + 'TXT'][1]}\n")
opt = db.LoadLayoutOptions()
cfg = opt.lefdef_config
cfg.lef_files = [tlef, clef]
cfg.macro_layout_files = [cgds]
cfg.map_file = mapfile
cfg.create_other_layers = False
cfg.produce_obstructions = False
cfg.produce_blockages = False
cfg.produce_cell_outlines = False
cfg.produce_labels = True
cfg.produce_pin_names = True
cfg.produce_net_names = False
cfg.read_lef_with_def = False
cfg.macro_resolution_mode = 2          # always take the cell layout from the GDS
ly = db.Layout()
ly.read(dfile, opt)
blk = ly.top_cells()[0]
blk.name = top
# power nets have no DEF pin: label VDD and VSS on the middle of their first MET2/MET3 power wire
dtext = open(dfile, encoding="utf-8").read()
unit = float(re.search(r"UNITS DISTANCE MICRONS (\d+)", dtext).group(1))
spec = re.search(r"\nSPECIALNETS.*?\nEND SPECIALNETS", dtext, re.S)
for name, body in re.findall(r"\n\s*- (\S+) .*?\+ USE (?:POWER|GROUND)(.*?)(?=\n\s*- |\Z)", spec.group(0) if spec else "", re.S):
    m = re.search(r"(MET[23]) \d+ \+ SHAPE \w+ \( (-?\d+) (-?\d+) \) \( (\*|-?\d+) (\*|-?\d+) \)", body)
    if m and m.group(1) + "TXT" in nums:
        x1, y1 = int(m.group(2)), int(m.group(3))
        x2 = x1 if m.group(4) == "*" else int(m.group(4))
        y2 = y1 if m.group(5) == "*" else int(m.group(5))
        li = ly.layer(*nums[m.group(1) + "TXT"])
        blk.shapes(li).insert(db.DText(name, db.DTrans(db.DVector((x1 + x2) / 2 / unit, (y1 + y2) / 2 / unit))))
ly.write(out)
print(f"{out}: {ly.cells()} cells, top {blk.name}, bbox {blk.dbbox()}")
