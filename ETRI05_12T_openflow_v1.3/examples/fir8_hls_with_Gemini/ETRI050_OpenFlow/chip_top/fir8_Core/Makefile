all:
	@echo 'Importing Core(GDS to MAG):'$(CHIP_NAME)
	@echo
	cp -f ../../$(CHIP_NAME)_final.gds ./$(CHIP_NAME).gds
	bash $(DK_HOME)/scripts/gds2mag.sh $(CHIP_NAME)
	cp $(CHIP_NAME).mag ../$(CHIP_NAME)_Core.mag

clean:
	rm -f *.mag
	rm -f $(CHIP_NAME).gds
