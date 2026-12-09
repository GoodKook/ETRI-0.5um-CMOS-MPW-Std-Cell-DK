#!/usr/bin/env tclsh

#set DK_HOME $::env(DK_HOME)
set DK_HOME "~/ETRI050_DesignKit/tech"

set gds_file_a   $::env(GDS_A)
set top_cell_a   $::env(TOP_A)

set gds_file_b   $::env(GDS_B)
set top_cell_b   $::env(TOP_B)

# 1. 비교할 GDS 및 파일 경로 설정
#set gds_file_a   "mult8.gds"
#set top_cell_a   "mult8"
#
#set gds_file_b   "mult8_final.gds"
#set top_cell_b   "mult8"

set lvs_script   "$DK_HOME/klayout/etri05_lvl.lvs"
set temp_cir     "temp_ref_a.cir"
set output_lvsdb "result_compare.lvsdb"

# ------------------------------------------------------------------------------
# Step 1: GDS A에서 기준 SPICE 넷리스트 추출
# ------------------------------------------------------------------------------
puts "INFO: Step 1: Extracting netlist from $gds_file_a ..."
set cmd_extract [list klayout -b \
    -r $lvs_script \
    -rd mode=extract \
    -rd gds_file=$gds_file_a \
    -rd top_cell=$top_cell_a \
    -rd out_cir=$temp_cir]

if {[catch {exec {*}$cmd_extract >@stdout 2>@stderr} err]} {
    puts "ERROR: Extraction failed -> $err"
    exit 1
}

# ------------------------------------------------------------------------------
# Step 2: GDS B 추출 및 기준 넷리스트(temp_cir)와 비교
# ------------------------------------------------------------------------------
puts "INFO: Step 2: Comparing $gds_file_b against $gds_file_a ..."
set cmd_compare [list klayout -b \
    -r $lvs_script \
    -rd mode=compare \
    -rd gds_file=$gds_file_b \
    -rd top_cell=$top_cell_b \
    -rd ref_cir=$temp_cir \
    -rd report_file=$output_lvsdb]

if {[catch {exec {*}$cmd_compare >@stdout 2>@stderr} err]} {
    puts "ERROR: Comparison failed -> $err"
    exit 1
}

# 임시 SPICE 파일 삭제 (확인 필요 시 아래 줄 주석 처리)
file delete -force $temp_cir

puts "Done: LVS comparison complete! Report: $output_lvsdb"
puts "GUI View: klayout $gds_file_b -mn $output_lvsdb"
