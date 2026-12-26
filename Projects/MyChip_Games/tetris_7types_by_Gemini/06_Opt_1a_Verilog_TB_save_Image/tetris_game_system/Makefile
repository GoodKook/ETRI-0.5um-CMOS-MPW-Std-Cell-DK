# ====================================================================
# Makefile for Tetris SPI RAM Wrapper Simulation & Frame Capture
# ====================================================================

IVERILOG  = iverilog
VVP       = vvp
GTKWAVE   = gtkwave

IVFLAGS   = -g2005 -Wall

TOP_TB    = tb_tetris_spi_ram_wrapper
OUT_VVP   = sim_wrapper.vvp
VCD_FILE  = tb_tetris_spi_ram_wrapper.vcd
FRAME_DIR = frames

RTL_DIR = ../../05_Opt_1_Ext_SRAM_SPI/tetris_game_system
RTL_SRCS = \
	$(RTL_DIR)/spi_sram_ctrl.v \
	$(RTL_DIR)/tetris_core_engine.v \
	$(RTL_DIR)/tetris_raster_scaler.v \
	$(RTL_DIR)/tetris_game_system.v \
	$(RTL_DIR)/spi_sram_slave.v \
	$(RTL_DIR)/tetris_spi_ram_wrapper.v

TB_SRCS  = \
	tb_tetris_spi_ram_wrapper.v

ALL_SRCS = $(RTL_SRCS) $(TB_SRCS)

.PHONY: all compile sim gif wave clean help

all: sim

# 1. Verilog 소스 컴파일
compile: $(OUT_VVP)

$(OUT_VVP): $(ALL_SRCS)
	$(IVERILOG) $(IVFLAGS) -s $(TOP_TB) -o $(OUT_VVP) $(ALL_SRCS)

# 2. 시뮬레이션 실행 (VCD 파형 및 frame_XXX.ppm 생성)
sim: $(OUT_VVP)
	rm -f frame_*.ppm
	$(VVP) $(OUT_VVP)
	mkdir -p $(FRAME_DIR)
	mv -f frame_*.ppm $(FRAME_DIR)/ 2>/dev/null || true
	@echo "[INFO] 캡처된 프레임 이미지가 $(FRAME_DIR)/ 폴더에 저장되었습니다."

# 3. PPM 이미지를 4배 확대된 애니메이션 GIF로 변환 (ffmpeg 필요)
gif: sim
	@if command -v ffmpeg >/dev/null 2>&1; then \
		ffmpeg -y -framerate 15 -i $(FRAME_DIR)/frame_%03d.ppm \
		       -vf "scale=512:256:flags=neighbor" $(FRAME_DIR)/tetris_sim.gif; \
		echo "[INFO] 애니메이션 GIF 생성 완료: $(FRAME_DIR)/tetris_sim.gif"; \
	else \
		echo "[WARN] ffmpeg가 설치되어 있지 않습니다. $(FRAME_DIR)/frame_000.ppm 파일을 이미지 뷰어로 직접 여세요."; \
	fi

# 4. GTKWave로 파형 확인
wave: $(VCD_FILE)
	$(GTKWAVE) $(VCD_FILE) &

$(VCD_FILE): sim

# 5. 산출물 일괄 정리
clean:
	rm -rf $(OUT_VVP) $(VCD_FILE) $(FRAME_DIR) frame_*.ppm *.lxt2 *.fst

# 6. 도움말
help:
	@echo "사용 가능한 Make 타겟:"
	@echo "  make         : 컴파일 및 시뮬레이션 실행 -> frames/frame_XXX.ppm 저장"
	@echo "  make compile : Icarus Verilog 컴파일만 수행"
	@echo "  make gif     : 시뮬레이션 후 4배 확대(512x256) 애니메이션 GIF 생성 (ffmpeg 필요)"
	@echo "  make wave    : GTKWave로 VCD 파형 열기"
	@echo "  make clean   : 생성된 모든 시뮬레이션/이미지 파일 삭제"
