# OpenROAD: Extracting SDF from DEF
set P $::env(DK_HOME)
set L $P/lib/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std
set PROJECT $::env(PROJECT)

read_lef $P/lef/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_tech.lef
read_lef $P/lef/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std.lef
read_liberty $P/lib/NSPL_0p5um_Digital_CMOS_2P3M_5V_V1p1_12T_std_tt_5p00v_27c.lib
read_def ./pnr/$PROJECT.def
write_sdf -divider / -include_typ ./pnr/$PROJECT.sdf
