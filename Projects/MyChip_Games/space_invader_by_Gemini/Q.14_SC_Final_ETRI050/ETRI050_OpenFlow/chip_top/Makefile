#-----------------------------------------------------------------
export DK_HOME=~/ETRI050_DesignKit
export DK_STD_CELL=$(DK_HOME)/digital_ETRI
export DK_ANA_LIB=$(DK_HOME)/analog_ETRI
export DK_PAD_LIB=$(DK_HOME)/pads_ETRI050
export DK_TECH=$(DK_HOME)/tech
export DK_SCRIPT=$(DK_HOME)/scripts

export SCRIPTS_PATH = ~/ETRI050_DesignKit/scripts
export PAD_PATH =  ~/ETRI050_DesignKit/pads_ETRI
export LAYOUT_PATH = ../layout

export CHIP_NAME = Sspace_invaders_engine_glcd

PAD_X = 97.5
PAD_Y = 97.5
PIN_ROUTE_X =
PIN_ROUTE_Y =
CORE_X =
CORE_Y =

all:
	ln -s -f $(CHIP_NAME)_Core digital_ETRI
	@echo
	@echo 'Generate Chip-Top: $(CHIP_NAME)_Top.gds'
	@echo
	@echo '    TOP_MODULE=$(TOP_MODULE) make copy_pad_frame'
	@echo '    TOP_MODULE=$(TOP_MODULE) make generate_core'
	@echo
	@echo '    TOP_MODULE=$(TOP_MODULE) make extract_pad'
	@echo '    TOP_MODULE=$(TOP_MODULE) make extract_pin_route'
	@echo
	@echo '    TOP_MODULE=$(TOP_MODULE) make generate_gds'
	@echo
	@echo
	@echo "    make GDS_DRC ; GDS DRC (KLayout)"
	@echo "    make GDS_ERC ; GDS ERC (KLayout)"
	@echo
	@echo 'CC BY-NC, by GoodKook, goodkook@gmail.com'

copy_pad_frame: $(CHIP_NAME)_Top.mag

$(CHIP_NAME)_Top.mag:
	cp $(PAD_PATH)/MPW_PAD_28Pin_IO.mag ./$(CHIP_NAME)_Top.mag

generate_core:  $(CHIP_NAME)_Core.mag

$(CHIP_NAME)_Core.mag:
	make -C $(CHIP_NAME)_Core

extract_pad: $(CHIP_NAME)_Pad.mag

$(CHIP_NAME)_Pad.mag: $(CHIP_NAME)_Top.mag
	python3 $(SCRIPTS_PATH)/xPad.py $(CHIP_NAME)

extract_pin_route:  $(CHIP_NAME)_Pin_Route.mag

$(CHIP_NAME)_Pin_Route.mag: $(CHIP_NAME)_Top.mag
	python3 $(SCRIPTS_PATH)/xPin_Route_Metal.py $(CHIP_NAME)

generate_gds: $(CHIP_NAME)_Top.gds

$(CHIP_NAME)_Top.gds: $(CHIP_NAME)_Pad.mag $(CHIP_NAME)_Pin_Route.mag $(CHIP_NAME)_Top.mag
	$(SCRIPTS_PATH)/generate_chip.sh $(CHIP_NAME) \
			$(PAD_X) $(PAD_Y) \
			$(PIN_ROUTE_X) $(PIN_ROUTE_Y) \
			$(CORE_X) $(CORE_Y)

# Step 12: GDS DRC(KLayout Python module) ----------------------------
GDS_DRC: $(CHIP_NAME)_Top.gds
	klayout -b -r $(DK_HOME)/tech/klayout/etri05_assura.drc \
		-rd gdsfile=$(CHIP_NAME)_Top.gds \
		-rd resultsfile=$(CHIP_NAME)_Top_drc_report.lyrdb
	@echo 'GDS View: klayout '$(CHIP_NAME)'_Top.gds -m '$(CHIP_NAME)'_Top_drc_report.lyrdb'

#	klayout -b -r $(DK_HOME)/tech/klayout/etri05_rule.drc \
#		-rd gdsfile=$(CHIP_NAME)_Top.gds \
#		-rd resultsfile=$(CHIP_NAME)_Top_drc_report.lyrdb
#	@echo 'GDS View: klayout '$(CHIP_NAME)'_Top.gds -m '$(CHIP_NAME)'_Top_drc_report.lyrdb'

GDS_ERC: $(CHIP_NAME)_Top.gds
	klayout -b  -r $(DK_HOME)/tech/klayout/etri05_erc.drc \
           -rd input_gds=$(CHIP_NAME)_Top.gds \
           -rd output_rdb=$(CHIP_NAME)_Top_erc_report.lyrdb
	@echo 'GDS View: klayout '$(CHIP_NAME)'_Top.gds -m '$(CHIP_NAME)'_Top_erc_report.lyrdb'

clean:
	rm -f $(CHIP_NAME)_Pad.mag
	rm -f $(CHIP_NAME)_Pad_F.mag
	rm -f $(CHIP_NAME)_Pin_Route.mag
	rm -f $(CHIP_NAME)_Pin_Route_F.mag
	rm -f $(CHIP_NAME)_Top_F.mag
	rm -f $(CHIP_NAME)_Core_F.mag
	rm -f $(CHIP_NAME)_Core_DRC.mag
	rm -f $(CHIP_NAME)_Core_LVS.mag
	rm -f $(CHIP_NAME)_Core_Stack.mag
	
clean_all:
	rm -f *.txt
	rm -f *.log
	rm -f *.gds
	rm -f *.ext
	rm -f *.spice
	make -C $(CHIP_NAME)_Core clean

