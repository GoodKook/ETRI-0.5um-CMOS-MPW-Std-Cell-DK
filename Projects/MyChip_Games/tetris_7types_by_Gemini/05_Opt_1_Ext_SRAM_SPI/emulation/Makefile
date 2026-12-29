# SystemC Environments -----------------------------------------
export SYSTEMC			= /opt/systemc
export SYSTEMC_HOME		= $(SYSTEMC)
export SYSTEMC_INCLUDE	= $(SYSTEMC_HOME)/include
export SYSTEMC_LIBDIR	= $(SYSTEMC_HOME)/lib
export LD_LIBRARY_PATH	:=$(LD_LIBRARY_PATH):$(SYSTEMC_LIBDIR)
export CXX				= clang++

TOP_MODULE = tetris_game_system
MODE = CA

# SystemC testbench Reuse --------------------------------------
DUT_NAME         = $(TOP_MODULE)
SC_TARGET        = sc_$(DUT_NAME)_TB
SC_EMU_PATH      = ../emulation
SC_SIM_PATH      = ../simulation
C_UNTIMED_PATH   = ../c_untimed
VITIS_HLS_PATH   = ../$(DUT_NAME)

SC_HDRS =  \
	$(SC_EMU_PATH)/E$(DUT_NAME).h \
	$(SC_SIM_PATH)/sc_$(DUT_NAME)_TB.h
SC_SRCS = \
	$(SC_SIM_PATH)/sc_glcd128x64_TLM.cpp \
	$(SC_SIM_PATH)/sc_$(DUT_NAME)_TB.cpp \
	$(SC_SIM_PATH)/sc_main.cpp

# Build Rules --------------------------------------------------
all :
	@if [ ! -n "$(TOP_MODULE)" ];  then \
		echo "*********************************"; \
		echo "!!! TOP_MODULE not declared !!!"; \
		echo "*********************************"; \
		exit 1; \
	fi
	@rm -f ../tetris_game_system
	@echo "Symbolic Linking tetris_game_system (Optimized RTL) ......"
	@ln -s tetris_game_system_Opt ../tetris_game_system
	@echo
	@echo 'Makefile for $(MODE)-Mode emulation of "$(DUT_NAME)"'
	@echo '  Step 1: Modeling Interface'
	@echo '    TOP_MODULE=$(TOP_MODULE) MODE=$(MODE) make build_mi'
	@echo '    TOP_MODULE=$(TOP_MODULE) MODE=$(MODE) make upload_mi'
	@echo '  Step 2: FPGA Transactor'
	@echo '    TOP_MODULE=$(TOP_MODULE) MODE=$(MODE) make build_trans'
	@echo '    TOP_MODULE=$(TOP_MODULE) MODE=$(MODE) make config_trans'
	@echo '  Step 3: Emulation Testbench'
	@echo '    TOP_MODULE=$(TOP_MODULE) MODE=$(MODE) make build'
	@echo '    TOP_MODULE=$(TOP_MODULE) make run'
	@echo '    TOP_MODULE=$(TOP_MODULE) make clean'
	@echo
	@echo 'CC BY-NC, by GoodKook, goodkook@gmail.com'
	@echo

build: $(SC_TARGET)
$(SC_TARGET): $(SC_SRCS) $(SC_HDRS)
	$(CXX) -I$(SYSTEMC_INCLUDE) -L$(SYSTEMC_LIBDIR) \
		-I$(SC_EMU_PATH) \
		-I$(SC_SIM_PATH) \
		-I$(C_UNTIMED_PATH) \
		-D$(MODE) \
		-DEMULATED_CO_SIM \
		-DVCD_TRACE_TEST_TB \
		-lsystemc -lSDL2 \
		-o$(SC_TARGET) $(SC_SRCS)

wave : sc_$(DUT_NAME)_TB.vcd
	gtkwave sc_$(DUT_NAME)_TB.vcd --save=sc_$(DUT_NAME)_TB.gtkw &
	gtkwave E$(DUT_NAME).vcd --save=E$(DUT_NAME).gtkw &

#	rm -f $(SC_TARGET).vcd
#	mkfifo $(SC_TARGET).vcd
#	./$(SC_TARGET) &
#	shmidcat $(SC_TARGET).vcd | gtkwave -v -I $(SC_TARGET).sav

run: $(SC_TARGET)
	./$(SC_TARGET)

#---------------------------------------------------------------
build_mi:
	make -C ./PSCE-MI build

upload_mi:
	make -C ./PSCE-MI upload
#---------------------------------------------------------------
build_trans:
	make -C ./PSCE-TRANS/Altera_Cmd build

config_trans:
	make -C ./PSCE-TRANS/Altera_Cmd config
#---------------------------------------------------------------

clean :
	rm -f $(SC_TARGET)
	rm -f *.vcd
	make -C ./PSCE-TRANS/Altera_Cmd clean
	make -C ./PSCE-MI clean
