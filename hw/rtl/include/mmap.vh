// Wspólna mapa adresowa SoC (odpowiednik fw/include/mmap.h oraz docs/memory_map.md)
// Zgodna z docs/PLAN_ARCHITEKTURY_OSCYLOSKOPU.md

// Region 0x0: Pamięć programu i danych (BSRAM)
// Uwaga: aktywne 16 KB (MEM_WORDS = 4096 w top.v); docelowo wg planu 32 KB (32'h0000_8000).
localparam [31:0] RAM_BASE               = 32'h0000_0000;
localparam [31:0] RAM_SIZE               = 32'h0000_4000;

// Region 0x1: Peryferia I/O (uart_gpio)
localparam [31:0] MMIO_IO_BASE           = 32'h1000_0000;
localparam [31:0] MMIO_LED_ADDR          = 32'h1000_0000; // [AKTYWNE]  R/W: bity [5:0] LED0-LED5

localparam [31:0] MMIO_UART_BASE         = 32'h1000_0100; // [PLANOWANE]
localparam [31:0] MMIO_UART_DATA_ADDR    = 32'h1000_0100; // R/W: [7:0] TX/RX
localparam [31:0] MMIO_UART_STATUS_ADDR  = 32'h1000_0104; // RO:  [0] TX_BUSY, [1] RX_VALID

localparam [31:0] MMIO_GPIO_BASE         = 32'h1000_0200; // [PLANOWANE]
localparam [31:0] MMIO_GPIO_BTN_ADDR     = 32'h1000_0200; // RO:  stan przycisków (po debouncerze)
localparam [31:0] MMIO_GPIO_ENC_ADDR     = 32'h1000_0204; // R/W: licznik enkodera

// Region 0x2: Podsystem oscyloskopu (scope_regs + sample_bsram) [PLANOWANE]
localparam [31:0] MMIO_SCOPE_BASE        = 32'h2000_0000;
localparam [31:0] MMIO_SCOPE_CTRL_ADDR   = 32'h2000_0000; // +0x00 R/W
localparam [31:0] MMIO_SCOPE_STATUS_ADDR = 32'h2000_0004; // +0x04 RO
localparam [31:0] MMIO_TRIG_LEVEL_ADDR   = 32'h2000_0008; // +0x08 R/W
localparam [31:0] MMIO_TIMEBASE_ADDR     = 32'h2000_000C; // +0x0C R/W
localparam [31:0] MMIO_ADS_SPI_CMD_ADDR  = 32'h2000_0010; // +0x10 WO
localparam [31:0] MMIO_DISPLAY_CFG_ADDR  = 32'h2000_0014; // +0x14 R/W

localparam [31:0] MMIO_SAMPLE_BASE       = 32'h2001_0000; // Okno RO: 2048 x 16 bit
localparam [31:0] MMIO_SAMPLE_SIZE       = 32'h0000_1000; // 4 KB

// Region 0x3: Nakładka tekstowa OSD (osd_char_ram, BSRAM) [PLANOWANE]
// Uwaga: 4 KB wg planu dla 640x480 (80x30); dla 1280x720 (160x45) potrzebne 8 KB (32'h0000_2000).
localparam [31:0] MMIO_OSD_BASE          = 32'h3000_0000;
localparam [31:0] MMIO_OSD_SIZE          = 32'h0000_1000;
