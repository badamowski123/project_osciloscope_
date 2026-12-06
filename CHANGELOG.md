# Dziennik zmian (CHANGELOG)

Wszystkie istotne zmiany w strukturze projektu, kodzie RTL, firmware oraz narzędziach budowania.

---

## [2026-11-29 20:57] Reorganizacja struktury projektu FPGA + RISC-V

project_osciloscope/
├── project_osciloscope.gprj       # Projekt Gowin EDA zostaje w root
├── .gitignore
├── Makefile                       # Główny punkt wejścia (build fw, sim, czyszczenie)
│
├── hw/                            # Wszystko co dotyczy FPGA (alternatywnie: zostawić nazwę src/)
│   ├── rtl/                       # Syntezowalny Verilog/SystemVerilog
│   │   ├── top.v
│   │   ├── cpu/                   # picorv32.v + ewentualne wrappery magistrali
│   │   ├── periph/                # Kontrolery MMIO: UART, SPI, enkoder, przyciski, LED
│   │   ├── scope/                 # Akwizycja ADC, trigger, bufor próbek (BRAM/SDRAM)
│   │   └── video/                 # Generator HDMI / SPI LCD + warstwa OSD/menu
│   ├── ip/                        # Wygenerowane IP z Gowin (PLL/rPLL, BSRAM, SDRAM)
│   ├── constraints/               # tangnano20k.cst, tangnano20k.sdc
│   └── sim/                       # Testbenche dla iverilog + skrypty .gtkw
│
├── fw/                            # Firmware RISC-V (obecne compilation/)
│   ├── Makefile
│   ├── linker/
│   │   └── sections.lds
│   ├── startup/
│   │   └── start.S
│   ├── include/                   # Nagłówki: mapa pamięci MMIO, sterowniki, fonty
│   └── src/                       # main.c, obsługa menu, matematyka (FFT/RMS/Vpp), HAL
│
├── scripts/                       # Narzędzia pomocnicze (np. bin2hex.py, generator mapy MMIO)
├── docs/                          # Plan projektu (z "Nowy folder"), schematy blokowe, mapa rejestrów
│
├── build/                         # Katalog generowany (w .gitignore!)
│   ├── fw/                        # firmware.elf, firmware.bin, firmware.hex
│   └── sim/                       # symulacja.vvp, wynik.vcd
└── impl/                          # Generowane przez Gowin EDA (w .gitignore)

### Zmiany w strukturze katalogów
- Rozdzielono domenę sprzętową i programową na czytelne katalogi:
  - `hw/` – wszystko co dotyczy FPGA (`rtl/`, `ip/`, `constraints/`, `sim/`).
    - Przeniesiono `src/picorv32.v` → `hw/rtl/cpu/picorv32.v`
    - Przeniesiono `src/top.v` → `hw/rtl/top.v`
    - Przeniesiono `src/tangnano20k.cst` → `hw/constraints/tangnano20k.cst`
    - Przeniesiono `src/tangnano20k.sdc` → `hw/constraints/tangnano20k.sdc`
    - Utworzono podkatalogi na dalsze moduły oscyloskopu: `hw/rtl/periph/`, `hw/rtl/scope/`, `hw/rtl/video/`, `hw/rtl/include/`, `hw/ip/`.
  - `fw/` – firmware dla PicoRV32 (zamiast `compilation/`).
    - Przeniesiono `compilation/sections.lds` → `fw/linker/sections.lds`
    - Przeniesiono `compilation/start.S` → `fw/startup/start.S`
    - Przeniesiono `compilation/main.c` → `fw/src/main.c`
    - Utworzono `fw/include/mmap.h` ze wspólnymi definicjami adresów MMIO.
  - `scripts/` – przeniesiono i uogólniono `compilation/bin2hex.py` → `scripts/bin2hex.py` (obsługa ścieżek wejścia/wyjścia z argumentów CLI).
  - `docs/` – przeniesiono dokumentację projektu z `Nowy folder/` (`Plan projektu — Oscyloskop cyfrowy na FPGA Tang Nano 20K (PicoRV32).pdf`) oraz utworzono `docs/memory_map.md`.
  - `build/` – wydzielony katalog na artefakty budowania (`build/fw/` oraz `build/sim/`).
- Usunięto przestarzałe katalogi/pliki: `src/`, `compilation/`, `Nowy folder/`, `compilation/Nowy Dokument tekstowy.txt` oraz `firmware.hex` z katalogu głównego (zastąpiony przez `build/fw/firmware.hex`).

### Zmiany w plikach konfiguracyjnych i kodzie
- **`project_osciloscope.gprj`**: zaktualizowano ścieżki plików źródłowych i ograniczeń (`hw/rtl/cpu/picorv32.v`, `hw/rtl/top.v`, `hw/constraints/tangnano20k.cst`, `hw/constraints/tangnano20k.sdc`).
- **`hw/rtl/include/mmap.vh` oraz `fw/include/mmap.h`**: wydzielono wspólną mapę adresową MMIO (na ten moment `MMIO_LED_ADDR = 0x10000000`) dla RTL i C.
- **`hw/rtl/top.v`**: podłączono `include/mmap.vh` i zmieniono domyślną ścieżkę `$readmemh` na makro `FIRMWARE_HEX` wskazujące `build/fw/firmware.hex`.
- **`fw/src/main.c`**: zastąpiono zahardkodowany adres LED odwołaniem do `mmap.h`.
- **`fw/linker/sections.lds`**: dodano `ENTRY(_start)` oraz `KEEP(*(.text.start))`, aby flaga linkera `-Wl,--gc-sections` nie usuwała kodu startowego.
- **`Makefile` oraz `fw/Makefile`**: zautomatyzowano kompilację firmware (`riscv-none-elf-gcc` → `.elf` → `.bin` → `build/fw/firmware.hex`) oraz symulację RTL (`iverilog` + `vvp`).
- **`hw/sim/files.f` oraz `hw/sim/tb_top.v`**: dodano bazowy testbench weryfikujący reset oraz start procesora z zrzutem przebiegów do `build/sim/tb_top.vcd`.
- **`.vscode/tasks.json`**: zaktualizowano zadania VS Code pod `make fw`, `make sim`, `gtkwave` (`build/sim/tb_top.vcd`) i `make clean`.
- **`.gitignore`**: dodano wykluczenia dla `impl/`, `build/`, `*.gprj.user` i plików tymczasowych.

### Weryfikacja
- `make all` zakończone sukcesem:
  - Kompilacja firmware: `text=100 B` (`build/fw/firmware.hex`).
  - Symulacja `iverilog` + `vvp`: `OK: symulacja zakonczona pomyslnie, led = 111111, mem_addr = 0x00000018`.
