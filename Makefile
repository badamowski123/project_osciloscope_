PYTHON  ?= python
IVERILOG ?= iverilog
VVP     ?= vvp

BUILD_SIM := build/sim
SIM_VVP   := $(BUILD_SIM)/tb_top.vvp
SIM_VCD   := $(BUILD_SIM)/tb_top.vcd

.PHONY: all fw sim clean

all: fw sim

fw:
	$(MAKE) -C fw all

$(BUILD_SIM):
	$(PYTHON) -c "import pathlib; pathlib.Path('$(BUILD_SIM)').mkdir(parents=True, exist_ok=True)"

sim: fw $(BUILD_SIM)
	$(IVERILOG) -g2012 -I hw/rtl -f hw/sim/files.f -o $(SIM_VVP)
	$(VVP) $(SIM_VVP)

clean:
	$(MAKE) -C fw clean
	$(PYTHON) -c "import shutil; shutil.rmtree('$(BUILD_SIM)', ignore_errors=True)"
