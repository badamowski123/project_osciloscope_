CROSS   ?= riscv-none-elf-
CC      := $(CROSS)gcc
OBJCOPY := $(CROSS)objcopy
OBJDUMP := $(CROSS)objdump
SIZE    := $(CROSS)size
PYTHON  ?= python

# Uwaga: przed zmianą na rv32i/rv32im zsynchronizuj ENABLE_MUL i ENABLE_DIV w hw/rtl/top.v
MARCH   ?= rv32im
MABI    ?= ilp32

# Opcjonalny padding pliku .hex do liczby 32-bitowych slow BSRAM (0 = wylaczony)
HEX_WORDS ?= 0
HEX_PAD_ARG := $(if $(filter-out 0,$(HEX_WORDS)),--words $(HEX_WORDS),)

BUILD_DIR := ../build/fw
OBJ_DIR   := $(BUILD_DIR)/obj
LDSCRIPT  := linker/sections.lds
SRCS_ASM  := startup/start.S
SRCS_C    := $(wildcard src/*.c)

OBJS := $(patsubst %.S,$(OBJ_DIR)/%.o,$(SRCS_ASM)) \
        $(patsubst %.c,$(OBJ_DIR)/%.o,$(SRCS_C))
DEPS := $(OBJS:.o=.d)

ARCH_FLAGS := -march=$(MARCH) -mabi=$(MABI)
WARN_FLAGS := -Wall -Wextra
DEP_FLAGS  := -MMD -MP
OPT_FLAGS  := -Os -ffreestanding -Iinclude

ASFLAGS := $(ARCH_FLAGS) $(WARN_FLAGS) $(OPT_FLAGS) $(DEP_FLAGS)
CFLAGS  := $(ARCH_FLAGS) $(WARN_FLAGS) $(OPT_FLAGS) $(DEP_FLAGS) -ffunction-sections -fdata-sections

ELF := $(BUILD_DIR)/firmware.elf
BIN := $(BUILD_DIR)/firmware.bin
HEX := $(BUILD_DIR)/firmware.hex
ASM := $(BUILD_DIR)/firmware.dis
MAP := $(BUILD_DIR)/firmware.map

LDFLAGS := -T $(LDSCRIPT) -nostdlib -Wl,--gc-sections -Wl,--no-warn-rwx-segments -Wl,-Map=$(MAP)

.PHONY: all clean disasm size

all: $(HEX)

$(BUILD_DIR):
	$(PYTHON) -c "import pathlib; pathlib.Path('$(BUILD_DIR)').mkdir(parents=True, exist_ok=True)"

$(OBJ_DIR)/%.o: %.S
	$(PYTHON) -c "import pathlib; pathlib.Path('$(@D)').mkdir(parents=True, exist_ok=True)"
	$(CC) $(ASFLAGS) -c $< -o $@

$(OBJ_DIR)/%.o: %.c
	$(PYTHON) -c "import pathlib; pathlib.Path('$(@D)').mkdir(parents=True, exist_ok=True)"
	$(CC) $(CFLAGS) -c $< -o $@

$(ELF): $(OBJS) $(LDSCRIPT) | $(BUILD_DIR)
	$(CC) $(ARCH_FLAGS) $(LDFLAGS) $(OBJS) -lgcc -o $@
	$(SIZE) $@

$(BIN): $(ELF)
	$(OBJCOPY) -O binary $< $@

$(HEX): $(BIN) ../scripts/bin2hex.py
	$(PYTHON) ../scripts/bin2hex.py $< $@ $(HEX_PAD_ARG)

disasm: $(ELF)
	$(OBJDUMP) -d -S $< > $(ASM)

size: $(ELF)
	$(SIZE) $<

clean:
	$(PYTHON) -c "import shutil; shutil.rmtree('$(BUILD_DIR)', ignore_errors=True)"

-include $(DEPS)
