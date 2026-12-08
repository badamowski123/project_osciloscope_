# Dziennik zmian (CHANGELOG)

Wszystkie istotne zmiany w strukturze projektu, kodzie RTL, firmware oraz narzędziach budowania.

---

## [2026-12-07 15:45] Usunięcie starszego planu i ujednolicenie mapy adresów MMIO

### Zmiany w dokumentacji i definicjach mapy pamięci
- **`docs/`**:
  - Usunięto starszy, sprzeczny dokument `docs/Plan projektu — Oscyloskop cyfrowy na FPGA Tang Nano 20K (PicoRV32).pdf` (wariant AD9280 z odwrotną mapą MMIO). Jedynym planem źródłowym jest `docs/PLAN_ARCHITEKTURY_OSCYLOSKOPU.md` (+ `.pdf`).
- **`docs/memory_map.md`**:
  - Rozszerzono i ujednolicono tabelę obszarów oraz szczegółowych rejestrów zgodnie z `docs/PLAN_ARCHITEKTURY_OSCYLOSKOPU.md` (`0x0` `prog_ram`, `0x1` `uart_gpio`: LED `0x1000_0000`, UART `0x1000_0100`, GPIO `0x1000_0200`; `0x2` `scope_regs` `0x2000_0000` + okno próbek `sample_bsram` `0x2001_0000`; `0x3` `osd_char_ram` `0x3000_0000`).
  - Wyraźnie oznaczono status (`Aktywne` vs `Planowane`) oraz dodano uwagi o obecnym rozmiarze RAM (16 KB aktywne vs 32 KB docelowe) i rozmiarze OSD dla 1280×720 (`160×45` = 7200 B).
- **`hw/rtl/include/mmap.vh` oraz `fw/include/mmap.h`**:
  - Zsynchronizowano stałe adresowe (oraz makra rejestrów i masek bitowych w `fw/include/mmap.h`) z `docs/memory_map.md`.
  - Zachowano `RAM_SIZE = 16 KB` (`0x0000_4000`) oraz `MMIO_LED_ADDR = 0x1000_0000`, aby definicje były w 100% zgodne z obecnym `hw/rtl/top.v` i `fw/linker/sections.lds`.

### Weryfikacja
- `make lint`: brak błędów i brak nowych ostrzeżeń (wyłącznie znane `@*` w `hw/rtl/cpu/picorv32.v`).
- `make clean && make all`: kompilacja firmware (`text=144 B, data=0 B, bss=0 B`) oraz symulacja `iverilog` + `vvp` zakończone sukcesem (`OK: symulacja zakonczona pomyslnie, led = 111111, mem_addr = 0x00000044, pll_lock = 1`).

---

## [2026-12-06 14:50] Integracja `top.v` z `top_hdmi`, ujednolicenie nazw i ergonomia budowania

### Zmiany w RTL, ograniczeniach i symulacji
- **`hw/rtl/top.v`**:
  - Ujednolicono nazwę głównego zegara wejściowego z `clk` na `clk_27m` oraz nazwę instancji procesora na `u_cpu` (`picorv32`), dopinając nieużywane wejścia `pcpi_*` i `irq` do `0`.
  - Dodano porty wyjścia HDMI (`tmds_clk_p/n`, `tmds_d_p/n`) i podpięto moduł `top_hdmi` jako instancję `u_hdmi`, dzięki czemu `top` jest jedynym modułem nadrzędnym projektu.
- **`hw/constraints/tangnano20k.cst` oraz `hw/constraints/tangnano20k.sdc`**:
  - Usunięto przestarzałe zakomentowane wpisy dla `clk` oraz odkomentowano piny `btn_rst` i `led[0..5]`.
  - Zaktualizowano ścieżki zegarów generowanych w pliku `.sdc` pod hierarchię `u_hdmi/clk_serial` i `u_hdmi/clk_pixel`.
- **`hw/sim/gowin_sim_stubs.v`, `hw/sim/files.f`, `hw/sim/tb_top.v`**:
  - Dodano modele symulacyjne prymitywów Gowin (`rPLL`, `CLKDIV`, `OSER10`, `ELVDS_OBUF`) dla `iverilog` oraz zaktualizowano `tb_top.v` o zegar `clk_27m`, porty TMDS i kontrolę `u_hdmi.pll_lock`.

### Zmiany w narzędziach budowania i VS Code
- **`scripts/bin2hex.py` oraz `fw/Makefile`**:
  - Dodano opcjonalny parametr `--words N` (oraz zmienną `HEX_WORDS ?= 0` w `fw/Makefile`) dopełniający plik `.hex` zerami i kontrolujący limit rozmiaru.
- **`Makefile`**:
  - Dodano cel `make lint` (`iverilog -g2012 -Wall -Wno-timescale -I hw/rtl -t null`).
  - Rozszerzono cel `make sim` o generowanie `build/sim/firmware.hex` z paddingiem (`--words 4096`), co eliminuje ostrzeżenie `$readmemh` o braku słów w symulacji przy zachowaniu domyślnego `build/fw/firmware.hex` bez wymuszonego paddingu.
- **`.vscode/tasks.json`**:
  - Dodano zadanie `RTL: Sprawdź składnię (make lint)` oraz powiązano zadanie `Symulacja: Otwórz w Surfer (VS Code)` przez `dependsOn` z zadaniem `make sim`.

### Weryfikacja
- `make lint`: brak błędów oraz brak ostrzeżeń w plikach projektu (poza znanymi ostrzeżeniami `@*` w zewnętrznym `hw/rtl/cpu/picorv32.v`).
- `make clean && make all`: kompilacja firmware (`text=144 B`) oraz symulacja `iverilog` + `vvp` bez ostrzeżeń `$readmemh` (`OK: symulacja zakonczona pomyslnie, led = 111111, mem_addr = 0x00000044, pll_lock = 1`).

---

## [2026-12-06 14:15] Uporządkowanie startupu C, skryptu linkera i `fw/Makefile`

### Zmiany w plikach firmware
- **`fw/startup/start.S`**:
  - Dodano inicjalizację wskaźnika globalnego `gp` (`__global_pointer$`) w bloku `.option push` / `.option norelax` / `.option pop`.
  - Zastąpiono zahardkodowany adres stosu (`0x4000`) symbolem `_estack` wyliczanym w skrypcie linkera.
  - Dodano pętlę zerującą obszar `.bss` od `_sbss` do `_ebss` (z bezpiecznym pominięciem, gdy sekcja `.bss` jest pusta).
  - Dodano zerowanie rejestrów argumentów `a0`, `a1` przed wywołaniem `main()` oraz atrybuty ELF `.type` / `.size` dla `_start`.
- **`fw/linker/sections.lds`**:
  - Dodano symbole `_estack` (koniec `RAM` wyrównany w dół do 16 bajtów pod ABI `ilp32`), `_min_stack_size = 1K`, `_sdata`, `_edata`, `_ssdata`, `_sbss`, `_ebss`, `_end` oraz `PROVIDE(__global_pointer$ = _ssdata + 0x800)`.
  - Dodano wyrównanie `ALIGN(4)` dla sekcji, wydzielono sekcję `.sdata` grupującą `.srodata*` i `.sdata*` bezpośrednio przed `.sbss*` w zasięgu `gp`, rozszerzono `.bss (NOLOAD)` o `*(.sbss*)` i `*(COMMON)` oraz odrzucono zbędne sekcje (`.eh_frame*`, `.comment*`, `.note*`).
  - Dodano asercję `ASSERT((_end + _min_stack_size) <= _estack, ...)` chroniącą przed przepełnieniem pamięci RAM (16 KB BSRAM).
- **`fw/Makefile`**:
  - Rozdzielono kompilację na pliki obiektowe w `build/fw/obj/` oraz dodano flagi `-MMD -MP` (`-include $(DEPS)`), dzięki czemu zmiany w dowolnym nagłówku w `fw/include/` automatycznie wyzwalają rekompilację.
  - Dodano `-ffunction-sections -fdata-sections`, aby flaga linkera `-Wl,--gc-sections` usuwała nieużywane funkcje i dane, a także `-lgcc`, generowanie mapy pamięci `build/fw/firmware.map` oraz `-Wl,--no-warn-rwx-segments`.

### Weryfikacja
- `make clean && make all` oraz `make -C fw disasm` zakończone sukcesem:
  - Kompilacja firmware (`rv32im`): `text=144 B, data=0 B, bss=0 B` (`build/fw/firmware.elf`, `build/fw/firmware.hex`, `build/fw/firmware.map`, `build/fw/firmware.dis`).
  - Symulacja `iverilog` + `vvp`: `OK: symulacja zakonczona pomyslnie, led = 111111, mem_addr = 0x00000044`.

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
