#
# Makefile for ADLab's ETRI05 DesignKit Example: mult8
#
export DK_HOME=$(HOME)/ETRI050_DesignKit/ETRI05_12T_openflow_v1.3

#export OPENROAD=/usr/bin/openroad.26Q4-3319-g2bbb9bb4d5
#export PNR_SCRIPT=$(DK_HOME)/scripts/pnr_randomize.tcl

# Place & Route options effect on OpenROAD tcl script
export OPENROAD=/usr/bin/openroad.26Q2-1164-g08f67ee5ec
export PNR_SCRIPT=$(DK_HOME)/scripts/pnr_static.tcl
export CELL_UTILIZATION=55
export CORE_DENSITY=0.57
export CORE_ASPECT_RATIO=1.0
export CORE_SPACE=24

export G=$(DK_HOME)/gds/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std
export L=$(DK_HOME)/lib/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std
export RC=$(DK_HOME)/magic/etri05.magicrc

export PROJECT=mult8

all:
	@if [ ! -e "./constraints" ];  then echo "Create constraints folder...";  mkdir ./constraints;  fi
	@if [ ! -e "./pnr" ];          then echo "Create pnr folder...";          mkdir ./pnr;          fi
	@if [ ! -e "./rtl" ];          then echo "Create rtl folder...";          mkdir ./rtl;          fi
	@if [ ! -e "./simulation" ];   then echo "Create simulation folder...";   mkdir ./simulation;   fi
	@if [ ! -e "./synthesis" ];    then echo "Create synthesis folder...";    mkdir ./synthesis;    fi
	@if [ ! -e "./timing" ];       then echo "Create timing folder...";       mkdir ./timing;       fi
	@if [ ! -e "./verification" ]; then echo "Create verification folder..."; mkdir ./verification; fi
	@if [ ! -e "./view" ];         then echo "Create view folder...";         mkdir ./view;         fi
	@echo "ADLab ETRI05 DesignKit Example: $(PROJECT)"
	@echo "    Github Repository: https://github.com/j1-nam-seoultech/ADLab-ETRI05-OpenFlow"
	@echo
	@echo "    make RTL_Sim     ; RTL Simulation (Yosys sim)"
	@echo "    make RTL_Synth   ; RTL Synthesis (Yosys synth)"
	@echo "    make Gate_Sim    ; gate-level Simulation (Yosys sim)"
	@echo "    make STA_Pre     ; Pre-layout Static Timing Analysis (OpenSTA)"
	@echo "    make PnR_DEF     ; Place and Route (OpenROAD)"
	@echo "    make PnR_GDS     ; Convert DEF to GDS (Python)"
	@echo "    make PnR_GDS_Force ; Convert DEF to GDS (Python) - Force"
	@echo "    make PnR_SPEF    ; Extract Wire Parasitics (Python)"
	@echo "    make Block_DRC   ; Post-layout DRC (magic)"
	@echo "    make Block_LVS   ; Post-layout LVS (netgen)"
	@echo "    make Block_STA   ; Post-layout Static Timing Analysis (OpenSTA)"
	@echo "    make Layout_Pics ; Layout Pictures (KLayout Python module)"
	@echo
	@echo "    make GDS_DRC ; GDS DRC (KLayout)"
	@echo "    make GDS_ERC ; GDS ERC (KLayout)"
	@echo "    make GDS_LVL ; GDS LVL (KLayout)"
	@echo
	@echo "    make clean       ; clean all generated files"

# Step 1: RTL Simulation -----------------------------------------------------
RTL_Sim: ./rtl/rtl.vcd ./rtl/rtl.log

./rtl/rtl.vcd: ./rtl/$(PROJECT).v ./rtl/tb_$(PROJECT).v
	yosys -c $(DK_HOME)/scripts/rtl_sim.tcl | tee ./rtl/rtl.log
	gtkwave ./rtl/rtl.vcd ./rtl/tb_$(PROJECT).gtkw &

# Step 2: RTL Synthesis ------------------------------------------------------
RTL_Synth: ./synthesis/$(PROJECT).yosys.v

./synthesis/$(PROJECT).yosys.v: ./rtl/$(PROJECT).v
	LIB=$L_tt.lib yosys -c $(DK_HOME)/scripts/synth.tcl | tee ./synthesis/synth.log
	grep -E "Chip area|cells$$" ./synthesis/synth.log | tail -2

# Step 3: gate-level simulation (Yosys sim) -----------------------------------
Gate_Sim: ./synthesis/$(PROJECT).yosys.v ./simulation/gate.vcd ./rtl/rtl.vcd

./simulation/gate.vcd: ./synthesis/$(PROJECT).yosys.v
	yosys -c $(DK_HOME)/scripts/gate_sim.tcl | tee ./simulation/gate_sim.log
	python3 $(DK_HOME)/scripts/vcd_compare.py \
			./rtl/rtl.vcd ./simulation/gate.vcd p ok err \
		| tee -a ./simulation/gate_sim.log

# Step 4: static timing before layout (OpenSTA): TT, SS, FF ------------------
STA_Pre: ./timing/sta_pre_tt.rpt \
		./timing/sta_pre_ss_4p50v_85c.rpt \
		./timing/sta_pre_ff_5p50v_m40c.rpt

./timing/sta_pre_tt.rpt: ./synthesis/$(PROJECT).yosys.v
	LIB=${L}_tt.lib NETLIST=./synthesis/$(PROJECT).yosys.v SPEF= \
	sta -no_splash -exit $(DK_HOME)/scripts/sta.tcl \
		| tee ./timing/sta_pre_tt.rpt

./timing/sta_pre_ss_4p50v_85c.rpt: ./synthesis/$(PROJECT).yosys.v
	LIB=${L}_ss_4p50v_85c.lib NETLIST=./synthesis/$(PROJECT).yosys.v SPEF= \
	sta -no_splash -exit $(DK_HOME)/scripts/sta.tcl \
		| tee ./timing/sta_pre_ss_4p50v_85c.rpt

./timing/sta_pre_ff_5p50v_m40c.rpt: ./synthesis/$(PROJECT).yosys.v
	LIB=${L}_ff_5p50v_m40c.lib NETLIST=./synthesis/$(PROJECT).yosys.v SPEF= \
	sta -no_splash -exit $(DK_HOME)/scripts/sta.tcl \
		| tee ./timing/sta_pre_ff_5p50v_m40c.rpt

# Step 5: Place and Route (OpenROAD) -----------------------------------------
PnR_DEF: ./pnr/$(PROJECT).def ./pnr/$(PROJECT)_pnr.v

./pnr/$(PROJECT).def: ./synthesis/$(PROJECT).yosys.v
	$(OPENROAD) -no_init -exit $(PNR_SCRIPT) | tee ./pnr/pnr.log 2>&1
	grep -E "^(corner|route violations)" ./pnr/pnr.log

./pnr/$(PROJECT)_pnr.v: ./synthesis/$(PROJECT).yosys.v
	$(OPENROAD) -no_init -exit $(PNR_SCRIPT) | tee ./pnr/pnr.log 2>&1
	grep -E "^(corner|route violations)" ./pnr/pnr.log

# Step 6: DEF to GDS (Python) -----------------------------------------
PnR_GDS: $(PROJECT).gds

$(PROJECT).gds: ./pnr/$(PROJECT).def
	cp ./pnr/$(PROJECT).def ./pnr/$(PROJECT)_route.def
	python3 $(DK_HOME)/scripts/fix_via_stack.py ./pnr/$(PROJECT)_route.def \
							./pnr/$(PROJECT).def \
							$(DK_HOME)/openroad/etri05_tech_openroad.lef \
							$(DK_HOME)/openroad/etri05_std_openroad.lef \
							$(G).gds \
							$(G).layermap \
							$(PROJECT)
	python3 $(DK_HOME)/scripts/def2gds.py ./pnr/$(PROJECT).def \
                            $(DK_HOME)/openroad/etri05_tech_openroad.lef \
                            $(DK_HOME)/openroad/etri05_std_openroad.lef \
                            $(G).gds $(G).layermap $(PROJECT) \
                            $(PROJECT).gds

PnR_GDS_Force: $(PROJECT).gds

$(PROJECT).gds: ./pnr/$(PROJECT).def
	python3 $(DK_HOME)/scripts/def2gds.py ./pnr/$(PROJECT).def \
                            $(DK_HOME)/openroad/etri05_tech_openroad.lef \
                            $(DK_HOME)/openroad/etri05_std_openroad.lef \
                            $(G).gds $(G).layermap $(PROJECT) \
                            $(PROJECT).gds

# Step 7: SPEF Wire Extraction (Python) -----------------------------------------
PnR_SPEF:   ./pnr/$(PROJECT)_typical.spef \
			./pnr/$(PROJECT)_best.spef \
			./pnr/$(PROJECT)_worst.spef

./pnr/$(PROJECT)_typical.spef: ./pnr/$(PROJECT).def
	python3 $(DK_HOME)/scripts/def2spef.py ./pnr/$(PROJECT).def \
							$(DK_HOME)/openroad/etri05_std_openroad.lef \
							$(DK_HOME)/openroad/etri05_rc_typical.tcl \
							./pnr/$(PROJECT)_typical.spef

./pnr/$(PROJECT)_best.spef: ./pnr/$(PROJECT).def
	python3 $(DK_HOME)/scripts/def2spef.py ./pnr/$(PROJECT).def \
							$(DK_HOME)/openroad/etri05_std_openroad.lef \
							$(DK_HOME)/openroad/etri05_rc_best.tcl \
							./pnr/$(PROJECT)_best.spef

./pnr/$(PROJECT)_worst.spef: ./pnr/$(PROJECT).def
	python3 $(DK_HOME)/scripts/def2spef.py ./pnr/$(PROJECT).def \
							$(DK_HOME)/openroad/etri05_std_openroad.lef \
							$(DK_HOME)/openroad/etri05_rc_worst.tcl \
							./pnr/$(PROJECT)_worst.spef

# Step 8: Block DRC and extraction (magic) -----------------------------------
Block_DRC: ./verification/magic_block.log \
			./verification/$(PROJECT)_ext.spice

./verification/magic_block.log: ./pnr/$(PROJECT).def
	magic -dnull -noconsole -rcfile $(RC) \
			$(DK_HOME)/scripts/magic_block.tcl \
			| tee ./verification/magic_block.log
	grep "DRC errors" ./verification/magic_block.log
	rm -f ./*.ext

./verification/$(PROJECT)_ext.spice: ./pnr/$(PROJECT).def
	magic -dnull -noconsole -rcfile $(RC) \
			$(DK_HOME)/scripts/magic_block.tcl \
			| tee ./verification/magic_block.log
	grep "DRC errors" ./verification/magic_block.log
	rm -f ./*.ext

# Step 9: Block LVS (netgen) -------------------------------------------------
Block_LVS: ./pnr/$(PROJECT)_pnr.v ./verification/lvs_block.out \
			./verification/$(PROJECT)_pnr.spice

./verification/$(PROJECT)_pnr.spice: ./pnr/$(PROJECT)_pnr.v
	python3 $(DK_HOME)/scripts/verilog2spice.py \
				./pnr/$(PROJECT)_pnr.v \
				$(DK_HOME)/spice/etri05_12t.spice $(PROJECT) \
		| tee ./verification/$(PROJECT)_pnr.spice

./verification/lvs_block.out: ./verification/$(PROJECT)_pnr.spice
	netgen -batch source $(DK_HOME)/scripts/netgen_block.tcl \
		| tee ./verification/netgen_block.log
	grep -E "Circuits match|Netlists do not match|Final result" \
				./verification/lvs_block.out | tail -2

# Step 10: Static Timing after layout with wire parasitics (OpenSTA) ----------
Block_STA:  ./timing/sta_post_tt.rpt \
			./timing/sta_post_ss_4p50v_85c.rpt \
			./timing/sta_post_ff_5p50v_m40c.rpt

./timing/sta_post_tt.rpt: ./pnr/$(PROJECT)_pnr.v ./pnr/$(PROJECT)_typical.spef
	LIB=${L}_tt.lib NETLIST=./pnr/$(PROJECT)_pnr.v \
	SPEF=./pnr/$(PROJECT)_typical.spef \
	sta -no_splash -exit $(DK_HOME)/scripts/sta.tcl \
		| tee ./timing/sta_post_tt.rpt

./timing/sta_post_ss_4p50v_85c.rpt: ./pnr/$(PROJECT)_pnr.v ./pnr/$(PROJECT)_worst.spef
	LIB=${L}_ss_4p50v_85c.lib NETLIST=./pnr/$(PROJECT)_pnr.v \
	SPEF=./pnr/$(PROJECT)_worst.spef \
	sta -no_splash -exit $(DK_HOME)/scripts/sta.tcl \
		| tee ./timing/sta_post_ss_4p50v_85c.rpt

./timing/sta_post_ff_5p50v_m40c.rpt: ./pnr/$(PROJECT)_pnr.v ./pnr/$(PROJECT)_best.spef
	LIB=${L}_ff_5p50v_m40c.lib NETLIST=./pnr/$(PROJECT)_pnr.v \
	SPEF=./pnr/$(PROJECT)_best.spef \
	sta -no_splash -exit $(DK_HOME)/scripts/sta.tcl \
		| tee ./timing/sta_post_ff_5p50v_m40c.rpt

# Step 11: Layout Pictures (KLayout Python module) ----------------------------
Layout_Pics: $(PROJECT)_Layout.png

$(PROJECT)_Layout.png: $(PROJECT).gds
	python3 $(DK_HOME)/scripts/klayout_view.py

# Step 12: GDS DRC(KLayout Python module) ----------------------------
GDS_DRC: $(PROJECT).gds
	klayout -b -r $(DK_HOME)/klayout/etri05_rule.drc \
		-rd gdsfile=$(PROJECT).gds \
		-rd resultsfile=$(PROJECT)_drc_report.lyrdb
	@echo 'GDS View: klayout '$(PROJECT)'.gds -m '$(PROJECT)'_drc_report.lyrdb'

GDS_ERC:
	klayout -b  -r $(DK_HOME)/klayout/etri05_erc.drc \
           -rd input_gds=$(PROJECT).gds \
           -rd output_rdb=$(PROJECT)_erc_report.lyrdb
	@echo 'GDS View: klayout '$(PROJECT)'.gds -m '$(PROJECT)'_erc_report.lyrdb'

GDS_LVL: $(PROJECT).gds
	GDS_A=$(PROJECT).gds TOP_A=$(PROJECT) \
	GDS_B=$(PROJECT)_final.gds TOP_B=$(PROJECT) \
	tclsh $(DK_HOME)/klayout/klayout_lvl.tcl

#-----------------------------------------------------------------------------
clean:
	rm -f ./rtl/rtl.vcd
	rm -f ./rtl/rtl.log
	rm -f ./rtl/tb_mult8.gtkw
	rm -f ./synthesis/$(PROJECT).yosys.v
	rm -f ./synthesis/synth.log
	rm -f ./simulation/gate.vcd
	rm -f ./simulation/gate_sim.log
	rm -f ./timing/sta_pre_tt.rpt
	rm -f ./timing/sta_pre_ss_4p50v_85c.rpt
	rm -f ./timing/sta_pre_ff_5p50v_m40c.rpt
	rm -f ./simulation/tb_mult8.gtkw
	rm -f ./pnr/$(PROJECT).def
	rm -f ./pnr/$(PROJECT)_route.def
	rm -f ./pnr/$(PROJECT).gds.map
	rm -f ./pnr/pnr.log
	rm -f ./pnr/route_drc.rpt
	rm -f ./pnr/$(PROJECT)_best.spef
	rm -f ./pnr/$(PROJECT)_typical.spef
	rm -f ./pnr/$(PROJECT)_worst.spef
	rm -f ./pnr/$(PROJECT)_pnr.v
	rm -f ./verification/magic_block.log
	rm -f ./verification/lvs_block.out
	rm -f ./verification/netgen_block.log
	rm -f ./verification/$(PROJECT)_pnr.spice
	rm -f ./verification/$(PROJECT)_ext.spice
	rm -f ./timing/sta_post_tt.rpt
	rm -f ./timing/sta_post_ss_4p50v_85c.rpt
	rm -f ./timing/sta_post_ff_5p50v_m40c.rpt
	rm -f ./*.ext
	rm -f ./*.lyrdb
	rm -f ./*.lvsdb
