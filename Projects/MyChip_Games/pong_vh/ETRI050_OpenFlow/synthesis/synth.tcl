# Yosys: map $::env(PROJECT) onto the ETRI 12T cells (LIB = Liberty file)
yosys -import
set LIB $::env(LIB)
set PROJECT $::env(PROJECT)
read_verilog ./rtl/$PROJECT.v
read_verilog ./rtl/ball.v
read_verilog ./rtl/ctrl.v
read_verilog ./rtl/lfsr_6bit.v
read_verilog ./rtl/lfsr_7bit.v
read_verilog ./rtl/paddle.v

synth -top $PROJECT -flatten
dfflibmap -liberty $LIB
abc -liberty $LIB -D 50000
opt_clean
hilomap -singleton -hicell TIEHIX1 Y -locell TIELOX1 Y
setundef -zero
splitnets
opt_clean -purge
stat -liberty $LIB
write_verilog -noattr -noexpr ./synthesis/$PROJECT.yosys.v
