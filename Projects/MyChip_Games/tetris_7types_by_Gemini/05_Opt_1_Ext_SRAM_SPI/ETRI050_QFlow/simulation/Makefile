# SystemC Environments -----------------------------------------
export SYSTEMC          = /opt/systemc
export SYSTEMC_HOME     = $(SYSTEMC)
export SYSTEMC_INCLUDE  = $(SYSTEMC_HOME)/include
export SYSTEMC_LIBDIR   = $(SYSTEMC_HOME)/lib
export LD_LIBRARY_PATH := $(SYSTEMC_LIBDIR):/usr/bin:$(LD_LIBRARY_PATH)

export DK_HOME=~/ETRI050_DesignKit

TOP_MODULE ?= tetris_game_system

# SystemC testbench Reuse --------------------------------------
SC_SRCS =  \
	../../simulation/sc_glcd128x64_TLM.cpp \
	../../simulation/sc_$(TOP_MODULE)_TB.cpp \
	../../simulation/sc_main.cpp

SC_HDRS = \
	../../simulation/sc_glcd128x64_TLM.h \
	../../simulation/sc_$(TOP_MODULE)_TB.h

# ==============================================================================
# Zero-Delay Gate Co-Simulation (SystemC TB + Verilator)
# ==============================================================================

# Verilator vars -----------------------------------------------
VERILOG_SRCS =  \
		$(DK_HOME)/digital_ETRI/khu_etri05_stdcells_func.v \
		../synthesis/$(TOP_MODULE)_mapped.v

VERILATOR    = verilator
VL_WARNING   = -Wno-WIDTHTRUNC -Wno-WIDTHEXPAND
VL_SC_PINS	 = --pins-sc-uint
VCFLAGS		+= -CFLAGS -g
VCFLAGS		+= -CFLAGS -I$(EMU_INC_PATH)
VCFLAGS		+= -CFLAGS -DVCD_TRACE_TEST_TB
VCFLAGS		+= -CFLAGS -DVCD_TRACE_DUT_VERILOG
VCFLAGS		+= -CFLAGS -Wno-unused-result
VCFLAGS		+= -LDFLAGS -lm
VCFLAGS		+= -LDFLAGS -lgsl
VCFLAGS		+= -LDFLAGS -lSDL2

TARGET       = V$(TOP_MODULE)
TARGET_DIR   = obj_dir

# Build Rules --------------------------------------------------
all :
	@echo
	@echo 'Makefile for Netlist Co-Simulation of "$(TOP_MODULE)"'
	@echo 'Usage:'
	@echo '    make lint'
	@echo '    make build'
	@echo '    make re-build'
	@echo '    make run'
	@echo
	@echo '    make clean'
	@echo

lint :
	$(VERILATOR) --sc $(VL_SC_PINS) --timing $(VL_WARNING) \
				--top-module $(TOP_MODULE) $(VERILOG_SRCS)

re-build:
	rm -rf $(TARGET_DIR)
	make build

build : $(TARGET_DIR)/$(TARGET)

$(TARGET_DIR)/$(TARGET) : $(VERILOG_SRCS) $(SC_SRCS) $(SC_HDRS)
	$(VERILATOR) --sc --timing $(VL_WARNING) --pins-sc-uint \
				--top spi_sram_slave ../../$(TOP_MODULE)/spi_sram_slave.v --build
	$(VERILATOR) --sc $(VL_SC_PINS) $(VL_WARNING) --trace --trace-underscore --timing \
				--top-module $(TOP_MODULE) $(VERILOG_DEF) --exe --build \
				$(VCFLAGS) \
				Vspi_sram_slave__ALL.a \
				$(VERILOG_SRCS) $(SC_SRCS)

run : $(TARGET_DIR)/$(TARGET)
	./$(TARGET_DIR)/$(TARGET)

wave : V$(TOP_MODULE).vcd
	gtkwave V$(TOP_MODULE).vcd --save=V$(TOP_MODULE).gtkw &

clean :
	rm -f *.vcd
	rm -rf $(TARGET_DIR)
	rm -f $(TOP_MODULE)_fifo

debug : $(TARGET_DIR)/$(TARGET)
	ddd $(TARGET_DIR)/$(TARGET)

# ==============================================================================
# SDF Timing Co-Simulation (SystemC TB + Icarus Verilog VPI)
# ==============================================================================
STD_CELL_V ?= $(DK_HOME)/digital_ETRI/khu_etri05_stdcells.v
GATE_NET_V ?= ../synthesis/$(TOP_MODULE)_mapped.v
SDF_FILE   ?=

S_TARGET   = S$(TOP_MODULE)
S_CFLAGS   = -g -O2 -I$(SYSTEMC_INCLUDE) \
			 -I. -I../../c_untimed \
             -DSDF_TIMING_SIM -DSC_INCLUDE_FX -DVCD_TRACE_TEST_TB

timing_build: $(SC_SRCS) $(SC_HDRS) S$(TOP_MODULE).h vpi_cosim.c tb_sdf_wrapper.v
	g++ $(S_CFLAGS) $(SC_SRCS) -DINPUT_DELAY=$(INPUT_DELAY) \
			-L$(SYSTEMC_LIBDIR) -Wno-unused-result -lsystemc -lSDL2 -lm -lgsl -o $(S_TARGET)
	iverilog-vpi -DINPUT_DELAY=$(INPUT_DELAY) vpi_cosim.c
	iverilog -g2012 -gspecify -Tmax -ginterconnect $(IV_DEFS) \
		-DSDF_FILE=\"$(SDF_FILE)\" \
		-o $(S_TARGET).vvp $(STD_CELL_V) $(GATE_NET_V) ../../$(TOP_MODULE)/spi_sram_slave.v tb_sdf_wrapper.v

timing_run: timing_build
	rm -f fifo_sc2v fifo_v2sc
	mkfifo fifo_sc2v fifo_v2sc
	python3 ../../simulation/sc_plotDFT2.py &
	vvp -M. -mvpi_cosim $(S_TARGET).vvp &
	./$(S_TARGET)

timing_wave:
	gtkwave sc_$(TOP_MODULE)_TB.vcd --save=sc_$(TOP_MODULE)_TB.gtkw &
	gtkwave S$(TOP_MODULE)_verilog.vcd &

timing_clean:
	rm -f $(S_TARGET) $(S_TARGET).vvp vpi_cosim.o vpi_cosim.vpi
	rm -f fifo_sc2v fifo_v2sc sdf_annotate.log S$(TOP_MODULE)_verilog.vcd

