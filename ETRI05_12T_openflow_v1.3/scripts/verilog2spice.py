#!/usr/bin/env python3
"""Write a structural Verilog netlist of standard cells as a SPICE netlist with VDD / VSS connected,
using the cell pin order of the package SPICE library (for LVS: the Verilog netlist has no power pins).
usage: python3 verilog2spice.py <netlist.v> <cells.spice> <top> > out.spice"""
import re
import sys

vfile, lib, top = sys.argv[1:4]
order = {}
for line in open(lib, encoding="utf-8", errors="replace"):
    t = line.split()
    if t and t[0].lower() == ".subckt":
        order[t[1]] = t[2:]
text = re.sub(r"//.*", "", open(vfile, encoding="utf-8").read())
mod = re.search(r"module\s+" + re.escape(top) + r"\s*\((.*?)\);(.*?)endmodule", text, re.S)
body = mod.group(2)
widths = {}
for kind, rng, names in re.findall(r"\b(input|output|inout)\s*(\[\s*\d+\s*:\s*\d+\s*\])?\s*([^;]+);", body):
    for n in names.replace(" ", "").split(","):
        if rng:
            hi, lo = map(int, re.findall(r"\d+", rng))
            widths[n] = [f"{n}[{i}]" for i in range(min(hi, lo), max(hi, lo) + 1)]
        else:
            widths[n] = [n]
ports = [b for n in [x.strip() for x in mod.group(1).split(",")] for b in widths.get(n, [n])]


def net(n):
    n = n.strip()
    return n[1:].strip() if n.startswith("\\") else n


print(f"* {top}: from {vfile}, power pins VDD / VSS added")
print(f".subckt {top} {' '.join(ports)} VDD VSS")
for cell, inst, conns in re.findall(r"^\s*(\w+)\s+(\\?\S+)\s*\((.*?)\);", body, re.S | re.M):
    if cell not in order:
        continue
    pins = dict((p, net(n)) for p, n in re.findall(r"\.(\w+)\s*\(\s*([^()]*?)\s*\)", conns))
    pins.setdefault("VDD", "VDD")
    pins.setdefault("VSS", "VSS")
    print(f"X{net(inst)} " + " ".join(pins.get(p, "NC_" + net(inst) + "_" + p) for p in order[cell]) + f" {cell}")
print(".ends")
