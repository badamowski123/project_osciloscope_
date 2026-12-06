CROSS   ?= riscv-none-elf-
CC      := $(CROSS)gcc
OBJCOPY := $(CROSS)objcopy
OBJDUMP := $(CROSS)objdump
SIZE    := $(CROSS)size
PYTHON  ?= python

# Uwaga: przed zmianą na rv32im włącz ENABLE_MUL=1 i ENABLE_DIV=1 w hw/rtl/top.v
MARCH   ?= rv32im
MABI    ?= ilp32

BUILD_DIR := ../build/fw
LDSCRIPT  := linker/sections.lds
SRCS_ASM  := startup/start.S
SRCS_C    := $(wildcard src/*.c)

CFLAGS := -march=$(MARCH) -mabi=$(MABI) -Os -Wall -Wextra -ffreestanding -nostdlib -Iinclude
LDFLAGS := -T $(LDSCRIPT) -nostdlib -Wl,--gc-sections

ELF := $(BUILD_DIR)/firmware.elf
BIN := $(BUILD_DIR)/firmware.bin
HEX := $(BUILD_DIR)/firmware.hex
ASM := $(BUILD_DIR)/firmware.dis

.PHONY: all clean disasm size

all: $(HEX)

$(BUILD_DIR):
	$(PYTHON) -c "import pathlib; pathlib.Path('$(BUILD_DIR)').mkdir(parents=True, exist_ok=True)"

$(ELF): $(SRCS_ASM) $(SRCS_C) $(LDSCRIPT) include/mmap.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(LDFLAGS) $(SRCS_ASM) $(SRCS_C) -o $@
	$(SIZE) $@

$(BIN): $(ELF)
	$(OBJCOPY) -O binary $< $@

$(HEX): $(BIN) ../scripts/bin2hex.py
	$(PYTHON) ../scripts/bin2hex.py $< $@

disasm: $(ELF)
	$(OBJDUMP) -d -S $< > $(ASM)

size: $(ELF)
	$(SIZE) $<

clean:
	$(PYTHON) -c "import shutil; shutil.rmtree('$(BUILD_DIR)', ignore_errors=True)"
