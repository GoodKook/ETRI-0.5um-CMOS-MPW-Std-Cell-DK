# Yosys: simulate the synthesized gate netlist; cell behaviour comes from the Liberty functions
yosys -import
set DK_HOME $::env(DK_HOME)
read_liberty -ignore_miss_func $DK_HOME/lib/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std_tt.lib
read_verilog ./synthesis/$::env(PROJECT).yosys.v ./rtl/tb_$::env(PROJECT).v
hierarchy -top tb_$::env(PROJECT)
yosys proc
flatten
sim -clock clk -resetn rst_n -n 40 -vcd ./simulation/gate.vcd
