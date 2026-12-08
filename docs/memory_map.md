# Mapa pamięci SoC (PicoRV32IM + Tang Nano 20K)

Plik stanowi jedyne źródło dokumentacji mapy adresowej, wspólne dla RTL ([mmap.vh](../hw/rtl/include/mmap.vh)) oraz firmware ([mmap.h](../fw/include/mmap.h)), ujednolicone z aktualnym planem architektury ([PLAN_ARCHITEKTURY_OSCYLOSKOPU.md](PLAN_ARCHITEKTURY_OSCYLOSKOPU.md)).

Górne 4 bity adresu (`mem_addr[31:28]`) wyznaczają główny region pamięci/MMIO:
- `0x0` – pamięć programu i danych (`prog_ram`, BSRAM)
- `0x1` – peryferia I/O (`uart_gpio`: LED, UART, przyciski/enkoder)
- `0x2` – podsystem oscyloskopu (`scope_regs` oraz okno próbek `sample_bsram`)
- `0x3` – nakładka tekstowa HDMI (`osd_char_ram`, BSRAM)

## 1. Główne obszary adresowe

| Zakres adresów | Rozmiar | Moduł | Dostęp | Status | Opis |
|---|---|---|---|---|---|
| `0x0000_0000` – `0x0000_3FFF` | 16 KB *(docelowo 32 KB do `0x0000_7FFF`)* | `prog_ram` (BSRAM) | R/W/X | **Aktywne** | Pamięć kodu, stałych, zmiennych i stosu PicoRV32 (`firmware.hex`) |
| `0x1000_0000` – `0x1000_0003` | 4 B | `led` (`uart_gpio`) | R/W | **Aktywne** | Bity `[5:0]` sterują diodami `LED0`–`LED5` (w RTL inwersja: stan `0` zapala diodę) |
| `0x1000_0100` – `0x1000_0107` | 8 B | `uart` (`uart_gpio`) | R/W | Planowane | Konsola UART 115200 bps (USB-C BL616) |
| `0x1000_0200` – `0x1000_0207` | 8 B | `gpio` (`uart_gpio`) | R/W | Planowane | Przyciski (z debouncerem) i opcjonalny enkoder obrotowy |
| `0x2000_0000` – `0x2000_0017` | 24 B | `scope_regs` | R/W | Planowane | Rejestry sterujące i statusowe toru akwizycji ADS8681 / triggera / wyświetlania |
| `0x2001_0000` – `0x2001_0FFF` | 4 KB | `sample_bsram` | RO | Planowane | Okno odczytu zamrożonego banku Ping-Pong: `2048 × 16 bit` |
| `0x3000_0000` – `0x3000_0FFF` | 4 KB *(patrz uwaga)* | `osd_char_ram` | R/W (zapis CPU) | Planowane | Tablica znaków ASCII nakładki OSD (`80 × 30` dla 640×480) |

> **Uwagi:**
> - **RAM (`prog_ram`):** w `hw/rtl/top.v` (`MEM_WORDS = 4096`), `fw/linker/sections.lds` oraz `Makefile` (`SIM_WORDS = 4096`) aktywne jest obecnie **16 KB** (8 bloków BSRAM). Rozszerzenie do docelowych **32 KB** z planu wymaga jednoczesnej zmiany w tych plikach oraz w `mmap.vh` i `mmap.h`.
> - **OSD (`osd_char_ram`):** plan podaje 4 KB dla `80 × 30` znaków (640×480). Obecny tor HDMI w `hw/rtl/video/` działa w `1280 × 720`, co dla czcionki `8 × 16` bez skalowania oznacza `160 × 45 = 7200` znaków (okno 8 KB: `0x3000_0000` – `0x3000_1FFF`).

## 2. Szczegółowa mapa rejestrów

### 2.1. Peryferia `uart_gpio` (`0x1000_0000`)

| Adres | Nazwa | Dostęp | Status | Znaczenie bitów |
|---|---|---|---|---|
| `0x1000_0000` | `LED` | R/W | **Aktywne** | `[5:0]` stan diod `LED0`–`LED5` (`1` = zapalona w C, negowana w RTL) |
| `0x1000_0100` | `UART_DATA` | R/W | Planowane | `[7:0]` zapis: wysłanie bajtu TX; odczyt: odebrany bajt RX |
| `0x1000_0104` | `UART_STATUS` | RO | Planowane | `[0]` `TX_BUSY`, `[1]` `RX_VALID` |
| `0x1000_0200` | `GPIO_BTN` | RO | Planowane | Odfiltrowany (po synchronizacji i debouncerze) stan przycisków |
| `0x1000_0204` | `GPIO_ENC` | R/W | Planowane | Licznik obrotu enkodera kwadraturowego |

### 2.2. Rejestry oscyloskopu `scope_regs` (`0x2000_0000`)

| Adres | Offset | Nazwa | Dostęp | Status | Znaczenie bitów |
|---|---|---|---|---|---|
| `0x2000_0000` | `+0x00` | `SCOPE_CTRL` | R/W | Planowane | `[0]` `RUN/HOLD`, `[1]` `SINGLE`, `[2]` `TRIG_SLOPE` (`0` = ↑, `1` = ↓), `[3]` `AUTO_MODE`, `[4]` `ARM` (impuls) |
| `0x2000_0004` | `+0x04` | `SCOPE_STATUS` | RO | Planowane | `[0]` `FRAME_READY`, `[1]` `TRIGGERED`, `[2]` `SPI_CFG_BUSY`, `[15:8]` `FRAME_SEQ_ID` (licznik ramek) |
| `0x2000_0008` | `+0x08` | `TRIG_LEVEL` | R/W | Planowane | `[15:0]` próg wyzwalacza w kodzie ADC (`0x8000` = 0 V w trybie bipolarnym), `[23:16]` histereza |
| `0x2000_000C` | `+0x0C` | `TIMEBASE` | R/W | Planowane | `[15:0]` `sample_period` (SPI Master), `[31:16]` `decim_div` (Decymator) |
| `0x2000_0010` | `+0x10` | `ADS_SPI_CMD` | WO | Planowane | Zapis 32-bitowego słowa SPI dla ADS8681 (np. `0xD014_0004` → `RANGE_SEL_REG`) |
| `0x2000_0014` | `+0x14` | `DISPLAY_CFG` | R/W | Planowane | `[0]` pokaż siatkę, `[1]` pokaż linię triggera, `[2]` zamrożenie klatki na HDMI |
