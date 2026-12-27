# ====================================================================
# Makefile for Tetris SPI RAM Wrapper & Equivalence Check Simulation
# ====================================================================

IVERILOG   = iverilog
VVP        = vvp
GTKWAVE    = gtkwave

# 방법 A: 순수 Verilog-2005 RTL 소스를 수정하지 않고 불필요한 Lint 경고 억제
IVFLAGS    = -g2012 -Wall -Wno-timescale -Wno-sensitivity-entire-array

# 1) Wrapper + PPM 프레임 캡처 시뮬레이션 설정
TOP_WRAP   = tb_tetris_spi_ram_wrapper
VVP_WRAP   = sim_wrapper.vvp
VCD_WRAP   = tb_tetris_spi_ram_wrapper.vcd
FRAME_DIR  = frames

# 2) 원본 vs SPI RAM 1:1 동등성 검증 설정
TOP_EQUIV  = tb_equiv_check
VVP_EQUIV  = sim_equiv.vvp
VCD_EQUIV  = tb_equiv_check.vcd

RTL_SRCS = \
	spi_sram_ctrl.v \
	tetris_core_engine.v \
	tetris_raster_scaler.v \
	tetris_game_system.v \
	spi_sram_slave.v \
	tetris_spi_ram_wrapper.v

REF_SRCS = \
	tetris_original_ref.v

.PHONY: all sim gif equiv wave wave_equiv clean help

all: equiv sim

# 1. 원본 vs SPI RAM 1:1 동등성 자동 비교 시뮬레이션
equiv: $(VVP_EQUIV)
	$(VVP) $(VVP_EQUIV)

$(VVP_EQUIV): $(RTL_SRCS) $(REF_SRCS) tb_equiv_check.v
	$(IVERILOG) $(IVFLAGS) -s $(TOP_EQUIV) -o $(VVP_EQUIV) $(RTL_SRCS) $(REF_SRCS) tb_equiv_check.v

# 2. Wrapper 단독 시뮬레이션 및 PPM 비디오 프레임 캡처
sim: $(VVP_WRAP)
	rm -f frame_*.ppm
	$(VVP) $(VVP_WRAP)
	mkdir -p $(FRAME_DIR)
	mv -f frame_*.ppm $(FRAME_DIR)/ 2>/dev/null || true
	@echo "[INFO] 캡처된 프레임 이미지가 $(FRAME_DIR)/ 폴더에 저장되었습니다."

$(VVP_WRAP): $(RTL_SRCS) tb_tetris_spi_ram_wrapper.v
	$(IVERILOG) $(IVFLAGS) -s $(TOP_WRAP) -o $(VVP_WRAP) $(RTL_SRCS) tb_tetris_spi_ram_wrapper.v

# 3. PPM 이미지를 4배 확대된 애니메이션 GIF로 변환 (ffmpeg 필요)
gif: sim
	@if command -v ffmpeg >/dev/null 2>&1; then \
		ffmpeg -y -framerate 15 -i $(FRAME_DIR)/frame_%03d.ppm \
		       -vf "scale=512:256:flags=neighbor" $(FRAME_DIR)/tetris_sim.gif; \
		echo "[INFO] 애니메이션 GIF 생성 완료: $(FRAME_DIR)/tetris_sim.gif"; \
	else \
		echo "[WARN] ffmpeg가 설치되어 있지 않습니다. $(FRAME_DIR)/frame_000.ppm 파일을 뷰어로 확인하세요."; \
	fi

# 4. GTKWave 파형 확인
wave: $(VCD_WRAP)
	$(GTKWAVE) $(VCD_WRAP) &

$(VCD_WRAP): sim

wave_equiv: $(VCD_EQUIV)
	$(GTKWAVE) $(VCD_EQUIV) &

$(VCD_EQUIV): equiv

# 5. 생성된 모든 산출물 정리
clean:
	rm -rf $(VVP_WRAP) $(VCD_WRAP) $(VVP_EQUIV) $(VCD_EQUIV) $(FRAME_DIR) frame_*.ppm *.lxt2 *.fst

# 6. 사용법 안내
help:
	@echo "사용 가능한 Make 타겟:"
	@echo "  make (또는 make all) : 1:1 동등성 검증(equiv) 및 프레임 캡처(sim) 순차 실행"
	@echo "  make equiv           : 원본 RTL vs SPI RAM RTL 매 클럭 출력 1:1 자동 비교"
	@echo "  make sim             : Wrapper 시뮬레이션 실행 및 frames/frame_XXX.ppm 저장"
	@echo "  make gif             : 캡처된 PPM 이미지를 512x256 애니메이션 GIF로 변환"
	@echo "  make wave            : Wrapper 시뮬레이션 VCD 파형 열기"
	@echo "  make wave_equiv      : 동등성 비교 VCD 파형 열기"
	@echo "  make clean           : 빌드 및 시뮬레이션 산출물 일괄 삭제"
