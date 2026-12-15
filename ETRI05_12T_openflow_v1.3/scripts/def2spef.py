#!/usr/bin/env python3
"""Wire parasitics of a routed DEF as SPEF, from the per-layer RC of an OpenROAD RC file.

Every routed segment of a signal net becomes a resistor (R per um x length) with its capacitance (C per um x
length) split half to each end; every via is a resistor (R per cut).  Cell pins are joined to the via that
lands inside them, block ports to the wire that touches them.  Pin capacitance stays in the Liberty
(*DESIGN_FLOW PIN_CAP NONE).

usage: python3 def2spef.py <block.def> <cells.lef> <etri05_rc_<corner>.tcl> <out.spef>
"""
import re
import sys
from collections import defaultdict

dfile, lef, rcfile, out = sys.argv[1:5]

# ---- per-layer RC (kohm/um, pF/um; vias kohm per cut) from set_layer_rc lines
rc = {}
for m in re.finditer(r"set_layer_rc -(layer|via) (\w+) -resistance ([\d.eE+-]+)(?: -capacitance ([\d.eE+-]+))?",
                     open(rcfile, encoding="utf-8").read()):
    rc[m.group(2)] = (float(m.group(3)) * 1000.0, float(m.group(4) or 0.0))      # ohm, pF

# ---- cell pins (MET1 rectangles, direction) and sizes from the cell LEF
cells = {}
text = open(lef, encoding="utf-8", errors="replace").read()
for m in re.finditer(r"\nMACRO (\w+)(.*?)\nEND \1", text, re.S):
    body = m.group(2)
    size = re.search(r"SIZE ([\d.]+) BY ([\d.]+)", body)
    pins = {}
    for p in re.finditer(r"\n\s*PIN (\w+)(.*?)\n\s*END \1", body, re.S):
        d = re.search(r"DIRECTION (\w+)", p.group(2))
        rects = [tuple(float(v) for v in r) for r in
                 re.findall(r"RECT ([-\d.]+) ([-\d.]+) ([-\d.]+) ([-\d.]+)", p.group(2))]
        pins[p.group(1)] = (d.group(1) if d else "INOUT", rects)
    cells[m.group(1)] = (float(size.group(1)), float(size.group(2)), pins)

dtext = open(dfile, encoding="utf-8").read()
unit = float(re.search(r"UNITS DISTANCE MICRONS (\d+)", dtext).group(1))
design = re.search(r"\nDESIGN (\S+)", dtext).group(1)
comps = {}
for m in re.finditer(r"\n\s*- (\S+) (\w+) .*?\+ (?:PLACED|FIXED) \( (-?\d+) (-?\d+) \) (\w+)",
                     re.search(r"\nCOMPONENTS.*?\nEND COMPONENTS", dtext, re.S).group(0)):
    comps[m.group(1)] = (m.group(2), int(m.group(3)) / unit, int(m.group(4)) / unit, m.group(5))
ports = {}
for m in re.finditer(r"\n\s*- (\S+) \+ NET \S+ \+ DIRECTION (\w+).*?\+ LAYER (\w+) .*?\+ (?:PLACED|FIXED) "
                     r"\( (-?\d+) (-?\d+) \)", re.search(r"\nPINS.*?\nEND PINS", dtext, re.S).group(0), re.S):
    ports[m.group(1)] = (m.group(2), m.group(3), int(m.group(4)) / unit, int(m.group(5)) / unit)


def pin_rects(inst, pin):
    cell, x, y, orient = comps[inst]
    w, h, pins = cells[cell]
    out_r = []
    for x1, y1, x2, y2 in pins[pin][1]:
        xs = (x1, x2) if orient in ("N", "FS") else (w - x2, w - x1)
        ys = (y1, y2) if orient in ("N", "FN") else (h - y2, h - y1)
        out_r.append((x + xs[0], y + ys[0], x + xs[1], y + ys[1]))
    return out_r


def esc(name):
    return name if "\\" in name or name in ports else name.replace("[", "\\[").replace("]", "\\]")


via_layers = {"VIA1": ("MET1", "MET2"), "VIA2": ("MET2", "MET3")}
lines = ['*SPEF "IEEE 1481-1998"', f'*DESIGN "{design}"', '*DATE "def2spef"', '*VENDOR "ADLab ETRI05 OpenFlow"',
         f'*PROGRAM "def2spef.py ({rcfile.split("/")[-1]})"', '*VERSION "1"', '*DESIGN_FLOW "PIN_CAP NONE"',
         '*DIVIDER /', '*DELIMITER :', '*BUS_DELIMITER [ ]', '*T_UNIT 1 NS', '*C_UNIT 1 PF', '*R_UNIT 1 OHM',
         '*L_UNIT 1 HENRY', '', '*PORTS']
for name, (direction, _l, _x, _y) in ports.items():
    if name not in ("VDD", "VSS"):
        lines.append(f"{name} {direction[0]}")
nets_txt = re.search(r"\nNETS.*?\nEND NETS", dtext, re.S).group(0)
n_nets, ties, total_c = 0, 0, 0.0
for m in re.finditer(r"\n\s*- (\S+)((?: \( [^)]* \))*)(.*?);", nets_txt, re.S):
    net, conns, route = m.group(1), m.group(2), m.group(3)
    if "+ USE POWER" in route or "+ USE GROUND" in route:
        continue
    terms = re.findall(r"\( (\S+) (\S+) \)", conns)
    if len(terms) < 2:
        continue
    segs, vias = [], []
    for stmt in re.split(r"\+ ROUTED |\n\s*NEW ", route)[1:]:
        lay = stmt.split()[0]
        pts, last = [], None
        for x, y in re.findall(r"\( (\S+) (\S+)(?: \S+)? \)", stmt):
            px = last[0] if x == "*" else int(x) / unit
            py = last[1] if y == "*" else int(y) / unit
            last = (px, py)
            pts.append(last)
        if "RECT" in stmt:
            continue
        for a, b in zip(pts, pts[1:]):
            segs.append((lay, a, b))
        v = re.search(r"\) (\w+)\s*$", stmt.strip())
        if v and pts:
            cut = "VIA1" if "VIA1" in v.group(1) else "VIA2" if "VIA2" in v.group(1) else None
            if cut:
                vias.append((cut, pts[-1]))
    # nodes: (layer, x, y); split segments at every point that lies on them
    points = defaultdict(set)
    for lay, a, b in segs:
        points[lay] |= {a, b}
    for cut, p in vias:
        for lay in via_layers[cut]:
            points[lay].add(p)
    edges = []      # (node a, node b, R ohm, C pF)
    for lay, a, b in segs:
        on = [p for p in points[lay] if min(a[0], b[0]) - 1e-6 <= p[0] <= max(a[0], b[0]) + 1e-6
              and min(a[1], b[1]) - 1e-6 <= p[1] <= max(a[1], b[1]) + 1e-6]
        on.sort(key=lambda p: abs(p[0] - a[0]) + abs(p[1] - a[1]))
        r_um, c_um = rc.get(lay, (0.0, 0.0))
        for p, q in zip(on, on[1:]):
            length = abs(q[0] - p[0]) + abs(q[1] - p[1])
            if length > 0:
                edges.append(((lay,) + p, (lay,) + q, r_um * length, c_um * length))
    for cut, p in vias:
        lo, hi = via_layers[cut]
        edges.append(((lo,) + p, (hi,) + p, rc.get(cut, (0.0, 0.0))[0], 0.0))
    nodes = {e[0] for e in edges} | {e[1] for e in edges}
    # terminals
    names, joins = {}, []
    conn = []
    for inst, pin in terms:
        if inst == "PIN":
            direction, lay, x, y = ports[pin]
            cand = [nd for nd in nodes if nd[0] == lay] or list(nodes)
            node = min(cand, key=lambda nd: abs(nd[1] - x) + abs(nd[2] - y)) if cand else None
            conn.append((f"*P {esc(pin)} {'I' if direction == 'INPUT' else 'O'}", esc(pin), node))
            continue
        cell = comps[inst][0]
        direction = cells[cell][2][pin][0]
        rects = pin_rects(inst, pin)
        inside = [nd for nd in nodes if nd[0] == "MET1" and any(
            r[0] - 1e-6 <= nd[1] <= r[2] + 1e-6 and r[1] - 1e-6 <= nd[2] <= r[3] + 1e-6 for r in rects)]
        if inside:
            node = inside[0]
        else:        # no via inside the pin: tie to the nearest wire point (counted)
            cx = sum((r[0] + r[2]) / 2 for r in rects) / len(rects)
            cy = sum((r[1] + r[3]) / 2 for r in rects) / len(rects)
            node = min(nodes, key=lambda nd: abs(nd[1] - cx) + abs(nd[2] - cy)) if nodes else None
            ties += 1
        term = f"{esc(inst)}:{pin}"
        conn.append((f"*I {term} {'O' if direction == 'OUTPUT' else 'I'}", term, node))
    for _t, term, node in conn:
        if node is None:
            continue
        if node in names:
            joins.append((names[node], term))
        else:
            names[node] = term
    ids = {}

    def label(nd):
        if nd in names:
            return names[nd]
        ids.setdefault(nd, len(ids) + 1)
        return f"{esc(net)}:{ids[nd]}"

    caps = defaultdict(float)
    for a, b, _r, c in edges:
        caps[a] += c / 2
        caps[b] += c / 2
    cnet = sum(caps.values())
    total_c += cnet
    n_nets += 1
    lines += ["", f"*D_NET {esc(net)} {cnet:.6g}", "*CONN"] + [t for t, _n, _nd in conn] + ["*CAP"]
    lines += [f"{i} {label(nd)} {c:.6g}" for i, (nd, c) in enumerate(((nd, c) for nd, c in sorted(caps.items()) if c > 0), 1)]
    lines.append("*RES")
    res = [(label(a), label(b), r) for a, b, r, _c in edges] + [(a, b, 0.0) for a, b in joins]
    lines += [f"{i} {a} {b} {r:.6g}" for i, (a, b, r) in enumerate(res, 1)]
    lines.append("*END")
open(out, "w", encoding="utf-8").write("\n".join(lines) + "\n")
print(f"{out}: {n_nets} nets, total wire C {total_c:.3f} pF, pins without a via inside: {ties}")
