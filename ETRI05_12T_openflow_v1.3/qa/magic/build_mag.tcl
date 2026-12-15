tech load /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/etri05.tech
drc style drc
gds readonly false
gds read /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/ETRI_500nm/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_PnR/GDS/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std.gds
load AND2X1
select top cell
drc check
drc catchup
puts "RESULT AND2X1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY AND2X1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/AND2X1
load AND2X2
select top cell
drc check
drc catchup
puts "RESULT AND2X2 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY AND2X2 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/AND2X2
load AOI21X1
select top cell
drc check
drc catchup
puts "RESULT AOI21X1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY AOI21X1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/AOI21X1
load AOI22X1
select top cell
drc check
drc catchup
puts "RESULT AOI22X1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY AOI22X1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/AOI22X1
load BUFX2
select top cell
drc check
drc catchup
puts "RESULT BUFX2 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY BUFX2 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/BUFX2
load BUFX4
select top cell
drc check
drc catchup
puts "RESULT BUFX4 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY BUFX4 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/BUFX4
load CLKBUFX1
select top cell
drc check
drc catchup
puts "RESULT CLKBUFX1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY CLKBUFX1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/CLKBUFX1
load CLKBUFX2
select top cell
drc check
drc catchup
puts "RESULT CLKBUFX2 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY CLKBUFX2 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/CLKBUFX2
load CLKBUFX4
select top cell
drc check
drc catchup
puts "RESULT CLKBUFX4 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY CLKBUFX4 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/CLKBUFX4
load DFFNEGX1
select top cell
drc check
drc catchup
puts "RESULT DFFNEGX1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY DFFNEGX1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/DFFNEGX1
load DFFPOSX1
select top cell
drc check
drc catchup
puts "RESULT DFFPOSX1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY DFFPOSX1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/DFFPOSX1
load DFFSRX1
select top cell
drc check
drc catchup
puts "RESULT DFFSRX1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY DFFSRX1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/DFFSRX1
load FAX1
select top cell
drc check
drc catchup
puts "RESULT FAX1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY FAX1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/FAX1
load FILLX1
select top cell
drc check
drc catchup
puts "RESULT FILLX1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY FILLX1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/FILLX1
load FILLX2
select top cell
drc check
drc catchup
puts "RESULT FILLX2 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY FILLX2 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/FILLX2
load FILLX3
select top cell
drc check
drc catchup
puts "RESULT FILLX3 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY FILLX3 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/FILLX3
load FILLX4
select top cell
drc check
drc catchup
puts "RESULT FILLX4 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY FILLX4 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/FILLX4
load HAX1
select top cell
drc check
drc catchup
puts "RESULT HAX1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY HAX1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/HAX1
load INVX1
select top cell
drc check
drc catchup
puts "RESULT INVX1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY INVX1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/INVX1
load INVX2
select top cell
drc check
drc catchup
puts "RESULT INVX2 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY INVX2 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/INVX2
load INVX4
select top cell
drc check
drc catchup
puts "RESULT INVX4 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY INVX4 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/INVX4
load INVX8
select top cell
drc check
drc catchup
puts "RESULT INVX8 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY INVX8 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/INVX8
load LATCHX1
select top cell
drc check
drc catchup
puts "RESULT LATCHX1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY LATCHX1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/LATCHX1
load MUX2X1
select top cell
drc check
drc catchup
puts "RESULT MUX2X1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY MUX2X1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/MUX2X1
load NAND2X1
select top cell
drc check
drc catchup
puts "RESULT NAND2X1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY NAND2X1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/NAND2X1
load NAND3X1
select top cell
drc check
drc catchup
puts "RESULT NAND3X1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY NAND3X1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/NAND3X1
load NOR2X1
select top cell
drc check
drc catchup
puts "RESULT NOR2X1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY NOR2X1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/NOR2X1
load NOR3X1
select top cell
drc check
drc catchup
puts "RESULT NOR3X1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY NOR3X1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/NOR3X1
load OAI21X1
select top cell
drc check
drc catchup
puts "RESULT OAI21X1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY OAI21X1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/OAI21X1
load OAI22X1
select top cell
drc check
drc catchup
puts "RESULT OAI22X1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY OAI22X1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/OAI22X1
load OR2X1
select top cell
drc check
drc catchup
puts "RESULT OR2X1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY OR2X1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/OR2X1
load OR2X2
select top cell
drc check
drc catchup
puts "RESULT OR2X2 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY OR2X2 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/OR2X2
load TBUFX1
select top cell
drc check
drc catchup
puts "RESULT TBUFX1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY TBUFX1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/TBUFX1
load TBUFX2
select top cell
drc check
drc catchup
puts "RESULT TBUFX2 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY TBUFX2 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/TBUFX2
load TIEHIX1
select top cell
drc check
drc catchup
puts "RESULT TIEHIX1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY TIEHIX1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/TIEHIX1
load TIELOX1
select top cell
drc check
drc catchup
puts "RESULT TIELOX1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY TIELOX1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/TIELOX1
load XNOR2X1
select top cell
drc check
drc catchup
puts "RESULT XNOR2X1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY XNOR2X1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/XNOR2X1
load XOR2X1
select top cell
drc check
drc catchup
puts "RESULT XOR2X1 drc=[drc listall count total]"
foreach e [drc listall why] {puts "WHY XOR2X1 $e"}
save /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/magic/mag/XOR2X1
cellname create drc_probe
load drc_probe
box 0 0 40 800
paint m1
select top cell
drc check
drc catchup
puts "RESULT drc_probe drc=[drc listall count total]"
cellname create lef_probe
load lef_probe
lef read /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/lef/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_tech.lef
lef read /home/goodkook/MyChip_Work/j1-nam-seoultech/ADLab-ETRI05-OpenFlow_1.3/ADLab-ETRI05-OpenFlow-1.3/build/ETRI05_12T_openflow_v1.3/lef/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std.lef
puts "RESULT lef_read ok"
quit -noprompt
