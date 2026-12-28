# ====================================================================
# Makefile for Tetris SPI RAM Wrapper Simulation (Icarus Verilog)
# ====================================================================

# 툴체인 설정
IVERILOG = iverilog
VVP      = vvp
GTKWAVE  = gtkwave

# 컴파일 옵션 (Verilog-2005 표준 및 모든 경고 활성화)
IVFLAGS  = -g2005 -Wall

# 최상위 테스트벤치 모듈명 및 출력 파일명
TOP_TB   = tb_tetris_spi_ram_wrapper
OUT_VVP  = sim_wrapper.vvp
VCD_FILE = tb_tetris_spi_ram_wrapper.vcd

# RTL 소스 및 테스트벤치 파일 목록
RTL_SRCS = \
	spi_sram_ctrl.v \
	tetris_core_engine.v \
	tetris_raster_scaler.v \
	tetris_game_system.v \
	spi_sram_slave.v \
	tetris_spi_ram_wrapper.v

TB_SRCS  = \
	tb_tetris_spi_ram_wrapper.v

ALL_SRCS = $(RTL_SRCS) $(TB_SRCS)

# 기본 타겟: 컴파일 후 시뮬레이션 실행
.PHONY: all compile sim wave clean help

all: sim

# 1. Verilog 소스 컴파일
compile: $(OUT_VVP)

$(OUT_VVP): $(ALL_SRCS)
	$(IVERILOG) $(IVFLAGS) -s $(TOP_TB) -o $(OUT_VVP) $(ALL_SRCS)

# 2. 시뮬레이션 실행 및 VCD 파형 생성
sim: $(OUT_VVP)
	$(VVP) $(OUT_VVP)
	rm -rf frames
	mkdir frames
	mv frame_*.ppm ./frames
	ffmpeg -framerate 20 -i \
			./frames/frame_%03d.ppm \
			-vf "scale=512:256:flags=neighbor" \
			-loop 0 tetris_sim.gif

# 3. GTKWave로 파형 확인
wave: $(VCD_FILE)
	$(GTKWAVE) $(VCD_FILE) &

$(VCD_FILE): sim

# 4. 생성된 시뮬레이션 산출물 정리
clean:
	rm -f $(OUT_VVP) $(VCD_FILE) *.lxt2 *.fst *.ppm tetris_sim.gif
	rm -rf ./frames

# 5. 사용법 안내
help:
	@echo "사용 가능한 Make 타겟:"
	@echo "  make         : 컴파일 및 시뮬레이션 실행 (기본값)"
	@echo "  make compile : Icarus Verilog 컴파일만 수행 ($(OUT_VVP) 생성)"
	@echo "  make sim     : 컴파일 후 vvp 시뮬레이션 실행 및 VCD 생성"
	@echo "  make wave    : 시뮬레이션 실행 후 GTKWave로 파형 열기"
	@echo "  make clean   : 생성된 .vvp 및 .vcd 파일 삭제"
