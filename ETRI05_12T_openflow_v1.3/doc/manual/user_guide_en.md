# ETRI 0.5 µm 12-track standard cells with open-source tools — user guide

ETRI05_12T_openflow v1.3 · 2026-12-06

This guide takes one design — an 8 × 8 multiplier — from Verilog to a placed, routed and checked layout,
using the open-source tools the package supports. On the way it explains what each tool reads and writes,
how to read every result file, and what the layout looks like. Every command in this guide was run on the
package while the guide was built; every number, excerpt and picture comes from that run.

The flow, in the order of the chapters:

- **RTL simulation** (Yosys) — does the Verilog do what we want?
- **Synthesis** (Yosys) — turn the Verilog into ETRI standard cells
- **Gate-level simulation** (Yosys) — does the cell netlist still behave the same?
- **Static timing** (OpenSTA) — is it fast enough, before and after layout, at several corners?
- **Place and route** (OpenROAD) — put the cells in rows, build the clock tree and draw the wires
- **DRC** (magic) — are the drawing rules respected?
- **LVS** (netgen) — does the layout implement exactly the netlist?
- **Cell simulation** (ngspice) — what does one cell do at transistor level?
- **Layout views** (KLayout, magic) — looking at cells and blocks

All files are in `examples/mult8/`. `run.sh` there runs the whole flow.

## 1. Before you start

### 1.1 Tools

| Tool | Used for | Checked with |
|---|---|---|
| Yosys | RTL and gate-level simulation, synthesis | Yosys 0.71+140 |
| OpenSTA (`sta`) | static timing analysis | OpenSTA 3.2.0 |
| ngspice | transistor-level simulation | ngspice 47 |
| magic 8.3 | layout viewer/editor, DRC, extraction | magic 8.3.704 |
| netgen 1.5 | LVS (netlist comparison) | netgen 1.5 |
| KLayout (application and Python module, `pip install klayout`) | layout viewer, pictures | KLayout 0.30.14 |
| Python 3 | helper scripts | Python 3.9 or later |
| OpenROAD | floorplan, placement, clock tree, routing (Chapter 8) | OpenROAD build ? |

The tools are found on `PATH`. To use other installs, set `YOSYS`, `STA`, `NGSPICE`, `MAGIC`, `NETGEN`,
`OPENROAD` or `PYTHON` before running `run.sh`.

OpenROAD is rarely packaged by Linux distributions. A prebuilt binary is available from the `litex-hub`
conda channel and installs into a folder of your own, without administrator rights:

```bash
conda create -y -p ~/tools/openroad-env -c litex-hub -c conda-forge openroad
export OPENROAD=~/tools/openroad-env/bin/openroad
```

Without OpenROAD, `run.sh` skips the place-and-route step and uses the routed layout that comes with the
package (`mult8.def`, `mult8.gds`, …), so every later chapter still works.

### 1.2 Unpack and run everything

```bash
unzip ETRI05_12T_openflow_v1.3.zip
cd ETRI05_12T_openflow_v1.3/examples/mult8
./run.sh
```

`run.sh` prints one line per step; the complete output is in Appendix B. Each chapter below runs one step
by hand so that you can see the files and change them.

### 1.3 What is in the package

| Folder | Content |
|---|---|
| `lib/` | Liberty timing models: the ETRI TT original and 25 PVT corners |
| `lef/` | abstract layout (size, pins, blockages) of the 38 cells and the routing layers |
| `gds/` | full mask layout of the cells and the GDS layer map |
| `verilog/` | functional models of the cells |
| `spice/` | ngspice netlists (schematic and ETRI extracted), corner models, one testbench per cell |
| `magic/`, `netgen/` | magic technology file and cells, netgen LVS setup |
| `klayout/` | `etri05.lyp`: KLayout layer names and colours |
| `def/`, `openroad/` | a second routed example (DEF), wire RC settings for OpenROAD |
| `examples/` | this guide's multiplier (`mult8/`) and a shift register with corner sweeps (`shift_reg_8bit/`) |
| `doc/` | this guide, the databook and one datasheet per cell |

### 1.4 Five ideas you will meet

**Standard cells and rows.** Every logic gate is a pre-drawn layout of the same height (a *row*). Cells are
placed side by side in rows; the power rails at the top (VDD) and bottom (VSS) of each cell join into
continuous lines, and rows are flipped every other time so that neighbouring rows share a rail.

**Liberty and PVT corners.** A Liberty file describes, for each cell, its logic function, the
capacitance of its inputs and tables of delay versus input transition time and output load. The values
depend on the process (P: slow / typical / fast transistors), the supply voltage (V) and the temperature
(T). Each combination is a *corner*; the package has the ETRI TT corner and 25 more.

**Setup, hold and slack.** A flip-flop needs its data input stable some time before the clock edge
(*setup*) and some time after it (*hold*). The *slack* is the margin: positive means the requirement is met.
Setup is checked with the slowest corner, hold with the fastest.

**Parasitics.** After layout, every wire adds resistance and capacitance. They are written to a SPEF file
and read by the timing tool to update the delays.

**DRC and LVS.** DRC (design rule check) verifies the geometry against the process rules (widths,
spacings, enclosures). LVS (layout versus schematic) extracts the transistors and connections from the
layout and compares them with the netlist.

## 2. The library at a glance

### 2.1 A cell's layout

![NAND2X1: outline, row height, power rails and pins](figures/cell_annotated.png)

The picture shows NAND2X1 from the package GDS with the KLayout layer file. The pink rectangle is the cell
outline from the LEF (the *abutment box*): 36 µm high for every cell, and a multiple of the 3.2 µm site wide.
The PMOS transistors sit in the n-well at the top, the NMOS transistors at the bottom; the two vertical red
lines are the gates (POLY1). Inputs A and B and output Y are MET1 pins in the middle of the cell, where the
router reaches them through VIA1 from MET2.

### 2.2 Layers

| Layer | GDS layer/datatype | Use |
|---|---|---|
| NWELL | 2/0 | n-well (body of the PMOS) |
| ACT | 11/0 | active area (source, drain, channel) |
| POLY1 | 12/0 | gate polysilicon |
| NSD / PSD | 14/0 / 15/0 | n+ / p+ implant |
| CONT | 31/0 | contact from active or poly to MET1 |
| MET1 | 32/0 | metal 1: cell wiring, pins, power rails |
| VIA1 | 33/0 | via MET1–MET2 |
| MET2 | 34/0 | metal 2: vertical routing |
| VIA2 | 35/0 | via MET2–MET3 |
| MET3 | 36/0 | metal 3: horizontal routing |
| MET1TXT / MET2TXT / MET3TXT | 42/0 / 44/0 / 46/0 | pin and net labels |

Open any GDS with these names and colours: `klayout -l ../../klayout/etri05.lyp <file.gds>`.

### 2.3 The LEF view of a cell

Place-and-route tools do not need the transistors, only the outline, the pins and the obstructions. That is
the LEF:

```text
MACRO NAND2X1
  CLASS CORE ;
  ORIGIN 0 0 ;
  FOREIGN NAND2X1 0 0 ;
  SIZE 9.6 BY 36 ;
  SYMMETRY X Y ;
  SITE core ;
  PIN A
    DIRECTION INPUT ;
    USE SIGNAL ;
    PORT
      LAYER MET1 ;
        RECT 0.6 15.5 2.6 18.7 ;
    END
  END A
  PIN B
    DIRECTION INPUT ;
    USE SIGNAL ;
    PORT
      LAYER MET1 ;
        RECT 7 15.5 9 18.7 ;
    END
  END B
  PIN VDD
```

`SIZE 9.6 BY 36` is the outline in µm, `SITE core` the placement grid, `SYMMETRY X Y` allows flipping. Each
`PIN` gives its direction and the rectangles (`RECT x1 y1 x2 y2`, µm) where the router may connect on the
named layer.

### 2.4 The Liberty view of a cell

Timing tools read the Liberty. This is the rise delay table of INVX1's output in the ETRI TT file:

```text
cell_rise(tmg_ntin_oload_5x5) {
          index_1("0.15, 0.35, 0.7, 1.3, 2.2");
          index_2("0.0034, 0.0133, 0.0522, 0.2043, 1.2");
          values("0.226, 0.2426, 0.3069, 0.5601, 2.218",\
                 "0.2968, 0.3149, 0.3822, 0.6313, 2.284",\
                 "0.3911, 0.4129, 0.4931, 0.7645, 2.405",\
                 "0.5163, 0.5436, 0.6414, 0.9617, 2.618",\
                 "0.6644, 0.6979, 0.8175, 1.199, 2.957");
        }
```

`index_1` is the input transition time (ns), `index_2` the output load (pF); `values` has one row per input
transition and one column per load, in ns. A tool interpolates between the points. The same table exists
for the fall delay and for the output transition times. The picture shows the middle row of this table and
of the same table at the slow and fast corners:

![INVX1 delay versus load at three corners](figures/delay_corners.png)

### 2.5 Choosing a corner

The 25 corner files are named `…_std_<process>_<voltage>v_<temperature>c.lib` with process tt, ss, ff,
sf or fs, voltage 4p50, 5p00 or 5p50 and temperature m40, 27 or 85. For a quick check use three:

| Purpose | Corner | Why |
|---|---|---|
| nominal | `tt` (ETRI original, 5.0 V, 25 °C) | typical silicon |
| setup (is it fast enough?) | `ss_4p50v_85c` | slow transistors, low voltage, hot |
| hold (is anything too fast?) | `ff_5p50v_m40c` | fast transistors, high voltage, cold |

## 3. The example design

`mult8.v` multiplies two 8-bit numbers. Inputs and output are registered: `a` and `b` are captured on a
clock edge, and the product `p` appears on the next one. Between the input and output registers is pure
logic — this is the path whose speed we will measure.

```verilog
// 8 x 8 unsigned multiplier with registered inputs and output
// a, b are captured on a rising clock edge; p = a * b appears one clock later.
module mult8 (input clk, input rst_n, input [7:0] a, input [7:0] b, output reg [15:0] p);
  reg [7:0] ra, rb;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      ra <= 8'd0; rb <= 8'd0; p <= 16'd0;
    end else begin
      ra <= a; rb <= b;
      p  <= ra * rb;
    end
endmodule
```

`tb_mult8.v` drives and checks it. Yosys simulates only synthesizable code, so the test is itself a small
circuit: a 16-bit LFSR produces a new pseudo-random `a` and `b` every cycle, a reference product is delayed
like the design, and `err` counts every cycle where `p` differs. `ok` goes high once the first result is
valid and stays high while there is no error.

```verilog
// Self-checking stimulus for Yosys "sim": a 16-bit LFSR drives a and b; a reference product,
// delayed like the design, is compared with p every cycle. err counts mismatches.
module tb_mult8 (input clk, input rst_n, output [7:0] a, output [7:0] b, output [15:0] p,
                 output [15:0] expect, output ok, output [7:0] err);
  reg [15:0] lfsr;
  reg [15:0] e1, e2;
  reg [1:0] valid;
  reg [7:0] nerr;
  wire fb = lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10];
  assign a = lfsr[7:0];
  assign b = lfsr[15:8];
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      lfsr <= 16'hACE1; e1 <= 16'd0; e2 <= 16'd0; valid <= 2'd0; nerr <= 8'd0;
    end else begin
      lfsr <= {lfsr[14:0], fb};
      e1 <= a * b;
      e2 <= e1;
      valid <= {valid[0], 1'b1};
      if (valid[1] && p != e2) nerr <= nerr + 8'd1;
    end
  assign expect = e2;
  assign ok = valid[1] && (nerr == 8'd0);
  assign err = nerr;
  mult8 dut (.clk(clk), .rst_n(rst_n), .a(a), .b(b), .p(p));
endmodule
```

## 4. RTL simulation (Yosys)

```bash
yosys -q -p "read_verilog mult8.v tb_mult8.v; prep -top tb_mult8; sim -clock clk -resetn rst_n -n 40 -vcd rtl.vcd"
```

`prep` elaborates the design, `sim` toggles `clk`, holds `rst_n` low for the first cycle, runs 40 cycles and
writes all signals to `rtl.vcd` (open it with any VCD viewer, for example GTKWave). The first cycles:

![RTL simulation: a and b change every cycle, p follows two clock edges later, err stays 0](figures/rtl_waveform.png)

Read it from left to right: after reset, `a` = 225 and `b` = 172; two clock edges later `p` = 38700 =
225 × 172. `ok` rises when the first product is valid and `err` stays 0: the RTL is correct.

## 5. Synthesis (Yosys)

`synth.tcl` turns the Verilog into a netlist of ETRI cells:

```tcl
# Yosys: map mult8 onto the ETRI 12T cells (LIB = Liberty file)
yosys -import
set LIB $::env(LIB)
read_verilog mult8.v
synth -top mult8 -flatten
dfflibmap -liberty $LIB
abc -liberty $LIB -D 50000
opt_clean
hilomap -singleton -hicell TIEHIX1 Y -locell TIELOX1 Y
setundef -zero
splitnets
opt_clean -purge
stat -liberty $LIB
write_verilog -noattr -noexpr mult8.yosys.v
```

Line by line: `synth` optimizes the logic generically (the `*` becomes adders); `dfflibmap` replaces the
flip-flops with library flip-flops; `abc` maps the logic onto the library gates using their timing
(`-D` is the target delay in ps); `hilomap -singleton` creates one TIEHIX1 for constant ones; `splitnets`
and `opt_clean -purge` leave a clean netlist that every tool reads; `stat` prints the cell count and area.

```bash
LIB=../../lib/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std_tt.lib yosys -c synth.tcl > synth.log
```

Result: 348 cells, 220377.6 µm² of cell area (0.220 mm²):

| Cell | Count | Area (µm²) |
|---|---|---|
| AND2X1 | 4 | 1843.2 |
| AOI21X1 | 15 | 6912.0 |
| AOI22X1 | 6 | 3456.0 |
| DFFSRX1 | 32 | 70041.6 |
| INVX1 | 29 | 6681.6 |
| MUX2X1 | 1 | 576.0 |
| NAND2X1 | 80 | 27648.0 |
| NAND3X1 | 20 | 9216.0 |
| NOR2X1 | 28 | 9676.8 |
| NOR3X1 | 2 | 921.6 |
| OAI21X1 | 25 | 11520.0 |
| OAI22X1 | 4 | 2304.0 |
| OR2X1 | 2 | 921.6 |
| TIEHIX1 | 1 | 230.4 |
| XNOR2X1 | 63 | 43545.6 |
| XOR2X1 | 36 | 24883.2 |

The 32 flip-flops are DFFSRX1 because the registers have an asynchronous reset; their unused set
inputs are tied high by the single TIEHIX1. The XOR/XNOR gates are the sum bits of the adders, the
NAND/NOR/AOI/OAI gates the carries and partial products. The netlist is `mult8.yosys.v`.

## 6. Gate-level simulation (Yosys)

```text
# Yosys: simulate the synthesized gate netlist; cell behaviour comes from the Liberty functions
read_liberty -ignore_miss_func ../../lib/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std_tt.lib
read_verilog mult8.yosys.v tb_mult8.v
hierarchy -top tb_mult8
proc
flatten
sim -clock clk -resetn rst_n -n 40 -vcd gate.vcd
```

```bash
yosys -q -s gate_sim.ys
python3 vcd_compare.py rtl.vcd gate.vcd p ok err
```

`read_liberty` turns the logic function of every cell in the Liberty file into a simulation model, so the
netlist runs with the same stimulus. `vcd_compare.py` compares the two waveforms at every rising clock edge:
40 edges, `identical`.

## 7. Static timing before layout (OpenSTA)

### 7.1 Constraints

`mult8.sdc` tells the timing tool what "fast enough" means:

```tcl
# 50 ns clock (20 MHz); inputs arrive 5 ns after the clock, outputs are needed 5 ns before the next one
create_clock -name clk -period 50 [get_ports clk]
set_input_delay  5 -clock clk [get_ports {a[*] b[*] rst_n}]
set_output_delay 5 -clock clk [get_ports {p[*]}]
set_input_transition 0.5 [all_inputs]
set_load 0.05 [all_outputs]
```

A 50 ns clock (20 MHz). Inputs arrive 5 ns after a clock edge, outputs must be ready
5 ns before the next one, inputs switch in 0.5 ns and each output drives 0.05 pF.

### 7.2 The timing script

```tcl
# OpenSTA: one Liberty corner (LIB), a netlist (NETLIST) and, after layout, wire parasitics (SPEF)
read_liberty $::env(LIB)
read_verilog $::env(NETLIST)
link_design mult8
read_sdc mult8.sdc
# after layout: wire parasitics, and the clock arrives through the clock tree (propagated, not ideal)
if {[info exists ::env(SPEF)] && $::env(SPEF) ne ""} {
  read_spef $::env(SPEF)
  set_propagated_clock [all_clocks]
}
# 1) the critical flip-flop-to-flip-flop path (the multiplier itself)
report_checks -path_delay max -from [all_registers -clock_pins] -to [all_registers -data_pins] -fields {slew cap fanout} -digits 3
# 2) worst path of every path group (incl. inputs, outputs and the asynchronous reset), setup and hold
report_checks -path_delay max -digits 3
report_checks -path_delay min -digits 3
puts "worst setup slack [format %.3f [worst_slack -max]]"
puts "worst hold slack [format %.3f [worst_slack -min]]"
foreach {kind dly} {setup max hold min} {
  set p [find_timing_paths -from [all_registers -clock_pins] -to [all_registers -data_pins] -path_delay $dly]
  puts "reg-to-reg $kind slack [format %.3f [get_property [lindex $p 0] slack]]"
}
```

It reads one Liberty corner (`LIB`), a netlist (`NETLIST`) and the constraints, and — after layout — the
wire parasitics (`SPEF`). It reports the critical flip-flop-to-flip-flop path first, then the worst path of
every group, and prints the worst slacks.

```bash
for c in tt ss_4p50v_85c ff_5p50v_m40c; do
  LIB=../../lib/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std_$c.lib NETLIST=mult8.yosys.v SPEF= \
    sta -no_splash -exit sta.tcl > sta_pre_$c.rpt
done
```

| Corner | Flip-flop setup slack (ns) | Flip-flop hold slack (ns) | Worst setup (ns) | Worst hold (ns) |
|---|---|---|---|---|
| TT 5.0 V 25 °C (ETRI) | 23.680 | 2.856 | 23.680 | 2.856 |
| SS 4.5 V 85 °C | 14.595 | 3.820 | 14.595 | 2.999 |
| FF 5.5 V −40 °C | 30.245 | 2.161 | 30.245 | 2.161 |

All slacks are positive at the three corners: the multiplier works at 20 MHz even with slow
silicon at 4.5 V and 85 °C. Wires are still ideal here; Chapter 11 adds them.

## 8. Place and route (OpenROAD)

### 8.1 What the step does

```bash
$OPENROAD -no_init -exit pnr.tcl > pnr.log
G=../../gds/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std
cp mult8.def mult8_route.def
python3 fix_via_stack.py mult8_route.def mult8.def ../../openroad/etri05_tech_openroad.lef \
  ../../openroad/etri05_std_openroad.lef $G.gds $G.layermap mult8
python3 def2gds.py mult8.def ../../openroad/etri05_tech_openroad.lef ../../openroad/etri05_std_openroad.lef \
  $G.gds $G.layermap mult8 mult8.gds
for c in typical best worst; do
  python3 def2spef.py mult8.def ../../openroad/etri05_std_openroad.lef ../../openroad/etri05_rc_$c.tcl mult8_$c.spef
done
```

`pnr.tcl` takes the synthesized netlist `mult8.yosys.v`; `fix_via_stack.py` repairs its DEF (8.5), and the two
other helper scripts turn the DEF into a GDS and into SPEF files. Together they write:

| File | Written by | Content |
|---|---|---|
| `mult8.def` | `pnr.tcl`, `fix_via_stack.py` | the placed and routed block: die, rows, every cell position, every wire and via (after the repair of 8.5) |
| `mult8_route.def` | `pnr.tcl` | the same block as the router wrote it, before the repair |
| `mult8_pnr.v` | `pnr.tcl` | the netlist after P&R: the synthesized cells, the clock-tree and hold buffers, and the fillers |
| `route_drc.rpt` | `pnr.tcl` | rule violations left by the detailed router (empty when there are none) |
| `pnr.log` | `pnr.tcl` | the OpenROAD log, ending with the slack at the three corners and the number of route violations |
| `mult8.gds` | `def2gds.py` | the full mask layout: cell layouts from the package GDS, wires, vias and pin names |
| `mult8_typical.spef`, `mult8_best.spef`, `mult8_worst.spef` | `def2spef.py` | wire R and C of every net at the three RC corners (Chapter 11) |

OpenROAD writes no GDS itself: `def2gds.py` (KLayout Python module) puts the cell layouts of the package GDS
under the placed instances and adds the routed wires and vias with the layer numbers of the layer map, the
pin names on the text layers and a VDD/VSS label on the power ring. `def2spef.py` turns every routed segment
into a resistor and a capacitance with the per-µm values of the RC file, and every via into a resistor.

On a desktop PC the whole step takes a few minutes; most of it is detailed routing.

### 8.2 The script, stage by stage

```tcl
# OpenROAD: floorplan, power grid, placement, clock tree, routing for mult8 (run: openroad -no_init -exit pnr.tcl)
set P ../..
set L $P/lib/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std
set_thread_count 4

# read: OpenROAD copies of the LEFs (see the guide, 8.3), three timing corners, netlist, constraints, wire RC
read_lef $P/openroad/etri05_tech_openroad.lef
read_lef $P/openroad/etri05_std_openroad.lef
# timing corners: OpenROAD up to 26Q2 uses define_corners + read_liberty -corner; newer OpenROAD (OpenSTA scenes)
# reads the libraries first and names each corner with define_scene. The corner names are the same in both.
set libs [list tt ${L}_tt.lib ss ${L}_ss_4p50v_85c.lib ff ${L}_ff_5p50v_m40c.lib]
if {[info commands define_corners] ne ""} {
  define_corners {*}[dict keys $libs]
  dict for {c f} $libs { read_liberty -corner $c $f }
} else {
  dict for {c f} $libs { read_liberty $f }
  dict for {c f} $libs { define_scene $c -liberty $f }
}
read_verilog mult8.yosys.v
link_design mult8
read_sdc mult8.sdc
source $P/openroad/etri05_rc_corners.tcl

# floorplan: rows of the 'core' site, routing tracks, I/O pins on the boundary
initialize_floorplan -utilization 55 -aspect_ratio 1.0 -core_space 24 -site core
make_tracks
place_pins -hor_layers MET3 -ver_layers MET2

# power: MET1 rails on the cell rows, a MET2/MET3 ring, horizontal MET3 straps across the ring
add_global_connection -net VDD -pin_pattern {^VDD$} -power
add_global_connection -net VSS -pin_pattern {^VSS$} -ground
set_voltage_domain -name CORE -power VDD -ground VSS
define_pdn_grid -name core -voltage_domains CORE
add_pdn_ring -grid core -layers {MET3 MET2} -widths {6 6} -spacings {3 3} -core_offsets {4 4}
add_pdn_stripe -grid core -layer MET1 -width 2 -followpins -extend_to_core_ring
add_pdn_stripe -grid core -layer MET3 -width 6 -pitch 120 -offset 60 -extend_to_core_ring
add_pdn_connect -grid core -layers {MET1 MET2}
add_pdn_connect -grid core -layers {MET2 MET3}
pdngen

# placement and electrical repair (slew, load, fanout)
global_placement -density 0.6
estimate_parasitics -placement
repair_design
detailed_placement

# clock tree, then hold repair at all three corners. Newer OpenROAD takes the range of its buffer
# characterization from Liberty max_transition only (else error CTS-0107); the ETRI Liberty has none, so pass
# the largest input transition and the max_capacitance of the root buffer from the TT Liberty (in s and F)
if {[info commands configure_cts_characterization] ne ""} {
  set f [open ${L}_tt.lib]; set t [read $f]; close $f
  regexp -indices {cell\s*\(\s*"?CLKBUFX4"?\s*\)} $t b
  set c [string range $t [lindex $b 1] [string first "\n  cell(" $t [lindex $b 1]]]
  set s 0; set cap 0
  foreach {- i} [regexp -all -inline {index_1\s*\(\s*"([^"]*)"} $c] { foreach v [split $i ,] { set s [expr {max($s, $v)}] } }
  foreach {- v} [regexp -all -inline {max_capacitance\s*:\s*([\d.eE+-]+)} $c] { set cap [expr {max($cap, $v)}] }
  configure_cts_characterization -max_slew [expr {$s * 1e-9}] -max_cap [expr {$cap * 1e-12}]
}
clock_tree_synthesis -root_buf CLKBUFX4 -buf_list {CLKBUFX1 CLKBUFX2 CLKBUFX4}
set_propagated_clock [all_clocks]
estimate_parasitics -placement
repair_timing -hold
detailed_placement
filler_placement {FILLX4 FILLX3 FILLX2 FILLX1}
check_placement

# routing on MET2 (vertical) and MET3 (horizontal); MET1 stays inside the cells
set_routing_layers -signal MET2-MET3 -clock MET2-MET3
global_route
# Newer OpenROAD (e.g. 26Q2) takes the detailed-routing range from set_routing_layers and rejects the two layer options
# of detailed_route (DRT-0509); older builds ignore set_routing_layers there and would also route on MET1, so they
# get the options. The report path is set once for the router and the count below.
set drt_layers {-bottom_routing_layer MET2 -top_routing_layer MET3}
if {[catch {info body detailed_route} b] || [string match {*deprecated*set_routing_layers*} $b]} { set drt_layers {} }
set route_drc_report route_drc.rpt
file mkdir [file dirname $route_drc_report]
detailed_route -output_drc $route_drc_report -verbose 1 {*}$drt_layers

# results
estimate_parasitics -global_routing
set k [expr {[info commands define_corners] ne "" ? "-corner" : "-scene"}]
foreach c {tt ss ff} {
  puts "corner $c: worst setup slack [format %.3f [worst_slack -max $k $c]], worst hold slack [format %.3f [worst_slack -min $k $c]]"
}
set n 0
if {[file exists $route_drc_report]} {
  set f [open $route_drc_report]; set n [llength [regexp -all -inline {violation type} [read $f]]]; close $f
}
puts "route violations $n"
write_def mult8.def
write_verilog mult8_pnr.v
```

- **Read.** The OpenROAD copies of the technology and cell LEFs (8.3), the Liberty files of three corners
  (TT, SS 4.5 V 85 °C, FF 5.5 V −40 °C, named `tt`, `ss`, `ff`), the netlist, the constraints and the wire RC
  of the three RC corners (`openroad/etri05_rc_corners.tcl`: typical RC with TT, worst with SS, best with FF).
  OpenROAD up to 26Q2 sets up the corners with `define_corners`; newer releases (26Q4) replaced it with
  `define_scene`, and the script uses whichever the installed OpenROAD has.
- **Floorplan.** `initialize_floorplan` makes a square core for 55 % cell utilization out of rows of
  the `core` site (the cell height of the library), with 24 µm around it for the power ring.
  `make_tracks` lays the routing grid from the pitches in the tech LEF; `place_pins` spreads the 34 I/O pins
  over the boundary.
- **Power.** `pdngen` draws a MET2/MET3 ring around the core, MET1 rails along every row (on top of the
  cells' own VDD/VSS rails) running out to the ring, and horizontal MET3 straps across the core joined to the
  ring. There are no MET2 straps over the cells: their input pins are reached from MET2, and a MET2 strap would
  cover some of them.
- **Placement.** `global_placement` spreads the cells to shorten the wires, `repair_design` fixes slew and
  load limits with buffers, `detailed_placement` snaps every cell onto a legal site.
- **Clock tree.** `clock_tree_synthesis` builds a buffered tree from the `CLKBUFX*` cells so that every
  flip-flop sees the clock at nearly the same time. From here the clock is *propagated*: its real arrival
  time through the tree is used instead of an ideal edge.
- **Hold repair.** `repair_timing -hold` adds delay buffers where data arrives too early, at all three corners
  at once. The slow corner matters most here: its clock tree is slower, so a path from an input can be too
  fast for a flip-flop at SS even when it is fine at TT (the asynchronous reset `rst_n` is such a path).
- **Fillers.** `filler_placement` fills the empty sites with `FILLX*` so that the wells and rails are
  continuous.
- **Routing.** `global_route` assigns each net to a coarse grid; `detailed_route` draws the exact wires and
  vias on MET2 (vertical) and MET3 (horizontal). MET1 is left to the cells: the router reaches a pin with a
  VIA1 dropped onto the pin's MET1. The layer range is set once with `set_routing_layers`. OpenROAD 26Q2 and
  later take it from there and stop on the old `-bottom_routing_layer`/`-top_routing_layer` options of
  `detailed_route`; older releases still need those options (without them they also route on MET1), so the
  script passes them only to a `detailed_route` that accepts them.
- **Results.** The slacks are printed per corner (wires estimated from the global routes), then the DEF and
  the netlist are written.

### 8.3 Two LEF files made for OpenROAD

The detailed router (TritonRoute) needs three things the ETRI LEFs do not say in the form it expects. The
package therefore carries an OpenROAD copy of each LEF in `openroad/`; the originals in `lef/` are unchanged.
The numbers come from the ETRI LEF and the ETRI DRC rules, nothing is invented:

| File | Change | Why |
|---|---|---|
| `etri05_tech_openroad.lef` | the contact via rule on POLY1 is removed; one fixed via (`VIA1_C`, `VIA2_C`) is added per remaining via rule, built from the rule's own cut size and enclosures | TritonRoute routes only on metal layers and needs a single-cut via for each layer pair |
| `etri05_tech_openroad.lef` | VIA2 gets `SPACING 0.6 LAYER VIA1` (and the same with `SAMENET`) | ETRI rule 11.VIA2.S: VIA2 at least 0.6 µm from VIA1 and never stacked on it; the ETRI LEF does not carry this rule |
| `etri05_std_openroad.lef` | the cell blockages written as `LAYER VIA1 SPACING 0.6` (the contacts under MET1) become plain VIA1 blockages, each made 0.2 µm smaller on every side | ETRI rule 9.VIA1.S: VIA1 at least 0.6 µm from a contact. The router ignores the 0.6 written on the blockage and keeps its own 0.8 µm VIA1 spacing instead, which leaves some input pins without a legal via; 0.8 µm from the shrunk blockage is exactly 0.6 µm from the contact |

### 8.4 The result

| Item | Result |
|---|---|
| die | ? µm × ? µm, 0 rows |
| placed components | ?: 348 synthesized cells, 0 clock buffers, 0 hold/repair buffers, 0 fillers |
| signal nets | 0, routed on MET2 and MET3 |
| total routed wire | ? mm, ? pF (typical RC) |
| detailed-route violations | ? |
| slack in OpenROAD, TT (setup / hold) | ? ns / ? ns |
| slack in OpenROAD, SS (setup / hold) | ? ns / ? ns |
| slack in OpenROAD, FF (setup / hold) | ? ns / ? ns |

The end of `pnr.log` — the last detailed-routing pass and the summary lines printed by `pnr.tcl`:

```text

```

`Total wire length` is split per layer: all wiring is on MET2 and MET3; MET1 carries no wire, the router only
drops a VIA1 onto each pin. The up-via summary counts VIA1 (MET1 → MET2) and VIA2 (MET2 → MET3).
OpenROAD's slacks use wires estimated from the global routes; Chapter 11 recomputes them from the SPEF of the
exact routes with OpenSTA, which is the number to trust.

![The routed multiplier (mult8.gds, KLayout with the package layer file)](figures/mult8_layout.png)

The rows of cells run horizontally; the green active areas and red gates are the transistors, blue MET1 is
the cell wiring, magenta MET2 and teal MET3 are the signal wires; the MET2/MET3 ring and straps carry VDD and
VSS. A zoom into the middle:

![Zoom into the routed block](figures/mult8_zoom.png)

The DEF describes the same layout as text — die, rows, every placed cell and every routed wire:

```text
...
...
```

`DIEAREA` and coordinates are in 1/1000 µm. A `ROW` line gives its origin, orientation (N or FS, flipped)
and number of sites. Each component has its cell and position; each net lists its pins and the routed
segments (`MET2 ( x y ) ( * y2 )`: a vertical MET2 wire, `*` repeats the previous coordinate).

To look at the block in OpenROAD's own viewer: `$OPENROAD -gui`, then in its Tcl console
`read_lef …; read_def mult8.def` (the two LEF files of 8.3).

### 8.5 Repair after routing (`fix_via_stack.py`)

The OpenROAD detailed router can leave two kinds of error that its own report (`route_drc.rpt`) does not list
but the ETRI DRC rules forbid:

- a VIA2 that overlaps, or comes too close to, the VIA1 of the same net on a cell pin (rule 11.VIA2.S: VIA2 is
  never stacked on VIA1). It appears with OpenROAD 26Q2 and 26Q4 and, more rarely, with older releases;
- a notch narrower than the metal spacing inside the MET2 or MET3 of one net (seen with 26Q4: a short MET3 jog
  next to a VIA2).

`run.sh` therefore keeps the router's DEF as `mult8_route.def` and writes the repaired `mult8.def` with
`fix_via_stack.py` before the GDS and the SPEF files are made. The script builds the layout with `def2gds.py`,
moves the VIA2 (or the VIA1, which must stay on its pin) a short straight distance with a MET2/MET3 link back to
its old place, and fills each notch with a small patch. It keeps a change only if the layout around it gains no
spacing, notch or contact-clearance error and no short to another net. The rule values come from the OpenROAD
LEFs and the layer map. When there is nothing to repair, `mult8.def` is an exact copy of `mult8_route.def`; when
something cannot be repaired, the script stops `run.sh`. The repaired block is checked like any other in
Chapters 9 to 11, and the ETRI Calibre or Assura deck remains the final check.

## 9. DRC (magic)

### 9.1 One cell

```tcl
# magic (batch): DRC and extraction of the NAND2X1 cell with the package technology
load NAND2X1
select top cell
drc check
drc catchup
puts "DRC errors: [drc listall count total]"
extract all
ext2spice lvs
ext2spice -o NAND2X1.spice
quit -noprompt
```

```bash
magic -dnull -noconsole -rcfile ../../magic/etri05.magicrc magic_nand2.tcl > magic_nand2.log
```

DRC errors: 0. `-dnull -noconsole` runs magic without a window; the rc file loads the package
technology and the cell library. To work with the window, start
`magic -rcfile ../../magic/etri05.magicrc NAND2X1` (type `see no boundary` to hide the outline layer):

![magic with NAND2X1: layer palette on the right, DRC status in the title bar](figures/gui_magic.png)

### 9.2 The whole block

```tcl
# magic (batch): read the routed mult8 GDS, run DRC on the whole block, extract it for LVS
gds read mult8.gds
load mult8
select top cell
drc check
drc catchup
puts "DRC errors: [drc listall count total]"
extract all
ext2spice lvs
ext2spice -o mult8_ext.spice
quit -noprompt
```

```bash
magic -dnull -noconsole -rcfile ../../magic/etri05.magicrc magic_block.tcl > magic_block.log
```

DRC errors on the routed multiplier: None. The same script extracts the block's transistors and
connections to `mult8_ext.spice` for LVS. The magic rules are a subset of the ETRI rules (widths, spacings,
enclosures); sign-off DRC uses the ETRI Calibre deck.

## 10. LVS (netgen)

### 10.1 One cell

```bash
netgen -batch lvs "NAND2X1.spice NAND2X1" "../../spice/etri05_12t.spice NAND2X1" ../../netgen/etri05_setup.tcl lvs_nand2.out
```

Result: `Circuits match uniquely`. The layout netlist that magic extracted:

```spice
* NGSPICE file created from NAND2X1.ext - technology: etri05

.global VSUBS 

.subckt NAND2X1 B VSS Y A VDD
M1000 VSS B a_375_190# VSS nmos4 w=6u l=0.5u
+  ad=16.5p pd=17.5u as=6.3p ps=8.1u
M1001 Y A VDD VDD pmos4 w=6u l=0.5u
+  ad=6.3p pd=8.1u as=15.3p ps=17.1u
M1002 a_375_190# A Y VSS nmos4 w=6u l=0.5u
+  ad=6.3p pd=8.1u as=16.5p ps=17.5u
M1003 VDD B Y VDD pmos4 w=6u l=0.5u
+  ad=15.3p pd=17.1u as=6.3p ps=8.1u
.ends
```

Each `M` line is one transistor: drain, gate, source, body, model, width and length; `ad/as/pd/ps` are the
drain and source areas and perimeters measured from the layout. netgen matches these four transistors with
the schematic of NAND2X1.

### 10.2 The whole block

The netlist from P&R is Verilog without power pins, so it is first written as SPICE with VDD and VSS
connected:

```bash
python3 verilog2spice.py mult8_pnr.v ../../spice/etri05_12t.spice mult8 > mult8_pnr.spice
netgen -batch source netgen_block.tcl
```

```text

```

```tcl
# netgen: layout netlist of the routed block vs the routed gate netlist (cells from the package SPICE)
# mult8_pnr.spice is mult8_pnr.v with the power pins connected (verilog2spice.py); the filler cells in it have
# no devices and are flattened away by netgen
set lay [readnet spice mult8_ext.spice]
set sch [readnet spice ../../spice/etri05_12t.spice]
readnet spice mult8_pnr.spice $sch
# logically interchangeable inputs: some cells draw their series stacks in another order than the
# schematic, so netgen may pair A with B inside the cell; declaring the inputs permutable keeps the block level
# comparison consistent
foreach {cell groups} {NAND2X1 {{A B}} NOR2X1 {{A B}} AND2X1 {{A B}} OR2X1 {{A B}} XOR2X1 {{A B}} XNOR2X1 {{A B}}
                       NAND3X1 {{A B C}} NOR3X1 {{A B C}} AOI21X1 {{A B}} OAI21X1 {{A B}}
                       AOI22X1 {{A B} {C D}} OAI22X1 {{A B} {C D}}} {
  foreach g $groups {
    foreach p [lrange $g 1 end] {
      foreach f [list $lay $sch] { catch {permute "$cell $f" [lindex $g 0] $p} }
    }
  }
}
lvs "$lay mult8" "$sch mult8" ../../netgen/etri05_setup.tcl lvs_block.out
```

Two things are worth knowing. The filler cells are in the netlist but have no transistors; netgen flattens
them away ("Flattening unmatched subcell FILLX4 …" in the log is expected). And interchangeable inputs are
declared permutable: a few cells draw their series transistors in another order than the schematic, so netgen
may pair A with B inside the cell; this keeps the block comparison consistent. Result: `None`.

```text

```

The left column is the layout, the right the netlist: the same number of every cell, the same number of
devices and nets.

## 11. Wire parasitics and timing after layout

### 11.1 SPEF

```text
...
```

The SPEF files come from `def2spef.py` (Chapter 8.1). The header gives the units (ns, pF, Ω). Each `*D_NET`
is one net with its total wire capacitance; `*CONN` lists the pins it connects (`*I` instance pins, `*P`
ports, with direction: `O` drives the net, `I` loads it), `*CAP` the capacitance at each node of the wire
tree and `*RES` the resistance between nodes (a wire segment or a via). Node names are `net:number`; a node
on a pin carries the pin's name. Pin capacitances are not in the file: they stay in the Liberty
(`PIN_CAP NONE`).

There is one file per RC corner of the ETRI metal stack (`openroad/etri05_rc_<corner>.tcl`): typical; best
(thicker metal, lower R, but higher above the substrate); worst (thinner metal, higher R, but closer to the
substrate). Because thickness and height move together, the capacitance changes much less between the
corners than the resistance does; the total wire C of the three files is in the table of 11.2.

### 11.2 Timing with the wires

```bash
for p in "tt typical" "ss_4p50v_85c worst" "ff_5p50v_m40c best"; do
  set -- $p
  LIB=../../lib/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std_$1.lib NETLIST=mult8_pnr.v SPEF=mult8_$2.spef \
    sta -no_splash -exit sta.tcl > sta_post_$1.rpt
done
```

| Corner / RC | Flip-flop setup slack (ns) | Flip-flop hold slack (ns) | Worst setup (ns) | Worst hold (ns) | Wire C (pF) |
|---|---|---|---|---|---|


The wires cost ? ns of setup slack at TT. At the slow corner the multiplier would still run up to
about ? MHz. The critical path at TT, as OpenSTA reports it:

```text

```

How to read it: each line is a pin on the path. `Cap` is the load the driving pin sees (cell inputs and wire,
pF), `Slew` the transition time there, `Delay` the time added by that cell or wire and `Time` the running
total. The path starts at a flip-flop's clock pin (`CLK` → `Q`), crosses the multiplier logic and ends at the
`D` pin of an output flip-flop. The second part gives the time the data is required: the next clock edge
minus the flip-flop's setup time. Slack = required − arrival.

## 12. A cell at transistor level (ngspice)

`inv_delay.sp` simulates INVX1 from its ETRI extracted netlist with the ETRI TT model, at one point of the
Liberty table (0.7 ns input transition, 0.0522 pF load):

```spice
* INVX1 (ETRI PEX netlist) delay at 0.7 ns input slew and 0.0522 pF load, TT 5 V 25 C
.lib '../../spice/models/05cmos_mosfet_corner.lib' TT
.include '../../spice/pex/INVX1.pex.spice'
.temp 25
VDD vdd 0 5
* 0.7 ns 20-80 % slew = 1.1667 ns 0-100 % ramp
VIN a 0 PULSE(0 5 2n 1.1667n 1.1667n 10n 24n)
* PEX pin order: A VDD VSS Y
X1 a vdd 0 y INVX1
CL y 0 0.0522p
.tran 0.005n 26n
.meas tran tphl TRIG v(a) VAL=2.5 RISE=1 TARG v(y) VAL=2.5 FALL=1
.meas tran tplh TRIG v(a) VAL=2.5 FALL=1 TARG v(y) VAL=2.5 RISE=1
.control
run
wrdata inv_delay.dat v(a) v(y)
.endc
.end
```

```bash
ngspice -b inv_delay.sp > inv_delay.log
```

| | ngspice (ns) | Liberty TT (ns) | Difference |
|---|---|---|---|
| fall delay (tpHL) | 0.408 | 0.426 | −4.2 % |
| rise delay (tpLH) | 0.469 | 0.493 | −4.8 % |

![INVX1 input and output in ngspice](figures/inv_delay.png)

Delays are measured between the 50 % points of input and output, as in the Liberty file. The ETRI models are
HSPICE cards with ACM=2; ngspice has no ACM, so the schematic netlist `spice/etri05_12t.spice` gives the
junction areas and perimeters explicitly, and the extracted netlists already contain the junction
capacitances. `spice/tb/` has a functional testbench for every cell (`ngspice -b tb_NAND2X1_pex.sp`).

## 13. Looking at layouts (KLayout)

```bash
klayout -l ../../klayout/etri05.lyp mult8.gds
```

![KLayout with the routed multiplier: cell tree on the left, layer list with names on the right](figures/gui_klayout.png)

The layer list on the right comes from `etri05.lyp`: hide a layer by clicking it, show one alone with
right-click → "Show only selected". The cell tree on the left lists the library cells placed in the block.
`klayout_view.py` makes the pictures of this guide with the KLayout Python module (`python3 klayout_view.py`).

## 14. Troubleshooting

| Problem | Remedy |
|---|---|
| e-mail rejects the zip | Gmail and others block `.lib` files even inside a zip; share the zip as a file link |
| `netgen` cannot load `libtcl` | add the Tcl library folder to `LD_LIBRARY_PATH` |
| `sta: command not found` | OpenSTA is often not packaged; build it from source and set `STA` |
| OpenSTA reports a syntax error in a Yosys netlist | keep `splitnets` and `opt_clean -purge` before `write_verilog` (Chapter 5) |
| magic shows a black cell | the outline layer is drawn on top: `see no boundary` |
| magic cannot find a cell | start it with `-rcfile ../../magic/etri05.magicrc` |
| ngspice warns about `acm` | expected: the cards are HSPICE ACM=2; use the package netlists as shown |
| block LVS mismatch on decaps or on swapped inputs | use `netgen_block.tcl` as is (Chapter 10.2) |
| slack differs between two tools | compare the wire models first (none, SPEF, layer RC) |

## Appendix A. Cells

| Cell | Function (Liberty) | Area (µm²) |
|---|---|---|
| INVX1 | Y = (!A) | 230.4 |
| INVX2 | Y = (!A) | 345.6 |
| INVX4 | Y = (!A) | 576.0 |
| INVX8 | Y = (!A) | 921.6 |
| BUFX2 | Y = (A) | 345.6 |
| BUFX4 | Y = (A) | 460.8 |
| CLKBUFX1 | Y = (A) | 576.0 |
| CLKBUFX2 | Y = (A) | 921.6 |
| CLKBUFX4 | Y = (A) | 1152.0 |
| NAND2X1 | Y = (!(A & B)) | 345.6 |
| NAND3X1 | Y = !(A & B & C) | 460.8 |
| NOR2X1 | Y = (!(A + B)) | 345.6 |
| NOR3X1 | Y = !(A + B + C) | 460.8 |
| AND2X1 | Y = (A & B) | 460.8 |
| AND2X2 | Y = (A & B) | 576.0 |
| OR2X1 | Y = (A + B) | 460.8 |
| OR2X2 | Y = (A + B) | 576.0 |
| XOR2X1 | Y = (A ^ B) | 691.2 |
| XNOR2X1 | Y = (!(A ^ B)) | 691.2 |
| AOI21X1 | Y = !((A & B)+C) | 460.8 |
| AOI22X1 | Y = (!((A & B) + (C & D))) | 576.0 |
| OAI21X1 | Y = (!((A+B) & C)) | 460.8 |
| OAI22X1 | Y = (!((A + B) & (C + D))) | 576.0 |
| MUX2X1 | Y = (((!A)&S)+((!B)&(!S))) | 576.0 |
| HAX1 | S = ((A ^ B)); CO = ((A & B)) | 806.4 |
| FAX1 | S = (A ^ B ^ CI); CO = ((A & B) + (B & CI) + (A & CI)) | 1497.6 |
| TBUFX1 | Y = !A | 460.8 |
| TBUFX2 | Y = !A | 576.0 |
| LATCHX1 | Q = IQ | 691.2 |
| DFFPOSX1 | Q = IQ | 1267.2 |
| DFFNEGX1 | Q = IQ | 1267.2 |
| DFFSRX1 | Q = IQ | 2188.8 |
| TIEHIX1 | Y = 1 | 230.4 |
| TIELOX1 | Y = 0 | 230.4 |
| FILLX1 | — | 115.2 |
| FILLX2 | — | 230.4 |
| FILLX3 | — | 345.6 |
| FILLX4 | — | 460.8 |

## Appendix B. Output of run.sh

```text
== 1 RTL simulation (Yosys sim)
== 2 synthesis (Yosys)
      348  2.2E+05 cells
   Chip area for module '\mult8': 220377.600000
== 3 gate-level simulation (Yosys sim)
compared 40 clock edges, signals p, ok, err: identical
== 4 static timing before layout (OpenSTA): TT, SS, FF
tt worst setup slack 23.680 worst hold slack 2.856 reg-to-reg setup slack 23.680 reg-to-reg hold slack 2.856 
ss_4p50v_85c worst setup slack 14.595 worst hold slack 2.999 reg-to-reg setup slack 14.595 reg-to-reg hold slack 3.820 
ff_5p50v_m40c worst setup slack 30.245 worst hold slack 2.161 reg-to-reg setup slack 30.245 reg-to-reg hold slack 2.161 
== 5 cell simulation (ngspice)
tphl                =  4.07830e-10 targ=  2.99118e-09 trig=  2.58335e-09
tplh                =  4.69198e-10 targ=  1.42192e-08 trig=  1.37501e-08
== 6 cell DRC and extraction (magic)
DRC errors: 0
== 7 cell LVS (netgen)
Final result: Circuits match uniquely.
== 8 place and route (OpenROAD)
OpenROAD (set OPENROAD) or openroad/etri05_rc_corners.tcl not found: using the routed layout that comes with the package
== 12 layout pictures (KLayout Python module)
wrote nand2x1.png
```

## Appendix C. Example files

Every source file of the example is printed in this guide. The same files, sorted by flow step, are in the
public repository under `examples/mult8/` and on every release as `ADLab_ETRI05_OpenFlow_guide_examples_v<version>.zip`
(https://github.com/j1-nam-seoultech/ADLab-ETRI05-OpenFlow/releases). In your package they are already side by side in `examples/mult8/`; `install.sh <package folder>`
copies the zip's files there (it fills the slew and load of `inv_delay.sp` from your TT Liberty).

| Folder | Files | Chapter |
|---|---|---|
| `rtl/` | `mult8.v`, `tb_mult8.v` | 3, 4 |
| `constraints/` | `mult8.sdc` | 7.1 |
| `synthesis/` | `synth.tcl` | 5 |
| `simulation/` | `gate_sim.ys`, `vcd_compare.py`, `inv_delay.sp` | 6, 12 |
| `timing/` | `sta.tcl` | 7, 11 |
| `pnr/` | `pnr.tcl`, `fix_via_stack.py`, `def2gds.py`, `def2spef.py` | 8 |
| `verification/` | `magic_nand2.tcl`, `magic_block.tcl`, `verilog2spice.py`, `netgen_block.tcl` | 9, 10 |
| `view/` | `klayout_view.py` | 13 |
| `.` | `run.sh`, `install.sh` | 1.2 |
