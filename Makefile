PYTHON   ?= python
IVERILOG ?= iverilog
VVP      ?= vvp

BUILD_SIM := build/sim
SIM_VVP   := $(BUILD_SIM)/tb_top.vvp
SIM_VCD   := $(BUILD_SIM)/tb_top.vcd
SIM_HEX   := $(BUILD_SIM)/firmware.hex
SIM_WORDS ?= 4096

RTL_LINT_FILES := \
	hw/sim/gowin_sim_stubs.v \
	hw/rtl/cpu/picorv32.v \
	hw/rtl/video/tmds_encoder.v \
	hw/rtl/video/video_timing.v \
	hw/rtl/video/top_hdmi.v \
	hw/rtl/top.v \
	hw/rtl/cpu/ram.v

.PHONY: all fw sim lint clean

all: fw sim

fw:
	$(MAKE) -C fw all

$(BUILD_SIM):
	$(PYTHON) -c "import pathlib; pathlib.Path('$(BUILD_SIM)').mkdir(parents=True, exist_ok=True)"

sim: fw $(BUILD_SIM)
	$(PYTHON) scripts/bin2hex.py build/fw/firmware.bin $(SIM_HEX) --words $(SIM_WORDS)
	$(IVERILOG) -g2012 -I hw/rtl -DFIRMWARE_HEX=\"$(SIM_HEX)\" -f hw/sim/files.f -o $(SIM_VVP)
	$(VVP) $(SIM_VVP)

lint:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -I hw/rtl -t null $(RTL_LINT_FILES)

clean:
	$(MAKE) -C fw clean
	$(PYTHON) -c "import shutil; shutil.rmtree('$(BUILD_SIM)', ignore_errors=True)"
