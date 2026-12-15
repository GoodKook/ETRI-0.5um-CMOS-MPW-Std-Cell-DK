# ETRI05_12T_openflow v1.3 — ETRI 0.5 µm 12-track standard cells for open-source flows

ETRI NSPL 0.5 µm 2P3M 5 V digital standard-cell library (38 cells, 12-track / 36 µm rows) packaged for
Yosys, OpenSTA, magic, netgen, ngspice, KLayout and LEF/DEF-based place-and-route.
Built by ADLab on 2026-12-06 from the ETRI kit `NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_PnR`.

![ADLab](doc/adlab_lab_logo.png)

**Author:** Prof. isn't it, Dept. of Electronic Engineering, SeoulTech — ADLab (Advanced beyond circuit Design Lab.)
· Website: [ad-lab-seoultech.jexone-nam.chatgpt.site](https://ad-lab-seoultech.jexone-nam.chatgpt.site)
· YouTube: [www.youtube.com/@jaewonnam-z2y](https://www.youtube.com/@jaewonnam-z2y)

> **Licence.** Everything here is derived from the ETRI NSPL PDK. Distribute only to users who hold the
> ETRI PDK licence. The magic technology file and scripts were written by ADLab.

## Contents

| Folder | Files | Use with |
|---|---|---|
| `lef/` | `NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_tech.lef`, `NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std.lef` (ETRI originals) | OpenROAD/qflow/any LEF reader, magic `lef read`, KLayout |
| `lib/` | `NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std_tt.lib` (ETRI original, TT 5.0 V 25 °C, NLDM); 25 PVT files `…_std_<tt/ss/ff/sf/fs>_<4p50/5p00/5p50>v_<m40/27/85>c.lib` (derived by ADLab, see below) | Yosys `dfflibmap`/`abc`, OpenSTA |
| `gds/` | `NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std.gds`, `NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std.layermap` | KLayout, magic `gds read`, stream-out merge |
| `spice/` | `etri05_12t.spice` (ngspice), `etri05_12t.cdl` (ETRI CDL + fillers), `pex/*.pex.spice`, `models/`, `tb/` | ngspice, Xyce, netgen |
| `verilog/` | `etri05_12t.v` (functional models, pin names fixed) | Yosys, Icarus/Verilator simulation |
| `magic/` | `etri05.tech`, `etri05.magicrc`, `mag/*.mag` | magic layout, DRC (subset), extraction |
| `netgen/` | `etri05_setup.tcl` | netgen LVS |
| `def/` | `shift_reg_8bit.def` + matching `.v`/`.gds` | DEF example (placed and routed, 3 metals) |
| `openroad/` | `etri05_rc_typical.tcl`, `_best`, `_worst` (`set_layer_rc` / `set_wire_rc`) | OpenROAD parasitics estimation |
| `examples/shift_reg_8bit/` | RTL, SDC, `synth.tcl`, `sta_*.tcl`, `run.sh`, reports, wire parasitics `shift_reg_8bit_<typical/best/worst>.spef` | open-flow walk-through |
| `doc/` | `ETRI05_12T_openflow_databook.pdf`, `cells/<CELL>.pdf` | per-cell datasheets |
| `doc/manual/` | `user_guide_en.pdf`, `user_guide_ko.pdf`, `user_guide_fr.pdf` (+ Markdown) | user guide: an 8 × 8 multiplier from RTL to a routed, checked layout (`examples/mult8/run.sh`) |
| `klayout/` | `etri05.lyp` (layer names and colours from the ETRI layer map) | KLayout: `klayout -l klayout/etri05.lyp <file.gds>` |
| `qa/` | `qa_summary.json` and logs | evidence for the checks below |

Proprietary-format views of the ETRI kit (.db, .ndm, TLU+, ICC2 tech) are not included; the wire RC they
carry is provided for open tools as `openroad/*.tcl` and as SPEF for the example (see "Wire parasitics").

## Quick start

```bash
# synthesis + STA (from examples/shift_reg_8bit)
LIB=../../lib/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std_tt.lib yosys -c synth.tcl
sta -no_splash -exit sta_pre.tcl

# ngspice: one cell
cd spice/tb && ngspice -b tb_NAND2X1_sch.sp

# magic: open a cell with the package technology
magic -rcfile magic/etri05.magicrc NAND2X1

# netgen LVS of a magic extraction against the schematic
netgen -batch lvs "NAND2X1.spice NAND2X1" "spice/etri05_12t.spice NAND2X1" netgen/etri05_setup.tcl lvs.out
```

ngspice: `.lib 'spice/models/05cmos_mosfet_corner.lib' TT` (also SS, FF, SF, FS), then
`.include 'spice/etri05_12t.spice'`. The ETRI models are HSPICE ACM=2 cards; ngspice has no ACM, so the
schematic netlist carries the equivalent junction geometry (AS=AD=2·HDIF·W, PS=PD=4·HDIF+2·W, HDIF from the model card).
The PEX netlists already contain the junction capacitance as node capacitors and are left unchanged.
Pin order: schematic netlist = CDL order; PEX netlist = order on its `.subckt` line.

## Verification done while building this package

| Check | Result |
|---|---|
| Pin names identical in LEF / Liberty / Verilog / CDL / GDS | all 38 cells (after the Verilog fixes below) |
| Verilog model ≡ Liberty function (Yosys SAT miter) | 28/28 combinational cells |
| ngspice functional test, schematic netlist | 34/34 cells |
| ngspice functional test, ETRI PEX netlist | 34/34 cells |
| ngspice functional test, magic-extracted netlist | 34/34 cells |
| ngspice INVX1 delay vs Liberty (0.35 ns, 52.2 fF), PEX netlist | tpHL 0.335 / tpLH 0.361 ns vs Liberty 0.355 / 0.382 ns |
| magic DRC (rule subset) on every cell | 38/38 cells clean; a deliberate 0.5 µm MET1 probe is flagged (1 error) |
| magic extraction vs schematic, netgen | 29/34 exact; AOI21X1, NOR2X1, OAI21X1, OAI22X1, TBUFX2: see note |
| magic `lef read` of both LEF files | 0 errors |
| DEF example | not built (needs ADLab Sim for the place-and-route step) |
| Yosys synthesis + OpenSTA on the example (20 ns clock, ideal clock) | TT: setup 15.41 / hold -0.018 ns pre-layout; SS: setup 14.445 / hold 0.013 ns pre-layout; FF: setup 16.11 / hold -0.053 ns pre-layout |
| Wire parasitics (SPEF, OpenROAD RC) | not built (needs ADLab Sim for the routed example) |

| PVT Liberty: ngspice points measured (delay/transition tables) | 178200 / 178200 (3564 arc/state/corner groups, 26 conditions) |
| ngspice reference (TT 5 V 25 °C, ETRI side-input state) vs ETRI TT, every table point | delay: combinational mean -3.8 % (|·| 4.4 %, 95th pct 10.0 %), sequential mean -2.3 % (|·| 2.3 %, 95th pct 5.1 %); transition: combinational mean +2.1 % (|·| 4.2 %, 95th pct 15.1 %); input pin C mean -12.9 % (|·| 12.9 %, 95th pct 38.2 %) |
| ngspice timing checks (10 % clock-to-Q push-out for setup/recovery) vs ETRI TT, all 5×5 points | 14 tables, worst |difference| 0.338 ns (per table in `qa_summary.json`) |
| Process order SS ≥ TT ≥ FF at each of the 5 V/T points | delay 17860/17875 points; output transition 16787/17875 (the exceptions are small, mostly fall transitions) |
| 25 PVT Liberty read by OpenSTA / Yosys | 38 cells each, 0 OpenSTA warnings, Yosys ok |
| Example STA over the 25 PVT corners (pre-layout) | worst setup 14.445 ns at ss_4p50v_85c; worst hold -0.094 ns at sf_5p50v_85c (`examples/shift_reg_8bit/pvt_summary.txt`) |

Notes
- **Verilog fixes.** The ETRI Verilog used `E` for the tri-state enable and `G` for the latch clock, while
  LEF, Liberty, CDL and GDS use `EN` and `CLK`: TBUFX1: pin E -> EN; TBUFX2: pin E -> EN; LATCHX1: pin G -> CLK.
- **netgen on NOR2X1, AOI21X1, OAI21X1, OAI22X1, TBUFX2.** The layout stacks series transistors in a
  different input order (and TBUFX2 splits its M=2 stacks) than the schematic. The ETRI Calibre LVS deck
  matches these with `LVS RECOGNIZE GATES ALL` / `LVS REDUCE SPLIT GATES`; netgen has no gate recognition
  and reports them. The magic-extracted netlists of these cells pass the ngspice functional test.
- **magic DRC** implements width/space/enclosure rules of NWELL, ACT, POLY1, CONT, MET1-3, VIA1-2 from the
  ETRI Calibre deck (rule names are in the messages). It is a design aid; sign-off uses the ETRI decks.
- **Pre-layout hold.** With an ideal clock and the SDC hold uncertainty of 0.1 ns, the direct Q→D path
  of the shift register misses hold by a few ps; the ADLab P&R inserts hold buffers (see `pnr_report.txt`).

## Wire parasitics

The ETRI tech LEF has no layer resistance or capacitance, and the kit's wire RC exists only in
commercial formats (TLU+, ITF, Assura ICT). Without wire RC, post-route STA in open tools treats every
wire as ideal. This package adds:

- **`examples/shift_reg_8bit/shift_reg_8bit_typical|best|worst.spef`** — wire parasitics of the routed example, written
  from ADLab's post-route model: an RC tree per net from the routed metal (ETRI sheet and via resistance of
  the RC corner) and the net capacitance from ADLab's native extraction with the ETRI Assura ICT files of the
  same corner, spread over the tree by wire length. `run.sh` uses typical with TT, worst with SS and best
  with FF; `sta_post_nowire_*.rpt` are the same runs without wires.
- **`openroad/etri05_rc_<corner>.tcl`** — `set_layer_rc` for MET1–MET3 and VIA1–VIA2 per ETRI Assura ICT corner,
  for OpenROAD's `estimate_parasitics`: each metal extracted by ADLab's straight-wire PEX at the default
  width, C per µm = ground C next to a neighbour + coupling to two neighbours at routing-pitch spacing
  (isolated C in a comment); via R from the Design Rule p.41.

Notes: ADLab's built-in STA and OpenSTA differ in absolute slack on the same netlist even without wires
(slew propagation and constraint handling); compare wire effects within one tool. At 0.5 µm the wires
of this small example add little delay — the SPEF matters for long nets and large designs.

Capacitance corners: ADLab's native PEX (engine v55+) calibrates every RC corner: the ETRI Design Rule p.42
table for typical, scaled for best/worst by the PDK caps2d field-solver corner ratios, which gives
best < typical < worst. The SPEF and OpenROAD files use each corner's C directly. Totals are in
`qa/qa_summary.json` → `spef`.

## PVT Liberty (derived by ADLab)

ETRI supplies only the TT Liberty (5.0 V, 25 °C). The package adds 25 PVT files — MOS corner TT, SS, FF, SF,
FS × (4.5 V, −40 °C), (4.5 V, 85 °C), (5.0 V, 27 °C), (5.5 V, −40 °C), (5.5 V, 85 °C) — all made the same way:

- every point of every delay/transition table is simulated in ngspice on the ETRI PEX netlist with the ETRI
  corner models (`05cmos_mosfet_corner.lib`), at the reference (TT, 5.0 V, 25 °C = the ETRI TT condition)
  and at each PVT point; corner value = ETRI TT value × ngspice(corner) / ngspice(reference), or + the
  difference where the reference value is below 0.3 ns;
- the measurement follows the ETRI tables: for a combinational arc with several sensitizing side-input
  states, the state whose reference delay best matches the ETRI TT table is used (ETRI characterizes one
  state per arc); for the three-state outputs the table load index includes the output pin capacitance
  (0.154 / 0.224 pF), so the external load is index − pin capacitance;
- timing checks (setup, hold, recovery, removal of DFFPOSX1, DFFNEGX1, DFFSRX1, LATCHX1) are measured in
  ngspice too: setup/recovery = smallest separation with ≤ 10 % clock-to-Q push-out, hold/removal = smallest
  separation that keeps the stored value (latch setup: stored value). This reproduces the ETRI TT tables
  (see the check above). The reference is measured at all 5×5 points, the PVT corners at 3×3 points (the
  ratios in between are interpolated); the corner tables use the same ratio / difference rule;
- one factor per cell: three-state enable/disable (the cell's A→Y ratio) and the DFFSRX1 non-sequential
  R/S checks (clear/preset ratio); internal power (V/5 V)²; input pin capacitance by the simulated charge ratio;
- leakage is left at the TT value: the ngspice device leakage of these models is below 0.1 pA, under the
  simulator's numerical floor;
- the ETRI model file notes that temperature parameters are preliminary; the temperature effect comes from
  the coefficients present in the cards.

Use them for multi-corner STA; they are not ETRI sign-off data. ADLab's earlier Xyce PVT set (used for
its RV32I chip STA) is not shipped: its timing checks were measured on a 0.25 ns step and read 0.3–0.8 ns
below the ETRI setup values. Re-run with `scripts/build_corners.py --force` (about an hour on 44 cores).
