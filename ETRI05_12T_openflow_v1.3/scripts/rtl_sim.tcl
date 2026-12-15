set PROJECT $::env(PROJECT)
yosys -import
read_verilog ./rtl/$PROJECT.v ./rtl/tb_$PROJECT.v
prep -top tb_$PROJECT
sim -clock clk -resetn rst_n -n 40 -vcd ./rtl/rtl.vcd

