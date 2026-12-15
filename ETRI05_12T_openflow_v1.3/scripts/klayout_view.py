#!/usr/bin/env python3
"""PNG views with the KLayout Python module (pip install klayout) and the package layer file
klayout/etri05.lyp: the NAND2X1 cell, and the routed mult8 block if mult8.gds is here."""
import glob
import os
import klayout.db as db
import klayout.lay as lay

PROJECT = os.environ['PROJECT']

pkg = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
lyp = os.path.join(pkg, "klayout", "etri05.lyp")


def view(gds, cell, out, w, h, box=None):
    v = lay.LayoutView()
    v.set_config("background-color", "#ffffff")
    v.set_config("grid-visible", "false")
    v.load_layout(gds, True)
    if os.path.exists(lyp):
        v.load_layer_props(lyp)
    cv = v.active_cellview()
    cv.cell = cv.layout().cell(cell)
    v.max_hier()
    if box:
        v.zoom_box(db.DBox(*box))
    else:
        v.zoom_fit()
    v.save_image(out, w, h)
    print("wrote", out)

if os.path.exists(PROJECT+".gds"):
    view(PROJECT+".gds", PROJECT, PROJECT+"_layout.png", 1100, 1000)
