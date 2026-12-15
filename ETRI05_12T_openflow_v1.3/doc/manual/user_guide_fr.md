# Cellules standard ETRI 0,5 µm 12 pistes avec des outils open source — guide d'utilisation

ETRI05_12T_openflow v1.3 · 2026-12-06

Ce guide fait passer un circuit — un multiplieur 8 × 8 — du Verilog jusqu'à un dessin placé, routé et vérifié,
avec les outils open source pris en charge par le paquet. En chemin, il explique ce que chaque outil lit et
écrit, comment lire chaque fichier de résultat et à quoi ressemble le dessin. Toutes les commandes de ce guide
ont été exécutées sur le paquet lors de la génération du guide ; tous les chiffres, extraits et images
proviennent de cette exécution.

La chaîne d'outils, dans l'ordre des chapitres :

- **Simulation RTL** (Yosys) — le Verilog fait-il ce que l'on veut ?
- **Synthèse** (Yosys) — transformer le Verilog en cellules standard ETRI
- **Simulation au niveau portes** (Yosys) — la netlist de cellules se comporte-t-elle toujours de la même façon ?
- **Analyse temporelle statique** (OpenSTA) — est-ce assez rapide, avant et après le dessin, dans plusieurs coins ?
- **Placement et routage** (OpenROAD) — ranger les cellules en rangées, construire l'arbre d'horloge et tracer les fils
- **DRC** (magic) — les règles de dessin sont-elles respectées ?
- **LVS** (netgen) — le dessin réalise-t-il exactement la netlist ?
- **Simulation d'une cellule** (ngspice) — que fait une cellule au niveau transistor ?
- **Vues du dessin** (KLayout, magic) — regarder les cellules et les blocs

Tous les fichiers se trouvent dans `examples/mult8/`. Le script `run.sh` de ce dossier exécute toute la chaîne.

## 1. Avant de commencer

### 1.1 Outils

| Outil | Utilisation | Version vérifiée |
|---|---|---|
| Yosys | simulation RTL et au niveau portes, synthèse | Yosys 0.71+140 |
| OpenSTA (`sta`) | analyse temporelle statique | OpenSTA 3.2.0 |
| ngspice | simulation au niveau transistor | ngspice 47 |
| magic 8.3 | visualisation/édition du dessin, DRC, extraction | magic 8.3.704 |
| netgen 1.5 | LVS (comparaison de netlists) | netgen 1.5 |
| KLayout (application et module Python, `pip install klayout`) | visualisation du dessin, images | KLayout 0.30.14 |
| Python 3 | scripts d'aide | Python 3.9 ou plus récent |
| OpenROAD | plan de masse, placement, arbre d'horloge, routage (chapitre 8) | OpenROAD build ? |

Les outils sont cherchés dans le `PATH`. Pour utiliser d'autres installations, définissez `YOSYS`, `STA`,
`NGSPICE`, `MAGIC`, `NETGEN`, `OPENROAD` ou `PYTHON` avant de lancer `run.sh`.

OpenROAD est rarement fourni par les distributions Linux. Un binaire précompilé est disponible sur le canal
conda `litex-hub` et s'installe dans un dossier personnel, sans droits d'administrateur :

```bash
conda create -y -p ~/tools/openroad-env -c litex-hub -c conda-forge openroad
export OPENROAD=~/tools/openroad-env/bin/openroad
```

Sans OpenROAD, `run.sh` saute l'étape de placement et routage et utilise le dessin routé fourni avec le paquet
(`mult8.def`, `mult8.gds`, …) ; tous les chapitres suivants fonctionnent donc quand même.

### 1.2 Décompresser et tout exécuter

```bash
unzip ETRI05_12T_openflow_v1.3.zip
cd ETRI05_12T_openflow_v1.3/examples/mult8
./run.sh
```

`run.sh` affiche une ligne par étape ; la sortie complète se trouve en annexe B. Chaque chapitre ci-dessous
exécute une étape à la main, pour que vous puissiez voir les fichiers et les modifier.

### 1.3 Contenu du paquet

| Dossier | Contenu |
|---|---|
| `lib/` | modèles temporels Liberty : l'original ETRI TT et 25 coins PVT |
| `lef/` | dessin abstrait (taille, broches, obstructions) des 38 cellules et des couches de routage |
| `gds/` | dessin complet des masques des cellules et table de correspondance des couches GDS |
| `verilog/` | modèles fonctionnels des cellules |
| `spice/` | netlists ngspice (schéma et extraction ETRI), modèles de coins, un banc de test par cellule |
| `magic/`, `netgen/` | fichier technologique et cellules magic, configuration LVS netgen |
| `klayout/` | `etri05.lyp` : noms et couleurs des couches pour KLayout |
| `def/`, `openroad/` | un second exemple routé (DEF), paramètres RC des fils pour OpenROAD |
| `examples/` | le multiplieur de ce guide (`mult8/`) et un registre à décalage avec balayage des coins (`shift_reg_8bit/`) |
| `doc/` | ce guide, le recueil de fiches et une fiche technique par cellule |

### 1.4 Cinq notions que vous allez rencontrer

**Cellules standard et rangées.** Chaque porte logique est un dessin préétabli de même hauteur (une *rangée*).
Les cellules sont placées côte à côte dans des rangées ; les rails d'alimentation en haut (VDD) et en bas (VSS)
de chaque cellule se rejoignent en lignes continues, et une rangée sur deux est retournée pour que deux rangées
voisines partagent un rail.

**Liberty et coins PVT.** Un fichier Liberty décrit, pour chaque cellule, sa fonction logique, la capacité de
ses entrées et des tables de délai en fonction du temps de transition d'entrée et de la charge de sortie. Les
valeurs dépendent du procédé (P : transistors lents / typiques / rapides), de la tension d'alimentation (V) et
de la température (T). Chaque combinaison est un *coin* ; le paquet contient le coin ETRI TT et 25 autres.

**Setup, hold et marge (slack).** Une bascule a besoin que son entrée de données soit stable un certain temps
avant le front d'horloge (*setup*) et un certain temps après (*hold*). La *marge* (slack) est la réserve :
positive signifie que l'exigence est respectée. Le setup se vérifie dans le coin le plus lent, le hold dans le
plus rapide.

**Parasites.** Après le dessin, chaque fil ajoute de la résistance et de la capacité. Elles sont écrites dans
un fichier SPEF que l'outil d'analyse temporelle lit pour mettre à jour les délais.

**DRC et LVS.** La DRC (design rule check, vérification des règles de dessin) contrôle la géométrie par rapport
aux règles du procédé (largeurs, espacements, recouvrements). Le LVS (layout versus schematic) extrait les
transistors et les connexions du dessin et les compare à la netlist.

## 2. La bibliothèque en bref

### 2.1 Le dessin d'une cellule

![NAND2X1 : contour, hauteur de rangée, rails d'alimentation et broches](figures/cell_annotated.png)

L'image montre NAND2X1 tirée du GDS du paquet, avec le fichier de couches KLayout. Le rectangle rose est le
contour de la cellule issu du LEF (la *boîte d'aboutement*) : 36 µm de haut pour toutes les cellules, et une
largeur multiple du site de 3,2 µm. Les transistors PMOS se trouvent dans le caisson n en haut, les NMOS en bas ;
les deux lignes rouges verticales sont les grilles (POLY1). Les entrées A et B et la sortie Y sont des broches
MET1 au milieu de la cellule, que le routeur atteint par un VIA1 depuis MET2.

### 2.2 Couches

| Couche | Couche/type de données GDS | Utilisation |
|---|---|---|
| NWELL | 2/0 | caisson n (substrat des PMOS) |
| ACT | 11/0 | zone active (source, drain, canal) |
| POLY1 | 12/0 | polysilicium de grille |
| NSD / PSD | 14/0 / 15/0 | implantation n+ / p+ |
| CONT | 31/0 | contact de la zone active ou du poly vers MET1 |
| MET1 | 32/0 | métal 1 : câblage des cellules, broches, rails d'alimentation |
| VIA1 | 33/0 | via MET1–MET2 |
| MET2 | 34/0 | métal 2 : routage vertical |
| VIA2 | 35/0 | via MET2–MET3 |
| MET3 | 36/0 | métal 3 : routage horizontal |
| MET1TXT / MET2TXT / MET3TXT | 42/0 / 44/0 / 46/0 | étiquettes de broches et de nets |

Pour ouvrir un GDS avec ces noms et ces couleurs : `klayout -l ../../klayout/etri05.lyp <file.gds>`.

### 2.3 La vue LEF d'une cellule

Les outils de placement et routage n'ont pas besoin des transistors, seulement du contour, des broches et des
obstructions. C'est le LEF :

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

`SIZE 9.6 BY 36` est le contour en µm, `SITE core` la grille de placement, `SYMMETRY X Y` autorise le
retournement. Chaque `PIN` donne sa direction et les rectangles (`RECT x1 y1 x2 y2`, en µm) où le routeur peut
se connecter sur la couche indiquée.

### 2.4 La vue Liberty d'une cellule

Les outils d'analyse temporelle lisent le Liberty. Voici la table de délai de montée de la sortie d'INVX1 dans
le fichier ETRI TT :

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

`index_1` est le temps de transition d'entrée (ns), `index_2` la charge de sortie (pF) ; `values` contient une
ligne par transition d'entrée et une colonne par charge, en ns. Un outil interpole entre les points. La même
table existe pour le délai de descente et pour les temps de transition de sortie. L'image montre la ligne du
milieu de cette table et de la même table dans les coins lent et rapide :

![Délai d'INVX1 en fonction de la charge dans trois coins](figures/delay_corners.png)

### 2.5 Choisir un coin

Les 25 fichiers de coins s'appellent `…_std_<process>_<voltage>v_<temperature>c.lib`, avec le procédé tt, ss,
ff, sf ou fs, la tension 4p50, 5p00 ou 5p50 et la température m40, 27 ou 85. Pour une vérification rapide,
utilisez-en trois :

| Objectif | Coin | Pourquoi |
|---|---|---|
| nominal | `tt` (original ETRI, 5,0 V, 25 °C) | silicium typique |
| setup (est-ce assez rapide ?) | `ss_4p50v_85c` | transistors lents, tension basse, chaud |
| hold (quelque chose est-il trop rapide ?) | `ff_5p50v_m40c` | transistors rapides, tension haute, froid |

## 3. Le circuit d'exemple

`mult8.v` multiplie deux nombres de 8 bits. Les entrées et la sortie passent par des registres : `a` et `b`
sont capturés sur un front d'horloge, et le produit `p` apparaît au front suivant. Entre les registres d'entrée
et de sortie se trouve de la logique pure — c'est le chemin dont nous allons mesurer la vitesse.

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

`tb_mult8.v` le pilote et le vérifie. Yosys ne simule que du code synthétisable ; le test est donc lui-même un
petit circuit : un LFSR de 16 bits produit à chaque cycle de nouvelles valeurs pseudo-aléatoires de `a` et `b`,
un produit de référence est retardé comme dans le circuit, et `err` compte chaque cycle où `p` diffère. `ok`
passe à 1 dès que le premier résultat est valide et y reste tant qu'il n'y a pas d'erreur.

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

## 4. Simulation RTL (Yosys)

```bash
yosys -q -p "read_verilog mult8.v tb_mult8.v; prep -top tb_mult8; sim -clock clk -resetn rst_n -n 40 -vcd rtl.vcd"
```

`prep` élabore le circuit, `sim` fait basculer `clk`, maintient `rst_n` à 0 pendant le premier cycle, exécute
40 cycles et écrit tous les signaux dans `rtl.vcd` (à ouvrir avec n'importe quel visualiseur VCD, par exemple
GTKWave). Les premiers cycles :

![Simulation RTL : a et b changent à chaque cycle, p suit deux fronts d'horloge plus tard, err reste à 0](figures/rtl_waveform.png)

Lisez de gauche à droite : après la remise à zéro, `a` = 225 et `b` = 172 ; deux fronts d'horloge plus tard,
`p` = 38700 = 225 × 172. `ok` monte quand le premier produit est valide et `err` reste à 0 : le RTL est correct.

## 5. Synthèse (Yosys)

`synth.tcl` transforme le Verilog en une netlist de cellules ETRI :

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

Ligne par ligne : `synth` optimise la logique de façon générique (le `*` devient des additionneurs) ;
`dfflibmap` remplace les bascules par des bascules de la bibliothèque ; `abc` projette la logique sur les
portes de la bibliothèque en tenant compte de leurs délais (`-D` est le délai visé en ps) ;
`hilomap -singleton` crée un seul TIEHIX1 pour les constantes à 1 ; `splitnets` et `opt_clean -purge` laissent
une netlist propre que tous les outils savent lire ; `stat` affiche le nombre de cellules et la surface.

```bash
LIB=../../lib/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std_tt.lib yosys -c synth.tcl > synth.log
```

Résultat : 348 cellules, 220377.6 µm² de surface de cellules (0.220 mm²) :

| Cellule | Nombre | Surface (µm²) |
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

Les 32 bascules sont des DFFSRX1 car les registres ont une remise à zéro asynchrone ; leurs entrées de
mise à un inutilisées sont reliées à 1 par l'unique TIEHIX1. Les portes XOR/XNOR sont les bits de somme des
additionneurs, les portes NAND/NOR/AOI/OAI les retenues et les produits partiels. La netlist est
`mult8.yosys.v`.

## 6. Simulation au niveau portes (Yosys)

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

`read_liberty` transforme la fonction logique de chaque cellule du fichier Liberty en modèle de simulation ;
la netlist tourne donc avec le même stimulus. `vcd_compare.py` compare les deux chronogrammes à chaque front
montant de l'horloge : 40 fronts, `identical`.

## 7. Analyse temporelle avant le dessin (OpenSTA)

### 7.1 Contraintes

`mult8.sdc` indique à l'outil d'analyse temporelle ce que signifie « assez rapide » :

```tcl
# 50 ns clock (20 MHz); inputs arrive 5 ns after the clock, outputs are needed 5 ns before the next one
create_clock -name clk -period 50 [get_ports clk]
set_input_delay  5 -clock clk [get_ports {a[*] b[*] rst_n}]
set_output_delay 5 -clock clk [get_ports {p[*]}]
set_input_transition 0.5 [all_inputs]
set_load 0.05 [all_outputs]
```

Une horloge de 50 ns (20 MHz). Les entrées arrivent 5 ns après un front d'horloge, les
sorties doivent être prêtes 5 ns avant le suivant, les entrées commutent en 0,5 ns et chaque sortie attaque
0,05 pF.

### 7.2 Le script d'analyse temporelle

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

Il lit un coin Liberty (`LIB`), une netlist (`NETLIST`) et les contraintes, et — après le dessin — les
parasites des fils (`SPEF`). Il affiche d'abord le chemin critique de bascule à bascule, puis le pire chemin
de chaque groupe, et imprime les pires marges.

```bash
for c in tt ss_4p50v_85c ff_5p50v_m40c; do
  LIB=../../lib/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std_$c.lib NETLIST=mult8.yosys.v SPEF= \
    sta -no_splash -exit sta.tcl > sta_pre_$c.rpt
done
```

| Coin | Marge de setup bascule (ns) | Marge de hold bascule (ns) | Pire setup (ns) | Pire hold (ns) |
|---|---|---|---|---|
| TT 5.0 V 25 °C (ETRI) | 23.680 | 2.856 | 23.680 | 2.856 |
| SS 4.5 V 85 °C | 14.595 | 3.820 | 14.595 | 2.999 |
| FF 5.5 V −40 °C | 30.245 | 2.161 | 30.245 | 2.161 |

Toutes les marges sont positives dans les trois coins : le multiplieur fonctionne à 20 MHz même avec
du silicium lent à 4,5 V et 85 °C. Les fils sont encore idéaux ici ; le chapitre 11 les ajoute.

## 8. Placement et routage (OpenROAD)

### 8.1 Ce que fait cette étape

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

`pnr.tcl` prend la netlist synthétisée `mult8.yosys.v` ; `fix_via_stack.py` répare son DEF (8.5), et les deux
autres scripts d'aide transforment le DEF en GDS et en fichiers SPEF. Ensemble, ils écrivent :

| Fichier | Écrit par | Contenu |
|---|---|---|
| `mult8.def` | `pnr.tcl`, `fix_via_stack.py` | le bloc placé et routé : puce, rangées, position de chaque cellule, chaque fil et chaque via (après la réparation de 8.5) |
| `mult8_route.def` | `pnr.tcl` | le même bloc tel que le routeur l'a écrit, avant la réparation |
| `mult8_pnr.v` | `pnr.tcl` | la netlist après P&R : les cellules synthétisées, les tampons de l'arbre d'horloge et de hold, et les cellules de remplissage |
| `route_drc.rpt` | `pnr.tcl` | violations de règles laissées par le routeur détaillé (vide s'il n'y en a pas) |
| `pnr.log` | `pnr.tcl` | le journal d'OpenROAD, qui se termine par la marge dans les trois coins et le nombre de violations de routage |
| `mult8.gds` | `def2gds.py` | le dessin complet des masques : dessins des cellules issus du GDS du paquet, fils, vias et noms des broches |
| `mult8_typical.spef`, `mult8_best.spef`, `mult8_worst.spef` | `def2spef.py` | R et C des fils de chaque net dans les trois coins RC (chapitre 11) |

OpenROAD n'écrit pas lui-même de GDS : `def2gds.py` (module Python KLayout) place les dessins des cellules du
GDS du paquet sous les instances placées et ajoute les fils et vias routés avec les numéros de couches de la
table de correspondance, les noms des broches sur les couches de texte et une étiquette VDD/VSS sur l'anneau
d'alimentation. `def2spef.py` transforme chaque segment routé en une résistance et une capacité, avec les
valeurs par µm du fichier RC, et chaque via en une résistance.

Sur un PC de bureau, l'étape entière prend quelques minutes, surtout pour le routage détaillé.

### 8.2 Le script, étape par étape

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

- **Lecture.** Les copies OpenROAD des LEF technologique et des cellules (8.3), les fichiers Liberty de trois
  coins (TT, SS 4,5 V 85 °C, FF 5,5 V −40 °C, nommés `tt`, `ss`, `ff`), la netlist, les contraintes et le RC
  des fils des trois coins RC (`openroad/etri05_rc_corners.tcl` : RC typique avec TT, pire avec SS, meilleur
  avec FF). Jusqu'à 26Q2, OpenROAD définit les coins avec `define_corners` ; les versions suivantes (26Q4)
  l'ont remplacé par `define_scene`, et le script utilise celui que l'OpenROAD installé possède.
- **Plan de masse.** `initialize_floorplan` crée un cœur carré pour 55 % d'occupation par les
  cellules, fait de rangées du site `core` (la hauteur de cellule de la bibliothèque), avec 24 µm
  autour pour l'anneau d'alimentation. `make_tracks` pose la grille de routage à partir des pas du LEF
  technologique ; `place_pins` répartit les 34 broches d'entrée/sortie sur le bord.
- **Alimentation.** `pdngen` trace un anneau MET2/MET3 autour du cœur, des rails MET1 le long de chaque rangée
  (par-dessus les rails VDD/VSS propres aux cellules) qui vont jusqu'à l'anneau, et des sangles horizontales
  MET3 qui traversent le cœur et rejoignent l'anneau. Il n'y a pas de sangles MET2 au-dessus des cellules :
  leurs broches d'entrée sont atteintes depuis MET2, et une sangle MET2 en recouvrirait certaines.
- **Placement.** `global_placement` répartit les cellules pour raccourcir les fils, `repair_design` corrige
  les limites de transition et de charge avec des tampons, `detailed_placement` aligne chaque cellule sur un
  site légal.
- **Arbre d'horloge.** `clock_tree_synthesis` construit un arbre tamponné avec les cellules `CLKBUFX*` pour
  que toutes les bascules reçoivent l'horloge presque au même moment. À partir d'ici, l'horloge est
  *propagée* : on utilise son instant d'arrivée réel à travers l'arbre au lieu d'un front idéal.
- **Réparation du hold.** `repair_timing -hold` ajoute des tampons de retard là où la donnée arrive trop tôt,
  dans les trois coins à la fois. C'est le coin lent qui compte le plus ici : son arbre d'horloge est plus
  lent, si bien qu'un chemin partant d'une entrée peut être trop rapide pour une bascule en SS alors qu'il est
  correct en TT (la remise à zéro asynchrone `rst_n` est un tel chemin).
- **Remplissage.** `filler_placement` remplit les sites vides avec des `FILLX*` pour que les caissons et les
  rails soient continus.
- **Routage.** `global_route` affecte chaque net à une grille grossière ; `detailed_route` trace les fils et
  vias exacts sur MET2 (vertical) et MET3 (horizontal). MET1 est laissé aux cellules : le routeur atteint une
  broche par un VIA1 posé sur le MET1 de la broche. La plage de couches est fixée une seule fois par
  `set_routing_layers`. À partir de 26Q2, OpenROAD la reprend pour le routage détaillé et s'arrête sur les
  anciennes options `-bottom_routing_layer`/`-top_routing_layer` de `detailed_route` ; les versions antérieures
  en ont encore besoin (sans elles, elles routent aussi sur MET1), donc le script ne les passe qu'à un
  `detailed_route` qui les accepte.
- **Résultats.** Les marges sont affichées par coin (fils estimés à partir du routage global), puis le DEF et
  la netlist sont écrits.

### 8.3 Deux fichiers LEF préparés pour OpenROAD

Le routeur détaillé (TritonRoute) a besoin de trois informations que les LEF ETRI ne donnent pas sous la forme
qu'il attend. Le paquet contient donc une copie OpenROAD de chaque LEF dans `openroad/` ; les originaux de
`lef/` ne sont pas modifiés. Les valeurs viennent du LEF ETRI et des règles DRC ETRI, rien n'est inventé :

| Fichier | Modification | Pourquoi |
|---|---|---|
| `etri05_tech_openroad.lef` | la règle de via du contact sur POLY1 est supprimée ; un via fixe (`VIA1_C`, `VIA2_C`) est ajouté pour chaque règle de via restante, construit à partir de la taille de coupe et des recouvrements de la règle elle-même | TritonRoute ne route que sur les couches métalliques et a besoin d'un via à une seule coupe pour chaque paire de couches |
| `etri05_tech_openroad.lef` | VIA2 reçoit `SPACING 0.6 LAYER VIA1` (et la même chose avec `SAMENET`) | règle ETRI 11.VIA2.S : VIA2 à au moins 0,6 µm de VIA1 et jamais empilé dessus ; le LEF ETRI ne contient pas cette règle |
| `etri05_std_openroad.lef` | les obstructions des cellules écrites `LAYER VIA1 SPACING 0.6` (les contacts sous MET1) deviennent de simples obstructions VIA1, chacune réduite de 0,2 µm de chaque côté | règle ETRI 9.VIA1.S : VIA1 à au moins 0,6 µm d'un contact. Le routeur ignore le 0,6 écrit sur l'obstruction et applique à la place son propre espacement VIA1 de 0,8 µm, ce qui laisse certaines broches d'entrée sans via légal ; 0,8 µm de l'obstruction réduite correspond exactement à 0,6 µm du contact |

### 8.4 Le résultat

| Élément | Résultat |
|---|---|
| puce | ? µm × ? µm, 0 rangées |
| composants placés | ? : 348 cellules synthétisées, 0 tampons d'horloge, 0 tampons de hold/réparation, 0 cellules de remplissage |
| nets de signal | 0, routés sur MET2 et MET3 |
| longueur totale de fil routé | ? mm, ? pF (RC typique) |
| violations du routage détaillé | ? |
| marge dans OpenROAD, TT (setup / hold) | ? ns / ? ns |
| marge dans OpenROAD, SS (setup / hold) | ? ns / ? ns |
| marge dans OpenROAD, FF (setup / hold) | ? ns / ? ns |

La fin de `pnr.log` — la dernière passe de routage détaillé et les lignes de résumé affichées par `pnr.tcl` :

```text

```

`Total wire length` est détaillé par couche : tout le câblage est sur MET2 et MET3 ; MET1 ne porte aucun fil,
le routeur pose seulement un VIA1 sur chaque broche. Le résumé des vias montants compte les VIA1
(MET1 → MET2) et les VIA2 (MET2 → MET3). Les marges d'OpenROAD utilisent des fils estimés à partir du routage
global ; le chapitre 11 les recalcule avec OpenSTA à partir du SPEF des routes exactes, et c'est ce chiffre
qui fait foi.

![Le multiplieur routé (mult8.gds, KLayout avec le fichier de couches du paquet)](figures/mult8_layout.png)

Les rangées de cellules sont horizontales ; les zones actives vertes et les grilles rouges sont les
transistors, le MET1 bleu est le câblage des cellules, le MET2 magenta et le MET3 bleu-vert sont les fils de
signal ; l'anneau et les sangles MET2/MET3 transportent VDD et VSS. Un zoom sur le centre :

![Zoom sur le bloc routé](figures/mult8_zoom.png)

Le DEF décrit le même dessin sous forme de texte — puce, rangées, chaque cellule placée et chaque fil routé :

```text
...
...
```

`DIEAREA` et les coordonnées sont en 1/1000 µm. Une ligne `ROW` donne son origine, son orientation (N ou FS,
retournée) et son nombre de sites. Chaque composant a sa cellule et sa position ; chaque net liste ses broches
et les segments routés (`MET2 ( x y ) ( * y2 )` : un fil MET2 vertical, `*` répète la coordonnée précédente).

Pour voir le bloc dans le visualiseur propre à OpenROAD : `$OPENROAD -gui`, puis dans sa console Tcl
`read_lef …; read_def mult8.def` (les deux fichiers LEF de 8.3).

### 8.5 Réparation après le routage (`fix_via_stack.py`)

Le routeur détaillé d'OpenROAD peut laisser deux sortes d'erreurs que son propre rapport (`route_drc.rpt`) ne
liste pas, mais que les règles DRC ETRI interdisent :

- un VIA2 qui chevauche, ou approche de trop près, le VIA1 du même net sur une broche de cellule (règle
  11.VIA2.S : un VIA2 n'est jamais empilé sur un VIA1). Cela arrive avec OpenROAD 26Q2 et 26Q4 et, plus
  rarement, avec les versions antérieures ;
- une encoche plus étroite que l'espacement du métal à l'intérieur du MET2 ou du MET3 d'un même net (vue avec
  26Q4 : un court décroché MET3 à côté d'un VIA2).

`run.sh` garde donc le DEF du routeur sous le nom `mult8_route.def` et écrit le `mult8.def` réparé avec
`fix_via_stack.py` avant de produire le GDS et les fichiers SPEF. Le script construit le dessin avec
`def2gds.py`, déplace le VIA2 (ou le VIA1, qui doit rester sur sa broche) d'une courte distance en ligne droite
avec une liaison MET2/MET3 vers son ancienne place, et comble chaque encoche par un petit rectangle. Il ne garde
une modification que si le dessin autour ne gagne aucune erreur d'espacement, d'encoche ou de distance au
contact, ni de court-circuit avec un autre net. Les valeurs des règles viennent des LEF OpenROAD et de la table
des couches. S'il n'y a rien à réparer, `mult8.def` est une copie exacte de `mult8_route.def` ; si quelque chose
ne peut pas être réparé, le script arrête `run.sh`. Le bloc réparé est vérifié comme les autres aux chapitres 9
à 11, et le jeu de règles Calibre ou Assura d'ETRI reste la vérification finale.

## 9. DRC (magic)

### 9.1 Une cellule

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

Erreurs DRC : 0. `-dnull -noconsole` lance magic sans fenêtre ; le fichier rc charge la technologie
du paquet et la bibliothèque de cellules. Pour travailler avec la fenêtre, lancez
`magic -rcfile ../../magic/etri05.magicrc NAND2X1` (tapez `see no boundary` pour masquer la couche de contour) :

![magic avec NAND2X1 : palette des couches à droite, état DRC dans la barre de titre](figures/gui_magic.png)

### 9.2 Le bloc entier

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

Erreurs DRC sur le multiplieur routé : None. Le même script extrait les transistors et les connexions
du bloc dans `mult8_ext.spice` pour le LVS. Les règles magic sont un sous-ensemble des règles ETRI (largeurs,
espacements, recouvrements) ; la DRC de validation finale (sign-off) utilise le deck Calibre ETRI.

## 10. LVS (netgen)

### 10.1 Une cellule

```bash
netgen -batch lvs "NAND2X1.spice NAND2X1" "../../spice/etri05_12t.spice NAND2X1" ../../netgen/etri05_setup.tcl lvs_nand2.out
```

Résultat : `Circuits match uniquely`. La netlist du dessin extraite par magic :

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

Chaque ligne `M` est un transistor : drain, grille, source, substrat, modèle, largeur et longueur ;
`ad/as/pd/ps` sont les surfaces et périmètres de drain et de source mesurés sur le dessin. netgen apparie ces
quatre transistors avec le schéma de NAND2X1.

### 10.2 Le bloc entier

La netlist issue du P&R est du Verilog sans broches d'alimentation ; elle est donc d'abord écrite en SPICE avec
VDD et VSS connectés :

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

Deux points sont bons à savoir. Les cellules de remplissage sont dans la netlist mais n'ont pas de transistors ;
netgen les aplatit (« Flattening unmatched subcell FILLX4 … » dans le journal est normal). Et les entrées
interchangeables sont déclarées permutables : quelques cellules dessinent leurs transistors en série dans un
autre ordre que le schéma, si bien que netgen peut apparier A avec B à l'intérieur de la cellule ; ce réglage
garde la comparaison du bloc cohérente. Résultat : `None`.

```text

```

La colonne de gauche est le dessin, celle de droite la netlist : le même nombre de chaque cellule, le même
nombre de composants et de nets.

## 11. Parasites des fils et analyse temporelle après le dessin

### 11.1 SPEF

```text
...
```

Les fichiers SPEF viennent de `def2spef.py` (chapitre 8.1). L'en-tête donne les unités (ns, pF, Ω). Chaque
`*D_NET` est un net avec la capacité totale de ses fils ; `*CONN` liste les broches qu'il relie (`*I` broches
d'instances, `*P` ports, avec leur direction : `O` commande le net, `I` le charge), `*CAP` la capacité à chaque
nœud de l'arbre de fils et `*RES` la résistance entre les nœuds (un segment de fil ou un via). Les nœuds sont
nommés `net:number` ; un nœud situé sur une broche porte le nom de la broche. Les capacités des broches ne sont
pas dans le fichier : elles restent dans le Liberty (`PIN_CAP NONE`).

Il y a un fichier par coin RC de l'empilement métallique ETRI (`openroad/etri05_rc_<corner>.tcl`) : typique ;
meilleur (métal plus épais, R plus faible, mais plus haut au-dessus du substrat) ; pire (métal plus mince,
R plus forte, mais plus proche du substrat). Comme l'épaisseur et la hauteur varient ensemble, la capacité
varie beaucoup moins que la résistance d'un coin à l'autre ; la capacité totale des fils des trois fichiers est
dans le tableau de 11.2.

### 11.2 Analyse temporelle avec les fils

```bash
for p in "tt typical" "ss_4p50v_85c worst" "ff_5p50v_m40c best"; do
  set -- $p
  LIB=../../lib/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std_$1.lib NETLIST=mult8_pnr.v SPEF=mult8_$2.spef \
    sta -no_splash -exit sta.tcl > sta_post_$1.rpt
done
```

| Coin / RC | Marge de setup bascule (ns) | Marge de hold bascule (ns) | Pire setup (ns) | Pire hold (ns) | C des fils (pF) |
|---|---|---|---|---|---|


Les fils coûtent ? ns de marge de setup en TT. Dans le coin lent, le multiplieur fonctionnerait
encore jusqu'à environ ? MHz. Le chemin critique en TT, tel qu'OpenSTA le rapporte :

```text

```

Comment le lire : chaque ligne est une broche du chemin. `Cap` est la charge vue par la broche qui commande
(entrées de cellules et fil, en pF), `Slew` le temps de transition à cet endroit, `Delay` le temps ajouté par
cette cellule ou ce fil et `Time` le total cumulé. Le chemin part de la broche d'horloge d'une bascule
(`CLK` → `Q`), traverse la logique du multiplieur et se termine sur la broche `D` d'une bascule de sortie. La
seconde partie donne l'instant où la donnée est requise : le front d'horloge suivant moins le temps de setup
de la bascule. Marge = instant requis − instant d'arrivée.

## 12. Une cellule au niveau transistor (ngspice)

`inv_delay.sp` simule INVX1 à partir de sa netlist extraite ETRI avec le modèle ETRI TT, en un point de la
table Liberty (transition d'entrée de 0.7 ns, charge de 0.0522 pF) :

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

| | ngspice (ns) | Liberty TT (ns) | Écart |
|---|---|---|---|
| délai de descente (tpHL) | 0.408 | 0.426 | −4.2 % |
| délai de montée (tpLH) | 0.469 | 0.493 | −4.8 % |

![Entrée et sortie d'INVX1 dans ngspice](figures/inv_delay.png)

Les délais sont mesurés entre les points à 50 % de l'entrée et de la sortie, comme dans le fichier Liberty. Les
modèles ETRI sont des cartes HSPICE avec ACM=2 ; ngspice ne connaît pas ACM, donc la netlist de schéma
`spice/etri05_12t.spice` donne explicitement les surfaces et périmètres de jonction, et les netlists extraites
contiennent déjà les capacités de jonction. `spice/tb/` contient un banc de test fonctionnel pour chaque
cellule (`ngspice -b tb_NAND2X1_pex.sp`).

## 13. Regarder les dessins (KLayout)

```bash
klayout -l ../../klayout/etri05.lyp mult8.gds
```

![KLayout avec le multiplieur routé : arbre des cellules à gauche, liste des couches avec leurs noms à droite](figures/gui_klayout.png)

La liste des couches à droite vient de `etri05.lyp` : cliquez sur une couche pour la masquer, affichez-en une
seule avec clic droit → « Show only selected ». L'arbre des cellules à gauche liste les cellules de la
bibliothèque placées dans le bloc. `klayout_view.py` produit les images de ce guide avec le module Python
KLayout (`python3 klayout_view.py`).

## 14. Dépannage

| Problème | Solution |
|---|---|
| la messagerie refuse le zip | Gmail et d'autres bloquent les fichiers `.lib` même dans un zip ; partagez le zip par un lien de fichier |
| `netgen` ne trouve pas `libtcl` | ajoutez le dossier de la bibliothèque Tcl à `LD_LIBRARY_PATH` |
| `sta: command not found` | OpenSTA est souvent absent des paquets ; compilez-le depuis les sources et définissez `STA` |
| OpenSTA signale une erreur de syntaxe dans une netlist Yosys | gardez `splitnets` et `opt_clean -purge` avant `write_verilog` (chapitre 5) |
| magic affiche une cellule noire | la couche de contour est dessinée par-dessus : `see no boundary` |
| magic ne trouve pas une cellule | lancez-le avec `-rcfile ../../magic/etri05.magicrc` |
| ngspice avertit au sujet de `acm` | normal : les cartes sont HSPICE ACM=2 ; utilisez les netlists du paquet comme indiqué |
| écart LVS du bloc sur les capacités de découplage ou sur des entrées permutées | utilisez `netgen_block.tcl` tel quel (chapitre 10.2) |
| la marge diffère entre deux outils | comparez d'abord les modèles de fils (aucun, SPEF, RC par couche) |

## Annexe A. Cellules

| Cellule | Fonction (Liberty) | Surface (µm²) |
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

## Annexe B. Sortie de run.sh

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

## Annexe C. Fichiers de l'exemple

Tous les fichiers sources de l'exemple figurent dans ce guide. Les mêmes fichiers, classés par étape du flot, sont
dans le dépôt public sous `examples/mult8/` et sur chaque version publiée sous le nom
`ADLab_ETRI05_OpenFlow_guide_examples_v<version>.zip` (https://github.com/j1-nam-seoultech/ADLab-ETRI05-OpenFlow/releases). Dans votre paquet, ils sont déjà réunis dans
`examples/mult8/` ; `install.sh <dossier du paquet>` y copie les fichiers du zip (il remplit la pente et la charge
de `inv_delay.sp` à partir de votre Liberty TT).

| Dossier | Fichiers | Chapitre |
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
