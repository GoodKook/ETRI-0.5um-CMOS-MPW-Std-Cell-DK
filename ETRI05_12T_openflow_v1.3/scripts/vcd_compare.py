#!/usr/bin/env python3
"""Compare two VCD files (top-level signals) at every clock rising edge.  Standard library only.
usage: python3 vcd_compare.py rtl.vcd gate.vcd [signals...]"""
import sys

def read_vcd(path):
    ids, vals, t, out, depth = {}, {}, 0, [], 0
    for line in open(path, encoding="utf-8"):
        tok = line.split()
        if not tok:
            continue
        if tok[0] == "$scope":
            depth += 1
        elif tok[0] == "$upscope":
            depth -= 1
        elif tok[0] == "$var" and depth == 1:
            ids[tok[3]] = tok[4]
        elif tok[0].startswith("#"):
            out.append((t, dict(vals)))
            t = int(tok[0][1:])
        elif tok[0][0] == "b" and len(tok) == 2 and tok[1] in ids:
            vals[ids[tok[1]]] = tok[0][1:]
        elif tok[0][0] in "01xz" and tok[0][1:] in ids:
            vals[ids[tok[0][1:]]] = tok[0][0]
    out.append((t, dict(vals)))
    return out


def edges(trace):
    prev, res = "0", []
    for t, v in trace:
        c = v.get("clk", "0")
        if prev == "0" and c == "1":
            res.append((t, v))
        prev = c
    return res


if __name__ == "__main__":
    a, b = read_vcd(sys.argv[1]), read_vcd(sys.argv[2])
    sigs = sys.argv[3:] or ["q", "carry"]
    ea, eb = edges(a), edges(b)
    bad = [(t, s, x.get(s), y.get(s)) for (t, x), (_, y) in zip(ea, eb) for s in sigs if x.get(s) != y.get(s)]
    same = not bad and len(ea) == len(eb)
    print(f"compared {len(ea)} clock edges, signals {', '.join(sigs)}: " + ("identical" if same else f"{len(bad)} differences"))
    for t, s, x, y in bad[:10]:
        print(f"  t={t} {s}: {x} vs {y}")
    sys.exit(0 if same else 1)
