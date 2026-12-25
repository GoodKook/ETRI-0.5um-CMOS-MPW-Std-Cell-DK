
all:
	@echo "    make build"
	@echo "    make upload_config"
	@echo "    make go"
	@echo "    make clean"

build:
	make -C Prototype build_fw
	make -C Prototype build_fpga
	make -C run/tetris_game_system_SA

upload_config:
	make -C Prototype upload_fw
	make -C Prototype config_fpga

go:
	make -C run/tetris_game_system_SA
	make -C run/tetris_game_system_SA run

clean:
	make -C Prototype clean
	make -C run/tetris_game_system_SA clean
