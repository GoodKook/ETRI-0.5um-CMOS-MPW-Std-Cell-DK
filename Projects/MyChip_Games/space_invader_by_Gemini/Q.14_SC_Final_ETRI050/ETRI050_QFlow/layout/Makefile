# -----------------------------------------------------
export DK_HOME=~/ETRI050_DesignKit
export DK_STD_CELL=$(DK_HOME)/digital_ETRI
export DK_ANA_LIB=$(DK_HOME)/analog_ETRI
export DK_PAD_LIB=$(DK_HOME)/pads_ETRI050
export DK_TECH=$(DK_HOME)/tech
export DK_SCRIPT=$(DK_HOME)/scripts

TOP_MODULE := space_invaders_engine_glcd

all :
	@echo
	@echo 'Makefile for "'$(TOP_MODULE)'" Layout'
	@echo 'Usage:'
	@echo '    TOP_MODULE=$(TOP_MODULE) make [option]'
	@echo '         Use one of following options'
	@echo
	@echo '             stack'
	@echo '             drc'
	@echo '             lvs'
#	@echo '             Core'
	@echo ''
	@echo '             mag2gds'
	@echo '             klayout'
	@echo '             magic'
	@echo
	@echo '             GDS_DRC'
	@echo '             GDS_ERC'
	@echo '             GDS_LVL'
	@echo '             GDS_LVL_EQUIV'
	@echo
	@echo '             clean'
	@echo '             clean_all'
	@echo
	@echo 'CC BY-NC, by GoodKook, goodkook@gmail.com'
# -----------------------------------------------------
stack: $(TOP_MODULE)_Stacked.log

$(TOP_MODULE)_Stacked.log: $(TOP_MODULE).mag
	$(DK_SCRIPT)/check_via_stack.py $(TOP_MODULE) m2contact m3contact 6 | \
		tee $(TOP_MODULE)_Stacked.log

drc: $(TOP_MODULE)_DRC.log

$(TOP_MODULE)_DRC.log: $(TOP_MODULE).mag
	$(DK_SCRIPT)/run_drc.sh $(TOP_MODULE) | tee $(TOP_MODULE)_DRC.log

lvs: $(TOP_MODULE)_LVS.log

$(TOP_MODULE)_LVS.log: $(TOP_MODULE).mag
	$(DK_SCRIPT)/run_lvs.sh $(TOP_MODULE) | tee $(TOP_MODULE)_LVS.log

Core: $(TOP_MODULE)_Core_DRC.log $(TOP_MODULE)_Core_LVS.log $(TOP_MODULE)_Core_Stacked.log

$(TOP_MODULE)_Core_DRC.log: $(TOP_MODULE)_Core.mag
	$(DK_SCRIPT)/run_drc.sh $(TOP_MODULE)_Core | tee $(TOP_MODULE)_Core_DRC.log

$(TOP_MODULE)_Core_LVS.log: $(TOP_MODULE)_Core.mag
	$(DK_SCRIPT)/run_lvs2.sh $(TOP_MODULE)_Core $(TOP_MODULE) | tee $(TOP_MODULE)_Core_LVS.log

$(TOP_MODULE)_Core_Stacked.log: $(TOP_MODULE)_Core.mag
	$(DK_SCRIPT)/check_via_stack.py $(TOP_MODULE)_Core m2contact m3contact 6 | \
		tee $(TOP_MODULE)_Core_Stacked.log

mag2gds: $(TOP_MODULE)_F.mag

$(TOP_MODULE)_F.mag : $(TOP_MODULE).mag
	bash $(DK_SCRIPT)/mag2gds.sh $(TOP_MODULE)

$(TOP_MODULE)_F.gds : $(TOP_MODULE).mag
	$(DK_SCRIPT)/mag2gds.sh $(TOP_MODULE)

klayout: $(TOP_MODULE)_F.gds
	klayout $(TOP_MODULE)_F.gds -l ETRI050_CMOS.lyp

magic: $(TOP_MODULE)_F.mag
	magic -d XR $(TOP_MODULE)_F.mag

# Step 12: GDS DRC(KLayout Python module) ----------------------------
GDS_DRC:
	klayout -b -r $(DK_HOME)/tech/klayout/etri05_rule.drc \
		-rd gdsfile=$(TOP_MODULE)_F.gds \
		-rd resultsfile=$(TOP_MODULE)_F_drc_report.lyrdb
	@echo 'GDS View: klayout '$(TOP_MODULE)'_F.gds -m '$(TOP_MODULE)'_F_drc_report.lyrdb'

GDS_ERC:
	klayout -b  -r $(DK_HOME)/tech/klayout/etri05_erc.drc \
           -rd input_gds=$(TOP_MODULE)_F.gds \
           -rd output_rdb=$(TOP_MODULE)_F_erc_report.lyrdb
	@echo 'GDS View: klayout '$(TOP_MODULE)'_F.gds -m '$(TOP_MODULE)'_F_erc_report.lyrdb'

GDS_LVL:
	klayout -b 	-r $(DK_HOME)/tech/klayout/etri05_lvl.drc \
			-rd ref_gds=$(TOP_MODULE)_F.gds \
			-rd mod_gds=$(TOP_MODULE)_F_mod.gds \
			-rd output_rdb=$(TOP_MODULE)_F_lvl_diff.lyrdb
	@echo 'GDS View: klayout '$(TOP_MODULE)'_F.gds -m '$(TOP_MODULE)'_F_lvl_diff.lyrdb'

GDS_LVL_EQUIV:
	klayout -b -r $(DK_HOME)/tech/klayout/etri05_lvl_equiv.lvs \
			-rd ref_gds=$(TOP_MODULE)_F.gds \
			-rd mod_gds=$(TOP_MODULE)_F_mod.gds \
			-rd output_rdb=$(TOP_MODULE)_F_lvl_geom.lyrdb \
			-rd output_lvsdb=$(TOP_MODULE)_F_lvl_elec.lvsdb
	@echo 'GDS View: klayout '$(TOP_MODULE)'_F.gds -m '$(TOP_MODULE)'_F_lvl_geom.lyrdb'
	@echo 'GDS View: klayout '$(TOP_MODULE)'_F.gds -l '$(TOP_MODULE)'_F_lvl_elec.lvsdb'

clean :
	rm -f fail.out
	rm -f *.log
	rm -f *.ext
	rm -f DRC_$(TOP_MODULE)*.txt
	rm -f LVS_$(TOP_MODULE)*.txt
	rm -f *.spice
	rm -f $(TOP_MODULE)_F.mag
	rm -f $(TOP_MODULE)_F.gds
	rm -f $(TOP_MODULE)_DRC.mag
	rm -f $(TOP_MODULE)_LVS.mag
	rm -f $(TOP_MODULE)_Stacked.mag
	rm -f *.lyrdb
	rm -f *.lvsdb

clean_all :
	rm -f comp.json
	rm -f comp.out
	rm -f fillcells.txt
	rm -f $(TOP_MODULE).cel
	rm -f $(TOP_MODULE).cel.bak
	rm -f $(TOP_MODULE).cfg
	rm -f $(TOP_MODULE).def
	rm -f $(TOP_MODULE).gds
	rm -f $(TOP_MODULE).info
	rm -f $(TOP_MODULE).lef
	rm -f $(TOP_MODULE).mag
	rm -f $(TOP_MODULE).obs
	rm -f $(TOP_MODULE).pin
	rm -f $(TOP_MODULE).pl1
	rm -f $(TOP_MODULE).pl2
	rm -f $(TOP_MODULE).rc
	rm -f $(TOP_MODULE)_unroute.def
	rm -f migrate_$(TOP_MODULE).tcl

