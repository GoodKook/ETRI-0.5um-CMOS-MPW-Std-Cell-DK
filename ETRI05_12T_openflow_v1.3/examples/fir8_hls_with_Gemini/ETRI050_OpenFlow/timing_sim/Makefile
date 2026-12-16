# SystemC Environments -----------------------------------------
export SYSTEMC			= /opt/systemc
export SYSTEMC_HOME		= $(SYSTEMC)
export SYSTEMC_INCLUDE	= $(SYSTEMC_HOME)/include
export SYSTEMC_LIBDIR	= $(SYSTEMC_HOME)/lib
export LD_LIBRARY_PATH	:=$(LD_LIBRARY_PATH):$(SYSTEMC_LIBDIR)

export DK_HOME = ~/ETRI050_DesignKit/ETRI05_12T_openflow_v1.3

DUT_MODULE = fir8
TOP_MODULE = $(DUT_MODULE)

# Build Rules --------------------------------------------------
all :
	@clear
	@if [ ! -e "./sc_$(TOP_MODULE)_TB.cpp" ]; then \
		echo "Symbolic link './sc_$(TOP_MODULE)_TB.cpp' ..."; \
		ln -s ../../simulation/sc_$(TOP_MODULE)_TB.cpp ./sc_$(TOP_MODULE)_TB.cpp; \
	fi
	@echo
	@echo 'Netlist timing simulation using iVerilog-VPI:$(TOP_MODULE)'
	@echo
	@echo '    TOP_MODULE=$(TOP_MODULE) make build'
	@echo '    TOP_MODULE=$(TOP_MODULE) make run'
	@echo
	@echo '    TOP_MODULE=$(TOP_MODULE) make wave'
	@echo
	@echo '    TOP_MODULE=$(TOP_MODULE) make clean'
	@echo
	@echo 'CC BY-NC, by GoodKook, goodkook@gmail.com'
# Build VPI -----------------------------------------------------
VPI_TARGET 	= vpi_stub.vpi
VPI_SRCS 	= \
	../../c_untimed/cnoise.cpp \
	../../c_untimed/$(DUT_MODULE).cpp \
    ./vpi_stub.cpp \
    ./vpi_$(DUT_MODULE)_tb.cpp \
    ./sc_$(DUT_MODULE)_TB.cpp
VPI_HDRS 	= \
	./sc_$(DUT_MODULE)_TB.h  \
	./vpi_$(DUT_MODULE)_tb_exports.h  \
	./vpi_$(DUT_MODULE)_tb_ports.h
VPI_INC_PATH = \
    -I/usr/local/include/iverilog \
    -I$(SYSTEMC_INCLUDE) \
	-I../../c_untimed \
    -I..
VPI_LIB_PATH = \
    -L$(SYSTEMC_LIBDIR)
VPI_CFLAGS = \
    -g -fPIC
VPI_LFLAGS = \
	-shared \
	-latomic \
    -lsystemc \
	-lgsl \
	-lSDL2

$(VPI_TARGET) : $(VPI_SRCS) $(VPI_HDRS)
	$(CXX) $(CXXFLAGS) -DVPI_SIM \
			$(VPI_INC_PATH) $(VPI_LIB_PATH) \
			$(VPI_CFLAGS) \
			$(VPI_SRCS) \
			-DOUTPUT_LATENCY=1 \
			-DFIX_SATURATION \
    		-o $(VPI_TARGET) \
			 $(VPI_LFLAGS)

# iVerilog ---------------------------------------------------------------
IVL_TARGET = $(DUT_MODULE)_TB
IVL_SRCS   = $(IVL_TARGET).v \
			$(DK_HOME)/verilog/etri05_12t_timing.v \
			../pnr/$(DUT_MODULE)_pnr.v

$(IVL_TARGET) : $(IVL_SRCS) $(VPI_TARGET) $(VLT_TARGET)
	iverilog -g2005-sv -Tmin -gspecify -ginterconnect -o $(IVL_TARGET) $(IVL_SRCS)
#	iverilog -g2012 -Tmax -gspecify -ginterconnect -o $(IVL_TARGET) $(IVL_SRCS)

# Cleaning ----------------------------------------------------------------
clean :
	rm -rf $(VLT_DIR)
	rm -f vpi_stub.vpi
	rm -f sc_$(DUT_MODULE)_TB.txt
	rm -f sc_$(DUT_MODULE)_TB.cpp
	rm -f *.vcd
	rm -f $(VPI_TARGET)
	rm -f $(IVL_TARGET)

# Build --------------------------------------------------------
build : $(IVL_TARGET)

run : $(IVL_TARGET) $(VPI_TARGET)
	python3 ../../simulation/sc_plotDFT2.py &
	vvp -M. -mvpi_stub ${IVL_TARGET} -v

wave :
	gtkwave $(DUT_MODULE)_TB.vcd --save=$(DUT_MODULE)_TB.gtkw &
	gtkwave sc_$(DUT_MODULE)_TB.vcd --save=sc_$(DUT_MODULE)_TB.gtkw &
