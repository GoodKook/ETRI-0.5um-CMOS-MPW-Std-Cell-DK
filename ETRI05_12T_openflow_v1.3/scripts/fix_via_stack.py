#!/usr/bin/env python3
"""Post-route repair of a VIA2 stacked on, or too close to, a VIA1 (the foundry DRC forbids stacking them).

  fix_via_stack.py <in.def> <out.def> <tech.lef> <cells.lef> <cells.gds> <layermap> <top>

The OpenROAD detailed router can leave a same-net VIA2 overlapping, or closer than the VIA2-to-VIA1 spacing to, the
pin-access VIA1 under it, and its own DRC report does not list it. The VIA2-to-VIA1 spacing is the
`SPACING <s> LAYER VIA1` entry of VIA2 in the OpenROAD tech LEF (taken from the foundry deck when the package was
built).

Repair: for each such pair, either the VIA1 (its cut must stay fully on the same MET1 pin) or the VIA2 is moved in a
straight line (x or y, smallest move first). Straight MET2 (and, for a VIA2, MET3) segments from the new to the old
position keep the route connected. Every candidate is turned into a layout by def2gds.py (next to this script, as in
the flow) and checked in a window around the vias: VIA2-VIA1 and VIA1-CONT overlap and spacing, VIA1-VIA1, VIA2-VIA2,
MET1, MET2 and MET3 spacing between different merged polygons, MET2/MET3 notches, and shorts (added metal may touch
only the polygon of its own net). Spacings come from the tech LEF (largest value per
layer), the VIA1-CONT spacing from the header of the OpenROAD cell LEF, the GDS layers from the layer map. The first
candidate that adds no violation is kept.

Second step, same-net notches: a routed MET2/MET3 polygon can keep a notch narrower than the layer's LEF spacing
(seen with OpenROAD 26Q4: a short MET3 jog next to a VIA2 pad), which the router does not report either. Each such
notch is filled with a `RECT` patch in the routing of the net that owns both sides, again only if the local check
finds no new violation.

If anything cannot be repaired, the DEF is still written but the script exits with 1 so the flow stops. The
repaired layout must still pass the foundry DRC deck and LVS.
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile

import klayout.db as db

HERE = os.path.dirname(os.path.abspath(__file__))
NAMES = ("CONT", "MET1", "VIA1", "MET2", "VIA2", "MET3")
STEP_GRIDS, MAXMOVE_UM = 10, 3.0          # move step = 10 manufacturing grids, up to 3 um
DEBUG = os.environ.get("VIAFIX_DEBUG", "")


def read_rules(tlef, clef, lmap):
    t = open(tlef, encoding="utf-8", errors="replace").read()

    def layer(name):
        m = re.search(rf"^LAYER {name}\s*\n(.*?)^END {name}\b", t, re.M | re.S)
        if not m:
            sys.exit(f"fix_via_stack: layer {name} not in {tlef}")
        return m.group(1)

    def sp(body):
        return max([float(v) for v in re.findall(r"^\s*SPACING ([\d.]+)(?: SAMENET)? ;", body, re.M)] or [0])
    v2 = layer("VIA2")
    m = re.search(r"SPACING ([\d.]+) (?:SAMENET )?LAYER VIA1 ;", v2)
    if not m:
        sys.exit("fix_via_stack: no 'SPACING <s> LAYER VIA1' on VIA2 in the tech LEF; rebuild the package with the DRC deck")
    rule = {"V2V1": float(m.group(1)), "V1V1": sp(layer("VIA1")), "V2V2": sp(v2),
            "M1": sp(layer("MET1")), "M2": sp(layer("MET2")), "M3": sp(layer("MET3"))}
    w = re.search(r"^\s*WIDTH ([\d.]+) ;", layer("VIA1"), re.M)
    rule["cut"] = float(w.group(1)) if w else 0
    head = open(clef, encoding="utf-8", errors="replace").readline()
    m = re.search(r"shrunk by ([\d./]+) um per side for the router's VIA1 spacing ([\d.]+) um", head)
    rule["V1CO"] = (float(m.group(2)) - min(float(v) for v in m.group(1).split("/"))) if m else rule["V1V1"]
    for k in ("MET2", "MET3"):
        w = re.search(r"^\s*WIDTH ([\d.]+) ;", layer(k), re.M)
        rule["W" + k] = float(w.group(1)) if w else 0
    rule["pads"] = {}
    for v, body in re.findall(r"^VIA (\w+) DEFAULT\s*\n(.*?)^END \1", t, re.M | re.S):
        for ln, x1, y1, x2, y2 in re.findall(r"LAYER (\w+) ;\s*\n\s*RECT ([-\d.]+) ([-\d.]+) ([-\d.]+) ([-\d.]+) ;", body):
            rule["pads"].setdefault(v, {})[ln] = tuple(float(x) for x in (x1, y1, x2, y2))
    g = re.search(r"^MANUFACTURINGGRID ([\d.]+) ;", t, re.M)
    rule["grid"] = float(g.group(1)) if g else 0.01
    nums = {}
    for ln in open(lmap, encoding="utf-8", errors="replace"):
        f = ln.split()
        if len(f) >= 4 and f[0] in NAMES and f[1].lower() == "drawing" and f[0] not in nums:
            nums[f[0]] = (int(f[2]), int(f[3]))
    missing = [n for n in NAMES if n not in nums]
    if missing:
        sys.exit(f"fix_via_stack: layers {missing} not in {lmap}")
    return rule, nums


class Fixer:
    def __init__(self, args):
        self.a = args
        self.rule, self.nums = read_rules(args["tlef"], args["clef"], args["lmap"])
        self.work = tempfile.mkdtemp(prefix="viafix_")

    def layout(self, def_text):
        d, g = os.path.join(self.work, "cand.def"), os.path.join(self.work, "cand.gds")
        open(d, "w", encoding="utf-8").write(def_text)
        a = self.a
        subprocess.run([sys.executable, a["def2gds"], d, a["tlef"], a["clef"], a["cgds"], a["lmap"], a["top"], g],
                       check=True, cwd=self.work, stdout=subprocess.DEVNULL)
        ly = db.Layout()
        ly.read(g)
        return ly

    def regions(self, ly, box=None):
        top, out = ly.top_cell(), {}
        for k, (ln, dt) in self.nums.items():
            li = ly.find_layer(ln, dt)
            it = None if li is None else (top.begin_shapes_rec_touching(li, box) if box else top.begin_shapes_rec(li))
            out[k] = db.Region(it) if it is not None else db.Region()
            out[k].merged_semantics = True
        return out

    def um(self, ly, v):
        return int(round(v / ly.dbu))

    def violations(self, ly, box):
        r, E = self.regions(ly, box.enlarged(self.um(ly, 3), self.um(ly, 3))), db.Metrics.Euclidian

        def inside(bb):
            return bb.overlaps(box) or box.contains(bb.center())
        res = {}
        for k, a, b in (("V2V1", "VIA2", "VIA1"), ("V1CO", "VIA1", "CONT")):
            n = sum(1 for p in (r[a] & r[b]).each() if inside(p.bbox()))
            n += sum(1 for e in r[a].separation_check(r[b], self.um(ly, self.rule[k]), False, E).each() if inside(e.bbox()))
            res[k] = n
        for k, a in (("V1V1", "VIA1"), ("V2V2", "VIA2"), ("M1", "MET1"), ("M2", "MET2"), ("M3", "MET3")):
            res[k] = sum(1 for e in r[a].space_check(self.um(ly, self.rule[k]), False, E).each() if inside(e.bbox()))
        for k, a in (("N2", "MET2"), ("N3", "MET3")):
            res[k] = sum(1 for e in r[a].notch_check(self.um(ly, self.rule["M" + a[-1]]), False, E).each() if inside(e.bbox()))
        return res

    def shorts(self, before, after, seed, win):
        """Polygons of other nets that the added metal touches: on MET1-MET3, everything new in `after` must touch
        only the polygon(s) that hold `seed` (a box on the repaired net) in `before`."""
        rb, ra, n = self.regions(before, win), self.regions(after, win), 0
        for a in ("MET1", "MET2", "MET3"):
            new = ra[a] - rb[a]
            if new.is_empty():
                continue
            own = rb[a].merged().interacting(db.Region(seed))
            touched = rb[a].merged().interacting(new)
            n += (touched - own).merged().count()
        return n

    def notches(self, ly):
        """(layer, notch box) for every same-polygon gap narrower than the layer's LEF spacing on MET2/MET3."""
        r, out = self.regions(ly), []
        for a in ("MET2", "MET3"):
            for e in r[a].notch_check(self.um(ly, self.rule["M" + a[-1]]), False, db.Metrics.Euclidian).each():
                out.append((a, e.bbox()))
        return out

    def pairs(self, ly):
        r, d = self.regions(ly), self.um(ly, self.rule["V2V1"])
        v1 = [p.bbox() for p in r["VIA1"].each()]
        out = []
        for p2 in r["VIA2"].each():
            b2 = p2.bbox()
            for b1 in v1:
                dx = max(0, max(b1.left, b2.left) - min(b1.right, b2.right))
                dy = max(0, max(b1.bottom, b2.bottom) - min(b1.top, b2.top))
                if (dx * dx + dy * dy) ** 0.5 < d:
                    out.append((b1.center(), b2.center()))
        return out

    def pin_metal(self, ly, c):
        """MET1 of the cell instance under point c (the via's own pad excluded)."""
        top, li = ly.top_cell(), ly.find_layer(*self.nums["MET1"])
        pin = db.Region()
        it = top.begin_shapes_rec_touching(li, db.Box(c, c).enlarged(1, 1))
        while not it.at_end():
            if not ly.cell(it.cell_index()).name.startswith("VIA"):
                pin.insert(it.shape().polygon.transformed(it.trans()))
            it.next()
        return pin.merged()


def net_span(text, x, y):
    nets = re.search(r"\nNETS \d+ ;\n(.*?)\nEND NETS", text, re.S)
    pat = re.compile(rf"(NEW|ROUTED) MET1 \( {x} {y} \) (VIA1_\w+)")
    for m in re.finditer(r"(?ms)^\s*- (\S+) .*?;\s*$", nets.group(1)):
        if pat.search(m.group(0)):
            return m.group(1), nets.start(1) + m.start(), nets.start(1) + m.end()
    return None, None, None


def net_rects(text, layer, rule, unit):
    """{net: [Box in DEF units]} of the routed wires and via pads of each signal net on one routing layer."""
    nets = re.search(r"\nNETS \d+ ;\n(.*?)\nEND NETS", text, re.S)
    hw = int(round(rule["W" + layer] * unit / 2))
    out = {}
    for m in re.finditer(r"(?ms)^\s*- (\S+) .*?;\s*$", nets.group(1)):
        boxes = []
        for st in re.finditer(r"(?:NEW|ROUTED) (\w+) \( (-?\d+) (-?\d+) \)(?: \( (\*|-?\d+) (\*|-?\d+) \))?(?: (\w+))?", m.group(0)):
            ln, x, y = st.group(1), int(st.group(2)), int(st.group(3))
            if st.group(4) is not None and ln == layer:
                x2 = x if st.group(4) == "*" else int(st.group(4))
                y2 = y if st.group(5) == "*" else int(st.group(5))
                boxes.append(db.Box(min(x, x2) - hw, min(y, y2) - hw, max(x, x2) + hw, max(y, y2) + hw))
            if st.group(6) and st.group(6) in rule["pads"] and layer in rule["pads"][st.group(6)]:
                if st.group(4) is not None:
                    x = x if st.group(4) == "*" else int(st.group(4))
                    y = y if st.group(5) == "*" else int(st.group(5))
                x1, y1, x2, y2 = (int(round(v * unit)) for v in rule["pads"][st.group(6)][layer])
                boxes.append(db.Box(x + x1, y + y1, x + x2, y + y2))
        if boxes:
            out[m.group(1)] = (boxes, nets.start(1) + m.start(), nets.start(1) + m.end())
    return out


def add_patch(text, span, layer, box):
    s, e = span
    block = text[s:e]
    cut = block.rstrip().rfind(";")
    c = box.center()
    patch = f"\n      NEW {layer} ( {c.x} {c.y} ) RECT ( {box.left - c.x} {box.bottom - c.y} {box.right - c.x} {box.top - c.y} ) "
    return text[:s] + block[:cut].rstrip() + patch + block[cut:] + text[e:]


def apply_move(text, span, kind, x, y, nx, ny):
    s, e = span
    block = text[s:e]
    lower, via = ("MET1", "VIA1") if kind == "v1" else ("MET2", "VIA2")
    m = re.search(rf"(NEW|ROUTED) {lower} \( {x} {y} \) ({via}_\w+)", block)
    link = f"( {nx} {ny} ) ( * {y} )" if nx == x else f"( {nx} {ny} ) ( {x} * )"
    links = ["MET2"] if kind == "v1" else ["MET2", "MET3"]
    new = f"{m.group(1)} {lower} ( {nx} {ny} ) {m.group(2)}" + "".join(f"\n      NEW {lk} {link}" for lk in links)
    return text[:s] + block[:m.start()] + new + block[m.end():] + text[e:]


def main():
    din, dout, tlef, clef, cgds, lmap, top = sys.argv[1:8]
    d2g = os.path.join(HERE, "def2gds.py")
    if not os.path.exists(d2g):
        d2g = os.path.join(os.path.dirname(os.path.abspath(din)), "def2gds.py")
    fx = Fixer({"def2gds": d2g, "tlef": os.path.abspath(tlef), "clef": os.path.abspath(clef),
                "cgds": os.path.abspath(cgds), "lmap": os.path.abspath(lmap), "top": top})
    R = fx.rule
    text = open(din, encoding="utf-8").read()
    unit = int(re.search(r"UNITS DISTANCE MICRONS (\d+)", text).group(1))
    ly = fx.layout(text)
    if abs(ly.dbu * unit - 1) > 1e-9:
        sys.exit("fix_via_stack: DEF units and GDS database unit differ")
    pairs = fx.pairs(ly)
    print(f"VIA2-VIA1 pairs closer than {R['V2V1']:g} um: {len(pairs)}")
    step, n = fx.um(ly, STEP_GRIDS * R["grid"]), int(round(MAXMOVE_UM / (STEP_GRIDS * R["grid"])))
    half = fx.um(ly, R["cut"] / 2)
    failed = 0
    for c1, c2 in pairs:
        x1, y1 = c1.x, c1.y
        net, s, e = net_span(text, x1, y1)
        if not net:
            print(f"  ({x1/unit:.3f}, {y1/unit:.3f}): the VIA1 is not a signal route via; not repaired")
            failed += 1
            continue
        box = db.Box(min(c1.x, c2.x), min(c1.y, c2.y), max(c1.x, c2.x), max(c1.y, c2.y)).enlarged(fx.um(ly, 4), fx.um(ly, 4))
        base = fx.violations(ly, box)
        pin = fx.pin_metal(ly, c1)
        has_v2 = re.search(rf"MET2 \( {c2.x} {c2.y} \) VIA2_\w+", text[s:e]) is not None
        cands = []
        for k in range(1, n + 1):
            d = k * step
            for dx, dy in ((d, 0), (-d, 0), (0, d), (0, -d)):
                g1 = abs(x1 + dx - c2.x) + abs(y1 + dy - c2.y) - abs(x1 - c2.x) - abs(y1 - c2.y)
                cands.append((k, -g1, "v1", x1, y1, x1 + dx, y1 + dy))
                if has_v2:
                    g2 = abs(c2.x + dx - x1) + abs(c2.y + dy - y1) - abs(c2.x - x1) - abs(c2.y - y1)
                    cands.append((k, -g2, "v2", c2.x, c2.y, c2.x + dx, c2.y + dy))
        cands.sort()
        if DEBUG:
            print(f"    net {net}: base {base}")
        done = False
        for _, _, kind, ox, oy, nx, ny in cands:
            if kind == "v1" and not (db.Region(db.Box(nx - half, ny - half, nx + half, ny + half)) - pin).is_empty():
                continue                          # a moved VIA1 cut must land fully on the original pin metal
            cand = apply_move(text, (s, e), kind, ox, oy, nx, ny)
            lyc = fx.layout(cand)
            v = fx.violations(lyc, box)
            worse = {k2: (base[k2], v[k2]) for k2 in v if v[k2] > (0 if k2 == "V2V1" else base[k2])}
            sh = fx.shorts(ly, lyc, db.Box(ox, oy, ox, oy).enlarged(1, 1), box)
            if sh:
                worse["short"] = sh
            if DEBUG:
                print(f"    try {kind} ({nx/unit:.3f}, {ny/unit:.3f}): {worse or 'ok'}")
            if not worse:
                text, ly = cand, lyc              # later checks use the repaired layout
                print(f"  net {net}: {kind.upper()} ({ox/unit:.3f}, {oy/unit:.3f}) -> ({nx/unit:.3f}, {ny/unit:.3f}) um, "
                      f"links added; local check {v}")
                done = True
                break
        if not done:
            print(f"  net {net}: VIA1 ({x1/unit:.3f}, {y1/unit:.3f}) / VIA2 pair could not be separated; not repaired")
            failed += 1
    repaired = len(pairs) - failed
    notches = fx.notches(ly)
    print(f"same-net notches narrower than the MET2/MET3 spacing: {len(notches)}")
    for layer, nb in notches:
        owners = [n for n, (boxes, _, _) in net_rects(text, layer, R, unit).items()
                  if any(b.touches(nb) for b in boxes)]
        win = nb.enlarged(fx.um(ly, 3), fx.um(ly, 3))
        base = fx.violations(ly, win)
        ok = False
        if len(owners) == 1:
            nets = net_rects(text, layer, R, unit)
            cand = add_patch(text, nets[owners[0]][1:], layer, nb)
            lyc = fx.layout(cand)
            v = fx.violations(lyc, win)
            key = "N" + layer[-1]
            worse = {k: (base[k], v[k]) for k in v if v[k] > (0 if k == key else base[k])}
            sh = fx.shorts(ly, lyc, nb.enlarged(1, 1), win)
            if sh:
                worse["short"] = sh
            if DEBUG:
                print(f"    notch {layer} {nb}: {worse or 'ok'}")
            if not worse:
                text, ly, ok = cand, lyc, True
                print(f"  net {owners[0]}: {layer} notch at ({nb.center().x/unit:.3f}, {nb.center().y/unit:.3f}) um, "
                      f"{nb.width()/unit:g} x {nb.height()/unit:g} um filled")
        if ok:
            repaired += 1
        else:
            print(f"  {layer} notch at ({nb.center().x/unit:.3f}, {nb.center().y/unit:.3f}) um (nets {owners}): not repaired")
            failed += 1
    shutil.rmtree(fx.work, ignore_errors=True)
    open(dout, "w", encoding="utf-8").write(text)
    print(f"wrote {dout}: repaired {repaired}, left {failed}")
    sys.exit(1 if failed else 0)


main()
