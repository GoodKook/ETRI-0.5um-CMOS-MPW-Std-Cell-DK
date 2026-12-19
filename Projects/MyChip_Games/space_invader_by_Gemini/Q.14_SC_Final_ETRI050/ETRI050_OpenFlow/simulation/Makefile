# SystemC Environments -----------------------------------------
export SYSTEMC          = /opt/systemc
export SYSTEMC_HOME     = $(SYSTEMC)
export SYSTEMC_INCLUDE  = $(SYSTEMC_HOME)/include
export SYSTEMC_LIBDIR   = $(SYSTEMC_HOME)/lib
export LD_LIBRARY_PATH := $(SYSTEMC_LIBDIR):/usr/bin:$(LD_LIBRARY_PATH)

export DK_HOME=$(HOME)/ETRI050_DesignKit/ETRI05_12T_openflow_v1.3

# Targets ------------------------------------------------------
TOP_MODULE = space_invaders_engine_glcd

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
# Export environmental variable for C-Synth & Simulation of $(TOP_MODULE).cpp
VERILOG_SRCS =  \
		$(DK_HOME)/verilog/etri05_12t.v \
		../synthesis/$(TOP_MODULE).yosys.v

VERILATOR    = verilator
VL_WARNING   = -Wno-WIDTHTRUNC -Wno-WIDTHEXPAND
VL_SC_PINS	 = --pins-sc-uint
VCFLAGS		+= -CFLAGS -g
VCFLAGS		+= -CFLAGS -DVCD_TRACE_TEST_TB
VCFLAGS		+= -CFLAGS -DVCD_TRACE_DUT_VERILOG
VCFLAGS		+= -CFLAGS -DSC_INCLUDE_FX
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
	@echo '    make clean'
	@echo
	@echo '    make timing_build'
	@echo '    make timing_run'
	@echo '    make timing_clean'
	@echo
	@echo '    make rtl_build'
	@echo '    make rtl_run'
	@echo
	@echo '    * INPUT_DELAY must be set for timing simulation in ps'
	@echo

lint :
	$(VERILATOR) --sc $(VL_SC_PINS) --timing $(VL_WARNING) \
				--top-module $(TOP_MODULE) $(VERILOG_SRCS)

re-build:
	rm -rf $(TARGET_DIR)
	make build

build : $(TARGET_DIR)/$(TARGET)

$(TARGET_DIR)/$(TARGET) : $(VERILOG_SRCS) $(SC_SRCS) $(SC_HDRS)
	$(VERILATOR) --sc $(VL_SC_PINS) $(VL_WARNING) --trace --timing \
				--top-module $(TOP_MODULE) $(VERILOG_DEF) --exe --build \
				$(VCFLAGS) \
				$(VERILOG_SRCS) $(SC_SRCS)
#				--trace-underscore 

run : $(TARGET_DIR)/$(TARGET)
	rm -f $(TOP_MODULE)_fifo
	mkfifo $(TOP_MODULE)_fifo
	python3 ../../simulation/sc_plotDFT2.py &
	./$(TARGET_DIR)/$(TARGET)

wave : V$(TOP_MODULE).vcd
	gtkwave V$(TOP_MODULE).vcd --save=V$(TOP_MODULE).gtkw &

clean :
	rm -f *.vcd
	rm -rf $(TARGET_DIR)
	rm -f ../$(TOP_MODULE)/$(TOP_MODULE).v
	rm -f $(TOP_MODULE)_fifo

debug : $(TARGET_DIR)/$(TARGET)
	ddd $(TARGET_DIR)/$(TARGET)

# ==============================================================================
# SDF Timing Co-Simulation (SystemC TB + Icarus Verilog VPI)
# ==============================================================================
STD_CELL_V ?= $(DK_HOME)/verilog/etri05_12t_timing.v
GATE_NET_V ?= ../pnr/$(TOP_MODULE)_pnr.v
SDF_FILE   ?= ../pnr/$(TOP_MODULE).sdf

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
		-o $(S_TARGET).vvp $(STD_CELL_V) $(GATE_NET_V) tb_sdf_wrapper.v

timing_run: timing_build
	rm -f $(TOP_MODULE)_fifo fifo_sc2v fifo_v2sc
	mkfifo $(TOP_MODULE)_fifo fifo_sc2v fifo_v2sc
	python3 ../../simulation/sc_plotDFT2.py &
	vvp -M. -mvpi_cosim $(S_TARGET).vvp &
	./$(S_TARGET)

timing_wave:
	gtkwave sc_$(TOP_MODULE)_TB.vcd --save=sc_$(TOP_MODULE)_TB.gtkw &
	gtkwave S$(TOP_MODULE)_verilog.vcd &

timing_clean:
	rm -f $(S_TARGET) $(S_TARGET).vvp vpi_cosim.o vpi_cosim.vpi
	rm -f fifo_sc2v fifo_v2sc sdf_annotate.log S$(TOP_MODULE)_verilog.vcd

# ==============================================================================
# RTL Co-Simulation (SystemC TB + Icarus Verilog VPI)
# ==============================================================================
RTL_V ?= ../rtl/$(TOP_MODULE).v

rtl_build: $(SC_SRCS) $(SC_HDRS) S$(TOP_MODULE).h vpi_cosim.c tb_sdf_wrapper.v
	g++ $(S_CFLAGS) $(SC_SRCS) -Wno-unused-result \
			-DINPUT_DELAY=$(INPUT_DELAY) \
			-L$(SYSTEMC_LIBDIR) -lsystemc -lm -lgsl -lSDL2 -o $(S_TARGET)
	iverilog-vpi -DINPUT_DELAY=$(INPUT_DELAY) vpi_cosim.c
	iverilog -g2012 -gspecify -Tmax $(IV_DEFS) \
		-o $(S_TARGET).vvp $(RTL_V) tb_sdf_wrapper.v

rtl_run: rtl_build
	rm -f $(TOP_MODULE)_fifo fifo_sc2v fifo_v2sc
	mkfifo $(TOP_MODULE)_fifo fifo_sc2v fifo_v2sc
	python3 ../../simulation/sc_plotDFT2.py &
	vvp -M. -mvpi_cosim $(S_TARGET).vvp &
	./$(S_TARGET)
