# SystemC Environments -----------------------------------------
export SYSTEMC          = /opt/systemc
export SYSTEMC_HOME     = $(SYSTEMC)
export SYSTEMC_INCLUDE  = $(SYSTEMC_HOME)/include
export SYSTEMC_LIBDIR   = $(SYSTEMC_HOME)/lib
export LD_LIBRARY_PATH := $(SYSTEMC_LIBDIR):/usr/bin:$(LD_LIBRARY_PATH)

export DK_HOME=~/ETRI050_DesignKit

# Targets ------------------------------------------------------
TOP_MODULE = fir8
#OUTPUT_LATENCY = 4

# Un-Timed Reference -------------------------------------------
REF_INC_PATH = ../../../c_untimed
REF_SRCS     = \
	../../c_untimed/$(TOP_MODULE).cpp \
    ../../c_untimed/cnoise.cpp

# SystemC testbench Reuse --------------------------------------
SC_SRCS =  \
	../../simulation/sc_$(TOP_MODULE)_TB.cpp \
	../../simulation/sc_main.cpp

SC_HDRS = \
	../../simulation/sc_$(TOP_MODULE)_TB.h

# Verilator vars -----------------------------------------------
# Export environmental variable for C-Synth & Simulation of fir8.cpp
VERILOG_SRCS =  \
		$(DK_HOME)/digital_ETRI/khu_etri05_stdcells_func.v \
		../synthesis/$(TOP_MODULE)_mapped.v

VERILATOR    = verilator
VL_WARNING   = -Wno-WIDTHTRUNC -Wno-WIDTHEXPAND
VL_SC_PINS	 = --pins-sc-uint
VCFLAGS		+= -CFLAGS -g
VCFLAGS		+= -CFLAGS -I$(REF_INC_PATH)
VCFLAGS		+= -CFLAGS -I$(EMU_INC_PATH)
VCFLAGS		+= -CFLAGS -DVCD_TRACE_TEST_TB
VCFLAGS		+= -CFLAGS -DVCD_TRACE_DUT_VERILOG
VCFLAGS		+= -CFLAGS -DSC_INCLUDE_FX
VCFLAGS		+= -CFLAGS -Wno-unused-result
VCFLAGS		+= -CFLAGS -DOUTPUT_LATENCY=$(OUTPUT_LATENCY)
VCFLAGS		+= -LDFLAGS -lm
VCFLAGS		+= -LDFLAGS -lgsl
#VCFLAGS		+= -CFLAGS -D$(HW_STYLE)

ifeq ($(OUTPUT_LATENCY), )
	OUTPUT_LATENCY = 1
endif

ifeq ($(FIX_SATURATION), YES)
	VCFLAGS	+= -CFLAGS -DFIX_SATURATION
	FIX_SATURATION=YES
else ifeq ($(FIX_SATURATION), NO)
	FIX_SATURATION=NO
else
	VCFLAGS	+= -CFLAGS -DFIX_SATURATION
	FIX_SATURATION=YES
endif

ifeq ($(IO_8BIT), YES)
	VCFLAGS	+= -CFLAGS -DIO_8BIT
	IO_8BIT=YES
else ifeq ($(IO_8BIT), NO)
	IO_8BIT=NO
else
	VCFLAGS	+= -CFLAGS -DIO_8BIT
	IO_8BIT=YES
endif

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
	@echo '    * Default build options are,'
	@echo '         OUTPUT_LATENCY=$(OUTPUT_LATENCY)'
	@echo '         FIX_SATURATION=$(FIX_SATURATION)'
	@echo '         IO_8BIT=$(IO_8BIT)'
	@echo '    * Options can be specified in the command line, e.g.,'
	@echo '         OUTPUT_LATENCY=4 FIX_SATURATION=NO IO_8BIT=NO make build'
	@echo

lint :
	$(VERILATOR) --sc $(VL_SC_PINS) --timing $(VL_WARNING) \
				--top-module $(TOP_MODULE) $(VERILOG_SRCS)

re-build:
	rm -rf $(TARGET_DIR)
	make build

build : $(TARGET_DIR)/$(TARGET)

$(TARGET_DIR)/$(TARGET) : $(VERILOG_SRCS) $(SC_SRCS) $(SC_HDRS) $(REF_SRCS)
	$(VERILATOR) --sc $(VL_SC_PINS) $(VL_WARNING) --trace --trace-underscore --timing \
				--top-module $(TOP_MODULE) $(VERILOG_DEF) --exe --build \
				$(VCFLAGS) \
				$(VERILOG_SRCS) $(SC_SRCS) $(REF_SRCS)

run : $(TARGET_DIR)/$(TARGET)
	mkfifo fir8_fifo
	python3 ../../simulation/sc_plotDFT2.py &
	./$(TARGET_DIR)/$(TARGET)

wave : V$(TOP_MODULE).vcd
	gtkwave sc_$(TOP_MODULE)_TB.vcd --save=sc_$(TOP_MODULE)_TB.gtkw &
	gtkwave V$(TOP_MODULE).vcd --save=V$(TOP_MODULE).gtkw &

clean :
	rm -f *.vcd
	rm -rf $(TARGET_DIR)
	rm -f $(TOP_MODULE)_fifo

debug : $(TARGET_DIR)/$(TARGET)
	ddd $(TARGET_DIR)/$(TARGET)


