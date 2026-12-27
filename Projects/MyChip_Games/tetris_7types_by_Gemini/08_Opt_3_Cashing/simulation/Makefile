# SystemC Environments -----------------------------------------
export SYSTEMC			= /opt/systemc
export SYSTEMC_HOME		= $(SYSTEMC)
export SYSTEMC_INCLUDE	= $(SYSTEMC_HOME)/include
export SYSTEMC_LIBDIR	= $(SYSTEMC_HOME)/lib
export LD_LIBRARY_PATH	:=$(LD_LIBRARY_PATH):$(SYSTEMC_LIBDIR)
export CXX				= clang++

#---------------------------------------------------------------
TOP_MODULE = tetris_game_system

# SystemC testbench Reuse --------------------------------------
SC_TB_PATH = ../../05_Opt_1_Ext_SRAM_SPI/simulation
SC_SRCS =  \
	$(SC_TB_PATH)/sc_main.cpp \
	$(SC_TB_PATH)/sc_glcd128x64_TLM.cpp \
	$(SC_TB_PATH)/sc_$(TOP_MODULE)_TB.cpp
SC_HDRS = \
	$(SC_TB_PATH)/sc_$(TOP_MODULE)_TB.h \
	$(SC_TB_PATH)/sc_glcd128x64_TLM.h

# Verilator vars -----------------------------------------------
RTL_PATH = \
	../$(TOP_MODULE)

lint: VERILOG_SRCS =  \
	$(RTL_PATH)/$(TOP_MODULE).v \
	$(RTL_PATH)/spi_sram_ctrl.v \
	$(RTL_PATH)/tetris_core_engine.v \
	$(RTL_PATH)/tetris_raster_scaler.v \
	$(RTL_PATH)/spi_sram_slave.v \
	$(RTL_PATH)/tetris_spi_ram_wrapper.v

build: VERILOG_SRCS =  \
	$(RTL_PATH)/$(TOP_MODULE).v \
	$(RTL_PATH)/spi_sram_ctrl.v \
	$(RTL_PATH)/tetris_core_engine.v \
	$(RTL_PATH)/tetris_raster_scaler.v \
	$(RTL_PATH)/spi_sram_slave.v \
	$(RTL_PATH)/tetris_spi_ram_wrapper.v

run: VERILOG_SRCS =  \
	$(RTL_PATH)/$(TOP_MODULE).v \
	$(RTL_PATH)/spi_sram_ctrl.v \
	$(RTL_PATH)/tetris_core_engine.v \
	$(RTL_PATH)/tetris_raster_scaler.v \
	$(RTL_PATH)/spi_sram_slave.v \
	$(RTL_PATH)/tetris_spi_ram_wrapper.v

#-------------------------------------------------------------------------------
VERILATOR    = verilator
VL_WARNING   = -Wno-WIDTHTRUNC -Wno-WIDTHEXPAND -Wno-UNSIGNED
VCFLAGS		+= -CFLAGS -g
VCFLAGS		+= -CFLAGS -I../../c_untimed
VCFLAGS		+= -CFLAGS -I$(SYSTEMC_INCLUDE)
ifeq ($(VCD_TRACE),)
VCFLAGS		+= -CFLAGS -DVCD_TRACE_TEST_TB
VCFLAGS		+= -CFLAGS -DVCD_TRACE_DUT_VERILOG
VCFLAGS		+= -CFLAGS -DVCD_TRACE_GLCD
endif
VCFLAGS		+= -LDFLAGS -lm
VCFLAGS		+= -LDFLAGS -lgsl
VCFLAGS		+= -LDFLAGS -lSDL2
#VCFLAGS		+= -CFLAGS -fPIC
#VCFLAGS		+= -LDFLAGS -shared

# Targets ------------------------------------------------------
#TOP_MODULE   = $(TOP_MODULE)
TARGET       = V$(TOP_MODULE)
TARGET_DIR   = obj_dir

# Build Rules --------------------------------------------------
all :
	@clear
	@if [ ! -n "$(TOP_MODULE)" ];  then \
		echo "*********************************"; \
		echo "!!! TOP_MODULE not declared !!!"; \
		echo "*********************************"; \
		exit 1; \
	fi
	@echo
	@echo 'Makefile for Co-Simulation of Verilog-RTL example, $(TOP_MODULE)'
	@echo
	@echo '    TOP_MODULE=$(TOP_MODULE) make lint'
	@echo '    TOP_MODULE=$(TOP_MODULE) VCD_TRACE=[YES]|NO make build'
	@echo '    make run'
	@echo '    make wave'
	@echo '    make clean'
	@echo
	@echo 'CC BY-NC, by GoodKook, goodkook@gmail.com'
	@echo

lint :
	$(VERILATOR) --sc --timing $(VL_WARNING) --pins-sc-uint \
				--top-module $(TOP_MODULE) $(VERILOG_SRCS)
	$(VERILATOR) --sc --timing $(VL_WARNING) --pins-sc-uint \
				--top spi_sram_slave $(RTL_PATH)/spi_sram_slave.v

build : $(TARGET_DIR)/$(TARGET)

$(TARGET_DIR)/$(TARGET) : $(SC_SRCS) $(SC_HDRS) $(VERILOG_SRCS)
	$(VERILATOR) --sc --timing $(VL_WARNING) --pins-sc-uint \
				--top spi_sram_slave $(RTL_PATH)/spi_sram_slave.v --build
	$(VERILATOR) --sc $(VL_WARNING) --trace --timing --pins-sc-uint \
				--top-module $(TOP_MODULE) $(VERILOG_DEF) --exe --build \
				Vspi_sram_slave__ALL.a \
				$(VCFLAGS) $(VERILOG_SRCS) $(SC_SRCS)

run : $(TARGET_DIR)/$(TARGET)
	./$(TARGET_DIR)/$(TARGET)

wave : V$(TOP_MODULE).vcd sc_$(TOP_MODULE)_TB.vcd
	gtkwave V$(TOP_MODULE).vcd --save=V$(TOP_MODULE).gtkw &
	gtkwave sc_$(TOP_MODULE)_TB.vcd --save=sc_$(TOP_MODULE)_TB.gtkw &

clean :
	rm -rf $(TARGET_DIR)
	rm -f *.vcd

debug : $(TARGET_DIR)/$(TARGET)
	ddd $(TARGET_DIR)/$(TARGET)
