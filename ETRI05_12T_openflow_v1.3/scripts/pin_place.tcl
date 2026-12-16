## Assign pins by direction to specific edges
#set_io_pin_constraint -direction input -region left:*
#set_io_pin_constraint -direction output -region right:*
#
##place_pins -hor_layers MET3 -ver_layers MET2
#place_pins -hor_layers MET3 -ver_layers MET2 \
#           -corner_avoidance 10.0 \
#           -min_distance 2 -min_distance_in_tracks

######################
# ==============================================================================
# 1. 사용자 설정 (좌/우: MET3, 상/하: MET2 / 비균등 배치 & 직진 배선 유도)
# ==============================================================================
set lr_layer_name "MET3"   ;# left/right 변에 사용할 레이어 (가로 방향 메탈)
set tb_layer_name "MET2"   ;# top/bottom 변에 사용할 레이어 (세로 방향 메탈)
set corner_margin 10.0     ;# 코너 부근 꺾임 방지를 위한 여백 (um)
set track_step 2           ;# 최소 인접 트랙 간격 (2 = 최소 1트랙 이상 띄워 DRC/꺾임 방지)
set pin_length 4.0         ;# 핀 길이 (um) - 꺾임(Jog) 없이 직진 배선이 유도되도록 길게 설정

# 실행할 때마다 매번 다른 난수 시드 생성
expr {srand([clock clicks] ^ [pid])}

# ==============================================================================
# 2. OpenDB에서 다이 영역, 트랙 그리드 및 레이어 최소 선폭 자동 추출
# ==============================================================================
set block [ord::get_db_block]
set tech [ord::get_db_tech]
set dbu [$block getDbUnitsPerMicron]
set die_area [$block getDieArea]

set xmin [expr {double([$die_area xMin]) / $dbu}]
set ymin [expr {double([$die_area yMin]) / $dbu}]
set xmax [expr {double([$die_area xMax]) / $dbu}]
set ymax [expr {double([$die_area yMax]) / $dbu}]

set lr_layer [$tech findLayer $lr_layer_name]
set tb_layer [$tech findLayer $tb_layer_name]

if {$lr_layer eq "NULL" || $tb_layer eq "NULL"} {
    error "지정한 레이어($lr_layer_name 또는 $tb_layer_name)를 찾을 수 없습니다."
}

set lr_pin_width [expr {double([$lr_layer getWidth]) / $dbu}]
set tb_pin_width [expr {double([$tb_layer getWidth]) / $dbu}]

set lr_grid [$block findTrackGrid $lr_layer]
set tb_grid [$block findTrackGrid $tb_layer]

if {$lr_grid eq "NULL" || $tb_grid eq "NULL"} {
    error "트랙 그리드가 없습니다. 이 스크립트 실행 전에 make_tracks를 먼저 호출하세요."
}

# ==============================================================================
# 3. 입력용(Left + Top) 및 출력용(Right + Bottom) 슬롯 생성 (트랙 정중앙 정합)
# ==============================================================================
set in_slots {}
set out_slots {}
#set half_len [expr {$pin_length / 2.0}]

set y_tracks_dbu [$lr_grid getGridY]
set x_tracks_dbu [$tb_grid getGridX]

# 3-1. [입력] Left 변 (MET3, 오른쪽으로 곧게 뻗는 가로 핀)
set y_count 0
foreach y_dbu $y_tracks_dbu {
    set y [expr {double($y_dbu) / $dbu}]
    if {$y >= ($ymin + $corner_margin) && $y <= ($ymax - $corner_margin)} {
        if {[expr {$y_count % $track_step}] == 0} {
            #lappend in_slots [list [expr {$xmin + $half_len}] $y $lr_layer_name [list $pin_length $lr_pin_width]]
            lappend in_slots [list [expr {$xmin}] $y $lr_layer_name [list $pin_length $lr_pin_width]]
        }
        incr y_count
    }
}

# 3-2. [입력] Top 변 (MET2, 아래쪽으로 곧게 뻗는 세로 핀)
set x_count 0
foreach x_dbu $x_tracks_dbu {
    set x [expr {double($x_dbu) / $dbu}]
    if {$x >= ($xmin + $corner_margin) && $x <= ($xmax - $corner_margin)} {
        if {[expr {$x_count % $track_step}] == 0} {
            #lappend in_slots [list $x [expr {$ymax - $half_len}] $tb_layer_name [list $tb_pin_width $pin_length]]
            lappend in_slots [list $x [expr {$ymax - $pin_length}] $tb_layer_name [list $tb_pin_width $pin_length]]
        }
        incr x_count
    }
}

# 3-3. [출력] Right 변 (MET3, 왼쪽으로 곧게 뻗는 가로 핀)
set y_count 0
foreach y_dbu $y_tracks_dbu {
    set y [expr {double($y_dbu) / $dbu}]
    if {$y >= ($ymin + $corner_margin) && $y <= ($ymax - $corner_margin)} {
        if {[expr {$y_count % $track_step}] == 0} {
            #lappend out_slots [list [expr {$xmax - $half_len}] $y $lr_layer_name [list $pin_length $lr_pin_width]]
            lappend out_slots [list [expr {$xmax}] $y $lr_layer_name [list $pin_length $lr_pin_width]]
        }
        incr y_count
    }
}

# 3-4. [출력] Bottom 변 (MET2, 위쪽으로 곧게 뻗는 세로 핀)
set x_count 0
foreach x_dbu $x_tracks_dbu {
    set x [expr {double($x_dbu) / $dbu}]
    if {$x >= ($xmin + $corner_margin) && $x <= ($xmax - $corner_margin)} {
        if {[expr {$x_count % $track_step}] == 0} {
            #lappend out_slots [list $x [expr {$ymin + $half_len}] $tb_layer_name [list $tb_pin_width $pin_length]]
            lappend out_slots [list $x [expr {$ymin + $pin_length}] $tb_layer_name [list $tb_pin_width $pin_length]]
        }
        incr x_count
    }
}

# ==============================================================================
# 4. 리스트 무작위 셔플 및 비균등 직진 배치 프로시저
# ==============================================================================
proc shuffle_list {lst} {
    set len [llength $lst]
    for {set i [expr {$len - 1}]} {$i > 0} {incr i -1} {
        set j [expr {int(rand() * ($i + 1))}]
        set tmp [lindex $lst $i]
        lset lst $i [lindex $lst $j]
        lset lst $j $tmp
    }
    return $lst
}

set in_pins {}
set out_pins {}

foreach port [get_ports *] {
    set pin_name [get_name $port]
    set bterm [$block findBTerm $pin_name]
    if {$bterm ne "NULL"} {
        set io_type [$bterm getIoType]
        if {$io_type eq "INPUT"} {
            lappend in_pins $pin_name
        } else {
            lappend out_pins $pin_name
        }
    }
}

set in_pins  [shuffle_list $in_pins]
set out_pins [shuffle_list $out_pins]

proc place_group_pins_nonuniform {pin_list slot_list group_label block} {
    set num_pins [llength $pin_list]
    set num_slots [llength $slot_list]

    if {$num_pins == 0} {
        return
    }
    if {$num_slots < $num_pins} {
        error "$group_label 가용 슬롯($num_slots)이 핀 개수($num_pins)보다 적습니다. track_step을 1로 낮추거나 corner_margin을 줄이세요."
    }

    # 슬롯 자체를 무작위로 섞어 균등 간격이 아닌 비균등 트랙에 배치
    set shuffled_slots [shuffle_list $slot_list]

    for {set i 0} {$i < $num_pins} {incr i} {
        set pin_name [lindex $pin_list $i]
        set slot [lindex $shuffled_slots $i]

        set px [lindex $slot 0]
        set py [lindex $slot 1]
        set player [lindex $slot 2]
        set psize [lindex $slot 3]

        place_pin -pin_name $pin_name \
                  -layer $player \
                  -location [list $px $py] \
                  -pin_size $psize

        set bterm [$block findBTerm $pin_name]
        if {$bterm ne "NULL"} {
            foreach bpin [$bterm getBPins] {
                $bpin setPlacementStatus PLACED
            }
        }
    }
}

# ==============================================================================
# 5. 입력(좌/상) 및 출력(우/하) 핀 실행 및 고정
# ==============================================================================
place_group_pins_nonuniform $in_pins  $in_slots  "입력(Left:MET3 + Top:MET2)"       $block
place_group_pins_nonuniform $out_pins $out_slots "출력(Right:MET3 + Bottom:MET2)"   $block

puts "비균등 직진 배치 완료: 핀 길이 ${pin_length}um, 좌/우 MET3, 상/하 MET2 적용됨."
