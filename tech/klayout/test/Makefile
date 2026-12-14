#-----------------------------------------------------------------
#export DK_HOME=~/ETRI050_DesignKit
export DK_HOME=.
export DRC_SCRIPT=$(DK_HOME)/tech/klayout/etri05_assura.drc
#export DRC_SCRIPT=$(DK_HOME)/tech/klayout/etri05_rule.drc
export ERC_SCRIPT=$(DK_HOME)/tech/klayout/etri05_erc.drc

#export GDS_FILE = fir8_Top_Err
#export GDS_FILE = fir8_Top_Fair
#export GDS_FILE = fir8_Top_Good

all:
	@echo
	@echo 'KLayout Test: DRC & ERC'
	@echo
	@echo '    GDS_FILE=<gds filename> make GDS_DRC ; GDS DRC (KLayout)'
	@echo '    GDS_FILE=<gds filename> make GDS_ERC ; GDS ERC (KLayout)'
	@echo

GDS_DRC: $(GDS_FILE).gds
	klayout -b -r $(DRC_SCRIPT) \
		-rd gdsfile=$(GDS_FILE).gds \
		-rd resultsfile=$(GDS_FILE)_Top_drc_report.lyrdb
	@echo 'GDS View: klayout '$(GDS_FILE)'_Top.gds -m '$(GDS_FILE)'_Top_drc_report.lyrdb'

GDS_ERC: $(GDS_FILE).gds
	klayout -b  -r $(ERC_SCRIPT) \
           -rd input_gds=$(GDS_FILE).gds \
           -rd output_rdb=$(GDS_FILE)_Top_erc_report.lyrdb
	@echo 'GDS View: klayout '$(GDS_FILE)'_Top.gds -m '$(GDS_FILE)'_Top_erc_report.lyrdb'


