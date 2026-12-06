# Plan Projektu: Oscyloskop FPGA (Tang Nano 20K + PicoRV32IM + ADS8681 + HDMI)

## Wybrana konfiguracja bazowa
- **Płytka FPGA**: Sipeed Tang Nano 20K (Gowin GW2AR-18, 20 736 LUT4, 46 bloków BSRAM)
- **Softcore CPU**: PicoRV32IM (32-bit RISC-V z mnożeniem/dzieleniem sprzętowym)
- **Moduł ADC**: TI ADS8681 (16-bit, do 1 MSPS, zasilanie 5 V, logika SPI 3.3 V)
- **Aktywny zakres wejściowy**: ±12.288 V
- **Docelowe próbkowanie**: 1000 kSPS (praktyczne pasmo ~100 kHz)
- **Wyjście wideo**: HDMI 640x480@60Hz (renderowanie w locie z BSRAM, bez SDRAM)
- **Postęp wdrożenia**: 0/6 etapów (0%)

## Podział na 3 warstwy
1. **Warstwa sprzętowa FPGA (Verilog)**: ADS8681 SPI Master FSM, sprzętowy wyzwalacz z histerezą, Dual-Port BSRAM, magistrala MMIO.
2. **Sterownik procesora (PicoRV32IM / C)**: konfiguracja rejestrów ADS8681 (`0x14`), obliczenia `Vpp`/`Vmin`/`Vmax`/`Freq` w arytmetyce stałoprzecinkowej, obsługa przycisków/UART.
3. **Interfejs graficzny (HDMI)**: generator synchronizacji TMDS + `OSER10`, rysowanie ciągłej linii wykresu z BSRAM, nakładka znakowa OSD.

## Harmonogram etapów

### [ ] Etap 01: Środowisko Gowin, zegary PLL i pasy testowe HDMI (640×480)
- **Warstwa**: Interfejs graficzny (HDMI / OSD)
- **Szacowany czas**: 1–2 wieczory
- **Cel**: Uruchomić toolchain (Gowin EDA lub otwarty Yosys + nextpnr-himbaechel), wygenerować stabilny zegar pikseli i serializacji TMDS z rPLL oraz wyświetlić kolorowe pasy i siatkę oscyloskopu na monitorze HDMI.
- **Zadania**:
  - Konfiguracja rPLL z kwarcu 27 MHz → 125.875 MHz (serial TMDS) + CLKDIV /5 → 25.175 MHz (piksele VGA 640×480@60Hz).
  - Generator synchronizacji poziomej/pionowej (`hsync`, `vsync`, `de`, `pix_x`, `pix_y`).
  - Enkoder TMDS 8b/10b + serializator Gowin `OSER10` + bufory różnicowe `ELVDS_OBUF`.
  - Siatka oscyloskopu 10×8 działek (graticule) rysowana czystą logiką kombinacyjną.
- **Test weryfikacyjny**: Monitor wykrywa sygnał 640×480@60Hz bez migotania, a na ekranie widać ostrą ciemną planszę z równą siatką działek.
- **Uwaga dla początkującego**: Start od razu od 1280×720@60Hz (371.25 MHz serial) przed sprawdzeniem podstawowego toru TMDS. Zacznij od 640×480 — przejście na 720p w Etapie 6 to tylko zmiana parametrów PLL i liczników.

### [ ] Etap 02: Sprzętowy kontroler SPI dla ADS8681 i test z napięciem stałym
- **Warstwa**: Warstwa sprzętowa FPGA (Verilog)
- **Szacowany czas**: 2–3 wieczory
- **Cel**: Zbudować deterministyczną maszynę stanów (FSM) odczytującą 16-bitowe próbki z modułu ADS8681 przez SDO0 i zweryfikować odczyt zera (~32768 dla ±12.288 V) oraz baterii 1.5 V / 3.3 V.
- **Zadania**:
  - Podłączenie pinów P6 modułu ADS8681 (5V, GND, CS, SCLK, SDI, SDO0, RVS, RST) do Banku 3.3 V Tang Nano 20K.
  - FSM generujący impuls CONVST/CS, oczekujący na zbocze narastające RVS (z synchronizatorem 2-FF) i taktujący 16 bitów z SDO0.
  - Obsługa jednorazowej ramki 32-bitowej `WRITE_HWORD` do zapisu rejestru `RANGE_SEL_REG (0x14)`.
  - Prosty nadajnik UART lub diody LED na Tang Nano 20K do podglądu surowego kodu HEX z ADC.
- **Test weryfikacyjny**: Zwarty pin VIN do GND w domyślnym zakresie ±12.288 V zwraca stabilny kod w okolicy `0x8000` (32768 ± kilka LSB — dokładnie jak na zdjęciu testowym modułu: `AD: 32766`).
- **Uwaga dla początkującego**: Brak synchronizacji wejścia `RVS` i `SDO0` z zegarem FPGA lub zła faza zegara SPI (CPOL/CPHA). ADS8681 domyślnie używa SPI Mode 0 (próbkowanie na zboczu narastającym SCLK).

### [ ] Etap 03: Wyzwalacz sprzętowy (Trigger), decymacja i bufor Dual-Port BSRAM
- **Warstwa**: Warstwa sprzętowa FPGA (Verilog)
- **Szacowany czas**: 2 wieczory
- **Cel**: Zatrzymać „pływający” sygnał poprzez sprzętowy wyzwalacz zboczowy oraz zbuforować 2048 próbek w dwuportowej pamięci BSRAM z podglądem na żywo przez HDMI.
- **Zadania**:
  - Licznik decymacji (podstawa czasu: co 1., 2., 5., 10., 50. próbka trafia do pamięci).
  - Komparator wyzwalacza z histerezą (np. ±32 LSB), aby szum nie wyzwalał fałszywych ramek.
  - Dual-Port BSRAM (`2048 × 16 bit`): Port A zapisywany w domenie `clk_sys`, Port B czytany przez generator HDMI w domenie `clk_pix`.
  - Podwójne buforowanie (ping-pong) lub zamrożenie zapisu na czas ramki, żeby uniknąć efektu „rozrywania” (tearing) wykresu.
- **Test weryfikacyjny**: Podłączenie sygnału prostokątnego 1 kHz (np. wyjście testowe z samego FPGA przez dzielnik!) daje nieruchomy, ostry przebieg na ekranie HDMI.
- **Uwaga dla początkującego**: Brak interpolacji pionowej między próbką `x-1` a `x` podczas rysowania na HDMI — strome zbocza znikają i widać tylko górny oraz dolny poziom jako kropki.

### [ ] Etap 04: Uruchomienie softcore PicoRV32IM, pamięci programu i UART
- **Warstwa**: Sterownik procesora (PicoRV32IM / C)
- **Szacowany czas**: 2–3 wieczory
- **Cel**: Zintegrować rdzeń `picorv32` (z włączonym RV32IM) jako prosty SoC z 32 KB BSRAM (program C), konsolą UART po USB-C i dekoderem adresów MMIO.
- **Zadania**:
  - Instancja `picorv32` z `ENABLE_MUL=1`, `ENABLE_DIV=1` oraz prostym dekoderem adresów (RAM `0x0000_0000`, UART `0x1000_0000`, Scope `0x2000_0000`, OSD `0x3000_0000`).
  - Toolchain `riscv64-unknown-elf-gcc` + skrypt linkera (`linker.ld`) + konwersja `.bin` na plik `.hex` (`$readmemh`) inicjalizujący BSRAM.
  - Minimalny program `main.c` wypisujący baner powitalny po UART i reagujący na przyciski na płytce Tang Nano 20K.
- **Test weryfikacyjny**: Po wgraniu bitstreamu terminal szeregowy (115200 bps) wypisuje „NanoScope 20K Ready”, a naciśnięcie przycisku S1 zmienia stan diod LED z poziomu kodu w C.
- **Uwaga dla początkującego**: Przekroczenie rozmiaru BSRAM przez użycie `printf` z pełnej biblioteki `newlib` lub operacji `float`. Używaj lekkiego własnego `uart_puts`/`print_int` oraz arytmetyki stałoprzecinkowej (mV zamiast V w float).

### [ ] Etap 05: Sterownik oscyloskopu w C: zakresy ADS8681, pomiary Vpp/Freq i sterowanie
- **Warstwa**: Sterownik procesora (PicoRV32IM / C)
- **Szacowany czas**: 2–3 wieczory
- **Cel**: Połączyć PicoRV32IM z rejestrami sprzętowymi FPGA, aby z poziomu C przełączać zakresy ADS8681, zmieniać podstawę czasu/wyzwalacz i obliczać parametry mierzonego sygnału.
- **Zadania**:
  - Funkcja `ads8681_set_range(uint8_t reg_code)` wysyłająca komendę `0xD01400xx` przez rejestr FIFO/CMD kontrolera SPI.
  - Odczyt zamrożonego bufora próbek spod `0x2001_0000` i obliczenie `Vmin`, `Vmax`, `Vpp`, `Vavg` (w miliwoltach) oraz szacowanej częstotliwości (zliczenie zboczy przejścia przez środek).
  - Obsługa wejścia użytkownika: przyciski S1/S2 na płytce, komendy przez UART lub zewnętrzny enkoder obrotowy (np. zmiana V/div, µs/div, RUN/HOLD).
- **Test weryfikacyjny**: Wysłanie polecenia przez UART (lub kliknięcie przycisku) zmienia zakres ADS8681 z ±12.288 V na ±2.56 V — wykres skaluje się 4.8×, a odczyt `Vpp` w mV pozostaje poprawny.
- **Uwaga dla początkującego**: Mieszanie jednostek bez uwzględnienia offsetu bipolarnego (kod `32768` = `0 mV`). Dla zakresu unipolarnego `0 mV` to kod `0`, a dla bipolarnego to `32768`.

### [ ] Etap 06: Nakładka tekstowa OSD na HDMI, kursory i opcjonalny upgrade do 720p
- **Warstwa**: Interfejs graficzny (HDMI / OSD)
- **Szacowany czas**: 2–3 wieczory
- **Cel**: Dodać sprzętowy generator znaków 8×16 (font ROM + bufor znaków pisany przez PicoRV32IM), znacznik poziomu wyzwalacza na osi Y oraz finalny interfejs przypominający prawdziwy przyrząd laboratoryjny.
- **Zadania**:
  - Pamięć znaków `OSD_TEXT_RAM` (np. 80×30 znaków ASCII w 2 blokach BSRAM) + `FONT_ROM` (8×16 px w 1 bloku BSRAM).
  - Kompozytor warstw HDMI z priorytetem: `OSD Text > Trigger Marker > Waveform Trace > Graticule Grid > Background`.
  - Odświeżanie HUD przez PicoRV32IM ok. 10–15 razy/s: pasek górny (zakres, podstawa czasu, RUN/HOLD) i dolny (`Vpp`, `Vmax`, `Vmin`, `Freq`).
  - Opcjonalne podniesienie rozdzielczości do 1280×720@60Hz (zegar 74.25 MHz / 371.25 MHz) dla większej ostrości siatki i tekstu.
- **Test weryfikacyjny**: Na monitorze HDMI wyświetla się kompletny interfejs oscyloskopu z żywym przebiegiem, poziomą linią wyzwalacza i czytelnymi pomiarami aktualizowanymi na bieżąco.
- **Uwaga dla początkującego**: Zbyt częste nadpisywanie całej pamięci OSD z CPU w ciasnej pętli bez czekania na ramkę — powoduje migotanie liczb. Aktualizuj wartości pomiarowe co 100 ms (10 Hz), aby cyfry były czytelne dla oka.

---

# NanoScope 20K — Szczegółowa Specyfikacja Architektury i Implementacji Oscyloskopu FPGA

**Platforma docelowa:** Sipeed Tang Nano 20K (Gowin GW2AR-18QN88) + Softcore PicoRV32IM (RISC-V) + Moduł ADC TI ADS8681 (16-bit, 1 MSPS) + Wyjście HDMI (TMDS)

Ten dokument opisuje krok po kroku pełny przepływ danych w oscyloskopie, podział odpowiedzialności między logiką sprzętową FPGA a procesorem RISC-V, strukturę wewnętrzną każdego modułu, mapę rejestrów MMIO, rozwiązanie dostępu trzech podsystemów do dwuportowej pamięci BSRAM oraz konkretne wzorce implementacyjne w Verilogu i języku C.

---

## 1. Filozofia projektu i ogólny przepływ danych

### Dlaczego ta architektura jest sensowna i działa bez wąskich gardeł?
Najczęstszy błąd początkujących to próba „zmuszenia” procesora softcore do odczytywania próbek ADC i rysowania pikseli na ekranie. Na Tang Nano 20K (50 MHz) jest to fizycznie niemożliwe:
- Przy **1 MSPS** nowa próbka z ADS8681 pojawia się co **1 µs** (tylko 50 taktów zegara CPU — stanowczo za mało na obsługę przerwania i bit-banging SPI w C).
- Wyjście **HDMI 640×480@60Hz** wymaga **25,175 mln pikseli/s**, a **720p@60Hz** aż **74,25 mln pikseli/s** — procesor nigdy nie nadążyłby z wypełnianiem bufora ramki.
- Z kolei implementacja menu, formatowania liczb (`Vpp = 4.82 V`), obsługi enkodera/UART i arytmetyki pomiarowej w czystym Verilogu byłaby bardzo czasochłonna i podatna na błędy.

Rozwiązaniem jest klasyczny podział z profesjonalnych oscyloskopów cyfrowych (DSO):
1. **Szybki tor danych (Data Path — 100% sprzętowy Verilog):** `ADS8681 → SPI Master → Decymator → Trigger → Dual-Port BSRAM → Generator HDMI`. Działa z dokładnością do 1 taktu zegara, z zerowym narzutem procesora i bez zewnętrznego SDRAM-u.
2. **Tor sterowania i obliczeń (Control Path — PicoRV32IM w języku C):** działa spokojnie w tle (10–20 razy na sekundę), steruje rejestrami FPGA przez magistralę **MMIO**, przelicza zamrożone próbki na miliwolty/herce i wpisuje tekst ASCII do małej pamięci OSD.

### Schemat blokowy przepływu danych i domen zegarowych

```text
  [Sygnał analogowy]
    SMA (P5) / KF128 (P2)
    + filtr RC (1 kΩ + 470 pF C0G, fc ≈ 338 kHz)
           │
           ▼
  ┌───────────────────────────┐
  │   Moduł ADC TI ADS8681    │  Zasilanie: 5.0 V (LDO na P4, ~15 mA)
  │  16-bit SAR · max 1 MSPS  │  Logika SPI: 3.3 V (pokładowy LDO U1)
  │  Wejście ≥1 MΩ, ±20 V max │  VREF: wewnętrzne 4.096 V
  └─────────────┬─────────────┘
                │ P6 (CS, SCLK, SDI, SDO0, RVS, RST) — 3.3 V, przewody <10 cm
                ▼
  ╔═══════════════════════════════════════════════════════════════════════════╗
  ║                    TANG NANO 20K (Gowin GW2AR-18)                         ║
  ║                                                                           ║
  ║  ┌─────────────────── DOMENA clk_sys (50 MHz, rPLL #2) ────────────────┐  ║
  ║  │                                                                     │  ║
  ║  │  [1. ads8681_spi_master]  ──(sample[15:0], valid)──► [2. Decymator] │  ║
  ║  │          ▲                                                │         │  ║
  ║  │          │ (32-bit komenda SPI z CPU: np. 0xD0140000)     ▼         │  ║
  ║  │          │                                        [3. Trigger FSM]  │  ║
  ║  │          │                                          (pre-trigger,   │  ║
  ║  │          │                                           histereza)     │  ║
  ║  │          │                                                │         │  ║
  ║  │          │                                    Zapis Port A│         │  ║
  ║  │          │                                                ▼         │  ║
  ║  │  ┌───────┴────────────┐    Odczyt Port A        ┌────────────────┐  │  ║
  ║  │  │  Dekoder MMIO      │◄───────────────────────►│ Dual-Port      │  │  ║
  ║  │  │  (0x0..0x3)        │                         │ BSRAM          │  │  ║
  ║  │  └───────▲────────────┘                         │ (Bank 0 / 1    │  │  ║
  ║  │          │                                      │  Ping-Pong     │  │  ║
  ║  │          ▼                                      │  2×2048×16 bit)│  │  ║
  ║  │  [PicoRV32IM CPU] ◄──► [32 KB BSRAM Prog/RAM]   └───────┬────────┘  │  ║
  ║  │   + UART (USB-C)                                        │           │  ║
  ║  │   + Przyciski/Enkoder ──(zapis ASCII)──► [OSD BSRAM]    │           │  ║
  ║  └─────────────────────────────────────────────┬───────────┼───────────┘  ║
  ║                                                │ (CDC)     │ Port B (CDC) ║
  ║  ┌─────────── DOMENA clk_pix (25.175 / 74.25 MHz, rPLL #1) ▼───────────┐  ║
  ║  │                                             │                       │  ║
  ║  │  [Timing HDMI] ──► [Kompozytor w locie: Tło + Siatka + Wykres +     │  ║
  ║  │  (x,y,hs,vs,de)     Linia Triggera + Tekst OSD z FONT_ROM]          │  ║
  ║  │                                  │ (24-bit RGB)                     │  ║
  ║  │                                  ▼                                  │  ║
  ║  │              [TMDS 8b/10b + Gowin OSER10 (clk_tmds_5x)]             │  ║
  ║  └──────────────────────────────────┼──────────────────────────────────┘  ║
  ╚═════════════════════════════════════╪═════════════════════════════════════╝
                                        ▼
                                 [Złącze HDMI] → Monitor 60 Hz
```

### Plan zegarów (wykorzystanie obu wbudowanych układów `rPLL`)
Układ GW2AR-18 ma kwarc wejściowy **27 MHz** oraz dokładnie **2 sprzętowe pętle rPLL**:
- **rPLL #1 (Tor wideo HDMI):**
  - *Tryb startowy 640×480@60Hz:* `27 MHz → rPLL → 125.875 MHz` (`clk_tmds_5x`, dla serializera `OSER10` DDR = 251.75 Mb/s) → dzielnik `CLKDIV /5` → **`25.175 MHz` (`clk_pix`)**.
  - *Tryb docelowy 1280×720@60Hz:* `27 MHz → rPLL → 371.25 MHz` (`clk_tmds_5x`) → dzielnik `CLKDIV /5` → **`74.25 MHz` (`clk_pix`)**.
- **rPLL #2 (Tor systemowy — ADC + Trigger + PicoRV32IM):**
  - `27 MHz → rPLL → 50.0 MHz` (lub `48.0 MHz` / `54.0 MHz` dla idealnego dzielnika z kwarcu 27 MHz; np. **54 MHz** daje równe dzielenie 2× z 27 MHz i zerowy błąd pętli!). Dla uproszczenia obliczeń w przykładach poniżej przyjmujemy `clk_sys = 50 MHz` (okres `T = 20 ns`).

---

## 2. Tor analogowy i moduł TI ADS8681 (warstwa zewnętrzna)

### Co robi i po co istnieje
Moduł ADS8681 przejmuje najtrudniejszą część oscyloskopu dla początkującego — analogowy front-end (AFE). Zamiast projektować własny wzmacniacz operacyjny z zasilaniem symetrycznym ±15 V, przekaźnikami i przesunięciem poziomu DC, dostajesz scalony układ z:
- impedancją wejściową **≥1 MΩ**,
- wbudowaną ochroną przepięciową do **±20 V**,
- wbudowanym precyzyjnym źródłem odniesienia **4,096 V**,
- programowalnym tłumikiem/wzmacniaczem dla **9 zakresów napięć** przy **pojedynczym zasilaniu 5 V**.

### Jak działa fizycznie i logicznie
1. **Zasilanie:** moduł pobiera statycznie ok. **33 mW** (~15 mA łącznie z pokładowym stabilizatorem 3,3 V `U1` i diodą LED). Zasilaj go **wyłącznie przez jedno miejsce**:
   - *Zalecane:* osobny niskoszumny stabilizator LDO 5,0 V (np. LP5907 / LT1763 / AMS1117-5.0 zasilany z baterii 9 V lub zasilacza izolowanego 7–9 V) podłączony do zielonego złącza śrubowego **P4**. Pin **P6-1 (5V)** zostaje wtedy **niepodłączony**.
   - *Wariant z jednego kabla USB-C:* szyna 5 V z Tang Nano 20K przepuszczona przez filtr Pi (koralik ferrytowy 600 Ω @ 100 MHz + kondensator 10 µF + 100 nF X7R przy module) podana na **P6-1** (wtedy **P4** zostaje puste).
2. **Masa i bezpieczeństwo:** połącz **P6-3 (GND)** z pinem **GND** na Tang Nano 20K najkrótszym możliwym przewodem (<10 cm). Pamiętaj, że USB-C (PC) i HDMI (monitor) łączą masę układu z uziemieniem ochronnym PE — **nie wolno podłączać sondy do sieci 230 V ani nieizolowanych przetwornic sieciowych**.
3. **Filtr antyaliasingowy RC:** tuż przed wejściem SMA/KF128 warto dodać rezystor **1 kΩ (1%)** szeregowo i kondensator **470 pF (C0G/NP0)** do masy (`fc ≈ 338 kHz`). Tłumi to zakłócenia powyżej limitu Nyquista (500 kHz), a przy wejściu ≥1 MΩ daje spadek DC zaledwie 0,1%.
4. **Kodowanie danych 16-bitowych:**
   - **Zakresy bipolarne** (`REG = 0..4`: ±12,288 V, ±10,24 V, ±6,144 V, ±5,12 V, ±2,56 V) używają kodu **Offset Binary**:
     - `-FS` → `0x0000` (`0`)
     - `0 V` → `0x8000` (`32768`) — dokładnie tak jak na teście modułu (`0 mV → AD: 32766`)
     - `+FS - 1 LSB` → `0xFFFF` (`65535`)
   - **Zakresy unipolarne** (`REG = 8..11`: 0..12,288 V, 0..10,24 V, 0..6,144 V, 0..5,12 V) używają kodu **Straight Binary**:
     - `0 V` → `0x0000` (`0`)
     - `+FS - 1 LSB` → `0xFFFF` (`65535`)
5. **Rejestr konfiguracji zakresu `RANGE_SEL_REG` (adres `0x14`):**
   - Ramka 32-bitowa SPI `WRITE_HWORD` ma format: `[Opcode 8b = 0xD0] [Addr 8b = 0x14] [Data 16b = 0x00xx]`.
   - Bity `[3:0]` wybierają zakres (np. `0x0` = ±12,288 V, `0x4` = ±2,56 V, `0xB` = 0..5,12 V).
   - Bit `[6]` (`INTREF_DIS`) = `0` dla wewnętrznego `4,096 V` (złącze `P1` pozostaje puste).
   - Przykładowe gotowe słowa HEX: `0xD0140000` (±12,288 V), `0xD0140003` (±5,12 V), `0xD0140004` (±2,56 V), `0xD014000B` (0..5,12 V).

---

## 3. Moduł `ads8681_spi_master` (FPGA, domena `clk_sys`)

### Co robi i po co istnieje
Ten moduł jest **deterministycznym sercem akwizycji**. Generuje dokładnie równe odstępy czasowe między próbkami (brak jittera czasowego), obsługuje fizyczny protokół SPI (tryb **Mode 0: CPOL=0, CPHA=0**) układu ADS8681 oraz potrafi bezkolizyjnie wstrzyknąć 32-bitową ramkę konfiguracyjną zleconą przez PicoRV32IM.

### Struktura i porty (Verilog)
```verilog
module ads8681_spi_master (
    input  wire        clk_sys,        // 50 MHz (rPLL #2)
    input  wire        rst_n,

    // Sterowanie z rejestrów MMIO (PicoRV32IM)
    input  wire [15:0] sample_period,  // co ile taktów clk_sys startować konwersję (np. 100 = 500 kSPS)
    input  wire        cfg_req,        // impuls z CPU: wyślij nową ramkę 32-bit na SDI
    input  wire [31:0] cfg_word,       // np. 32'hD014_0004
    output reg         cfg_busy,       // 1 = konfiguracja w toku

    // Strumień próbek do Decymatora / Triggera
    output reg  [15:0] sample_data,    // odebrana próbka 16-bit
    output reg         sample_valid,   // impuls trwający dokładnie 1 takt clk_sys

    // Fizyczne piny P6 modułu ADS8681 (Bank 1, 3.3 V)
    output reg         spi_cs_n,       // P6-11 (CS / CONVST)
    output reg         spi_sclk,       // P6-12 (SCLK + rezystor szeregowy 33 Ω)
    output reg         spi_sdi,        // P6-14 (SDI / MOSI)
    input  wire        spi_sdo0,       // P6-9  (SDO0 / MISO)
    input  wire        adc_rvs,        // P6-7  (RVS — gotowość danych)
    output wire        adc_rst_n       // P6-13 (RST)
);
```

### Jak działa krok po kroku (maszyna stanów FSM)
1. **Synchronizacja wejść zewnętrznych (obowiązkowa!):**
   - Sygnał `adc_rvs` jest asynchroniczny względem `clk_sys` — musi przejść przez **2 przerzutniki D** (`rvs_ff1 <= adc_rvs; rvs_ff2 <= rvs_ff1;`), żeby wyeliminować metastabilność.
2. **Licznik okresu próbkowania (`period_cnt`):**
   - Zlicza od `0` do `sample_period - 1`. Przy `clk_sys = 50 MHz`:
     - `sample_period = 200` → dokładnie **250 kSPS** (bezpieczny start na krótkich kabelkach).
     - `sample_period = 100` → dokładnie **500 kSPS**.
     - `sample_period = 50` → maksymalne **1 MSPS**.
3. **Stany maszyny FSM:**
   - **`S_IDLE`:** czeka na przepełnienie `period_cnt`. Gdy `cfg_req` było zgłoszone, zatrzaskuje `cfg_pending <= 1` i `tx_shift <= cfg_word` (ramka 32-bit); w przeciwnym razie przygotowuje szybki tryb 16-bit (`tx_shift <= 32'h0000_0000` — komenda `NOP`).
   - **`S_CONVST`:** podnosi `spi_cs_n <= 1'b1` (zbocze narastające wyzwala konwersję SAR w ADS8681) i zeruje licznik oczekiwania `conv_cnt`.
   - **`S_WAIT_CONV`:** utrzymuje `spi_cs_n = 1` przez czas konwersji (max **665 ns** = 34 takty przy 50 MHz). Kończy oczekiwanie, gdy `conv_cnt >= 36` **oraz** `rvs_ff2 == 1'b1` (podwójne zabezpieczenie przed fałszywym wyjściem).
   - **`S_SHIFT`:** opuszcza `spi_cs_n <= 1'b0`. Generuje zegar `spi_sclk` (np. podzielony z `clk_sys` na `12,5 MHz` lub `25 MHz` przez licznik `sclk_div`):
     - na zboczu **opadającym** `spi_sclk` wystawia kolejny bit MSB z `tx_shift` na `spi_sdi`,
     - na zboczu **narastającym** `spi_sclk` wsuwa bit z `spi_sdo0` do `rx_shift <= {rx_shift[14:0], spi_sdo0}`.
     - Zlicza **16 bitów** podczas zwykłego próbkowania albo **32 bity**, gdy `cfg_pending == 1` (zmiana zakresu).
   - **`S_DONE`:** podnosi `spi_cs_n <= 1'b1` (zakończenie ramki), przepisuje `sample_data <= rx_shift`, wystawia `sample_valid <= 1'b1` na dokładnie **1 takt zegara** (jeśli to była ramka konfiguracyjna, można pominąć `sample_valid` i wyzerować `cfg_busy <= 0`), po czym wraca do `S_IDLE`.

### Krytyczna uwaga implementacyjna (budżet czasu 1 MSPS)
- Konwersja zabiera do `665 ns`. Z okresu `1000 ns` (1 MSPS) zostaje tylko **`~335 ns`** na przesłanie 16 bitów.
- Na 16 taktów `SCLK` w `335 ns` potrzeba zegara **~50 MHz**, a przy 50 MHz na długich przewodach Dupont pojawią się odbicia i fałszywe zbocza.
- **Praktyczna rekomendacja:** na start ustaw **`SCLK = 12,5 MHz` lub `25 MHz`** i próbkowanie **`250–500 kSPS`** (okres `2000–4000 ns`, ogromny zapas czasu i zerowe błędy bitowe), wstaw rezystor **33 Ω** szeregowo przy pinie `SCLK` FPGA, a do pełnego `1 MSPS` dojdź później, skracając połączenia (<6 cm) lub dodając drugą linię danych `SDO1` (P6-10).

---

## 4. Moduł `sample_decimator` (FPGA, domena `clk_sys`)

### Co robi i po co istnieje
Bufor mieści stałą liczbę próbek (np. `2048`). Przy 500 kSPS cały bufor reprezentuje `4,096 ms` czasu. Jeśli mierzysz wolny sygnał **50 Hz** (okres `20 ms`), na ekranie zobaczyłbyś zaledwie 1/5 okresu! Decymator pozwala spowolnić zapis do bufora (ustawiać podstawę czasu od `µs/div` aż po `100 ms/div`), nie zmieniając fizycznego taktowania SPI.

### Jak działa i jak wygląda struktura
- Wejście: `sample_data[15:0]`, `sample_valid`, parametr `decim_div[15:0]` z rejestru MMIO CPU (`0` = bez decymacji, `1` = co 2. próbka, `9` = co 10., `999` = co 1000.).
- Wyjście: `decim_data[15:0]`, `decim_valid`.
- **Wariant podstawowy (wystarczający na start):** licznik zwiększa się przy każdym `sample_valid`; gdy osiągnie `decim_div`, zeruje się i przepuszcza bieżącą próbkę dalej z impulsem `decim_valid = 1`.
- **Wariant rozszerzony (uśrednianie / Boxcar lub Peak-Detect):**
  - *Uśrednianie (Hi-Res):* sumuje `2^k` kolejnych próbek i dzieli przez przesunięcie bitowe `>> k` — przy wolnych sygnałach drastycznie zmniejsza szum!
  - *Peak-Detect:* w oknie decymacji zapamiętuje `min` i `max` i wypisuje je naprzemiennie, dzięki czemu na wolnej podstawie czasu nie „przegapisz” krótkiej szpilki zakłócenia.

---

## 5. Moduł `scope_trigger` + kontroler bufora kołowego (FPGA, domena `clk_sys`)

### Co robi i po co istnieje
Bez wyzwalacza każda kolejna ramka zaczynałaby się w losowej fazie sygnału — wykres „skakałby” po całym ekranie. Dodatkowo chcemy widzieć nie tylko to, co stało się *po* przekroczeniu progu, ale też fragment *przed* zboczem (**pre-trigger**, np. 25% szerokości ekranu).

### Jak działa krok po kroku (bufor kołowy + histereza)
Wyobraź sobie pamięć `2048` próbek jako **pierścień** (adres `wr_ptr` 11-bitowy automatycznie zawija się z `2047` na `0`).

1. **Komparator zbocza z histerezą (odporny na szum):**
   - Dla zbocza **narastającego (`slope = 0`)** próg rozbrojenia to `trig_lo = trig_level - HYST` (np. `HYST = 32` LSB):
     - gdy `decim_data < trig_lo` → ustaw `armed <= 1`,
     - gdy `armed == 1` **oraz** `decim_data >= trig_level` → **WYZWOLENIE (`trig_hit = 1`)**!
   - Dla zbocza **opadającego (`slope = 1`)** analogicznie: uzbraja powyżej `trig_level + HYST`, wyzwala poniżej `trig_level`.
2. **Stany maszyny FSM wyzwalacza:**
   - **`T_PREFILL`:** zapisuje próbki na kolejne adresy `wr_ptr++` do aktywnego banku BSRAM, dopóki nie zbierze co najmniej `PRE_SAMPLES` (np. `512` próbek). Gwarantuje to, że historia przed zboczem jest zawsze świeża i nie zawiera śmieci z poprzedniej ramki.
   - **`T_WAIT_TRIG`:** nadal **ciągle zapisuje próbki w kółko** (`wr_ptr++`, nadpisując najstarsze), jednocześnie obserwując komparator zbocza i licznik `auto_timeout`:
     - jeśli wykryje zbocze (`trig_hit`) → zapamiętuje `trig_addr <= wr_ptr` i przechodzi do `T_POSTFILL`,
     - jeśli tryb = `AUTO` i przez np. `100 ms` nie było zbocza → wymusza wyzwolenie (żeby użytkownik zawsze widział płaską linię DC!).
   - **`T_POSTFILL`:** zapisuje dokładnie `POST_SAMPLES = 2048 - 512 = 1536` kolejnych próbek i kończy ramkę.
   - **`T_DONE`:** wylicza adres pierwszej (najstarszej chronologicznie) próbki w pierścieniu:
     ```verilog
     // Arytmetyka modulo 2048 (11-bitowa bez znaku zawija się sama!)
     frame_start_addr <= wr_ptr; // w pełnym pierścieniu 2048 kolejny indeks za ostatnim zapisem to najstarsza próbka!
     ```
     (Dla odczytu `i`-tej próbki z ramki, gdzie `i = 0..2047`, zarówno HDMI jak i PicoRV32IM liczą po prostu `real_addr = (frame_start_addr + i) & 11'h7FF` — czyli zwykłe 11-bitowe dodawanie bez żadnego dzielenia!).
   - Następnie wystawia flagę `frame_ready = 1` (lub zleca zamianę banków Ping-Pong) i w trybie `SINGLE` czeka na ręczne uzbrojenie przez CPU, a w `RUN` rozpoczyna następną ramkę.

---

## 6. Pamięć Dual-Port BSRAM i dostęp 3 systemów (ADC, RISC-V, HDMI)

### Sedno problemu
Fizyczny blok BSRAM w Gowin GW2AR-18 (`DPB` / `SDPB`) ma dokładnie **2 porty sprzętowe (Port A i Port B)**, a dostępu potrzebują **3 podsystemy**:
1. **ADC + Trigger** (zapis, domena `clk_sys`),
2. **PicoRV32IM** (odczyt do obliczeń Vpp/Freq i ewentualnego zrzutu UART, domena `clk_sys`),
3. **Generator HDMI** (ciągły odczyt 60 FPS, domena `clk_pix`).

Ponieważ **HDMI działa na zupełnie innym zegarze (`clk_pix`) i nie może czekać ani jednego taktu**, **Port B musi należeć na wyłączność do HDMI**. Konflikt dotyczy więc wyłącznie **Portu A** (`clk_sys`: ADC vs PicoRV32IM).

### Rozwiązanie A (Etap 1–3, najprostsze na start): Podział w czasie (MUX 2:1 na Porcie A)
- Jeden dwuportowy bufor `2048 × 16 bit` (tylko **2 bloki BSRAM = 4 KB**).
- **Port A (`clk_sys`):** podpięty przez prosty multiplekser 2:1 sterowany sygnałem `capturing`:
  ```verilog
  assign bram_a_addr = capturing ? trig_wr_addr : cpu_sample_addr;
  assign bram_a_we   = capturing ? trig_wr_en   : 1'b0;
  assign bram_a_din  = trig_wr_data;
  ```
- **Cykl pracy:**
  1. `capturing = 1`: ADC/Trigger zbiera 2048 próbek (~2–4 ms) i po zakończeniu ustawia `capturing = 0`, `frame_ready = 1`.
  2. `capturing = 0`: PicoRV32IM odczytuje bufor przez Port A (~0,3 ms), liczy statystyki, odświeża OSD i zapisuje `ARM = 1` w rejestrze MMIO, co ustawia `capturing = 1` dla nowej ramki.
- **Port B (`clk_pix`):** zawsze otwarty do odczytu dla HDMI.
- *Wada:* podczas ponownego `capturing = 1` HDMI może akurat rysować połowę ekranu z nowymi próbkami i połowę ze starymi (drobne „rozrywanie” — *tearing*).

### Rozwiązanie B (Etap 4–6, DOCELOWE i ZALECANE): Podwójny bufor Ping-Pong (Bank 0 + Bank 1)
Tang Nano 20K ma aż **46 bloków BSRAM (~103 KB)**. Dwa pełne dwuportowe bufory po `2048 × 16 bit` to łącznie tylko **4 bloki BSRAM (8 KB — niecałe 8% zasobów!)**.

```text
  Gdy write_bank == 0:
  ┌───────────────────────────┐      ┌───────────────────────────┐
  │     BANK 0 (4 KB DPB)     │      │     BANK 1 (4 KB DPB)     │
  │ Port A (clk_sys): ADC WR  │      │ Port A (clk_sys): CPU RD  │
  │ Port B (clk_pix): nieuż.  │      │ Port B (clk_pix): HDMI RD │
  └───────────────────────────┘      └───────────────────────────┘
         ▲ nowa ramka w tle                 ▲ stabilna, zamrożona ramka
                                              (zero rozrywania obrazu!)
```

- **Jak działa przełączanie banków bez kolizji i bez *tearingu* (CDC):**
  1. Gdy Trigger zakończy zapis w `write_bank`, ustawia flagę `swap_req_sys <= 1` i wstrzymuje nadpisywanie.
  2. Sygnał przerwy pionowej HDMI `vsync` (z domeny `clk_pix`) przechodzi przez **synchronizator 2-FF** do domeny `clk_sys` (`vsync_sys_edge`).
  3. Dokładnie na początku przerwy pionowej HDMI (`vsync_sys_edge`), gdy monitor i tak nie rysuje wykresu:
     - zamieniamy banki: `write_bank <= ~write_bank`,
     - zapamiętujemy `disp_start_addr <= frame_start_addr`,
     - sygnalizujemy CPU nową gotową ramkę (`frame_seq_id <= frame_seq_id + 1`).
  4. Przez całą następną klatkę (16,6 ms):
     - **Bank aktywny do zapisu** ma **1 użytkownika** (ADC na Porcie A).
     - **Bank wyświetlany** ma dokładnie **2 użytkowników** (PicoRV32IM na Porcie A w `clk_sys` oraz HDMI na Porcie B w `clk_pix`).
- **Rezultat:** żaden blok BSRAM nigdy nie ma więcej niż 2 użytkowników naraz, CPU może liczyć bez blokowania ADC, a wykres na HDMI jest całkowicie stabilny jak skała.

### Rozwiązanie C (Alternatywa): Time-slicing na 1 porcie z priorytetem ADC
Jeśli kiedyś brakowałoby pamięci (np. dla ogromnego bufora 32K próbek): przy `clk_sys = 50 MHz` i ADC `1 MSPS` zapis zajmuje tylko **1 takt na 50** (2% czasu). Prosty arbiter daje priorytet `trig_wr_en` i wstrzymuje procesor na 1 takt (`mem_ready = 0`), gdy odczyt CPU wypadnie dokładnie w cyklu zapisu ADC. W naszym projekcie **Rozwiązanie B (Ping-Pong)** jest jednak prostsze, szybsze i eliminuje *tearing*.

---

## 7. Generator obrazu HDMI + OSD w locie (FPGA, domena `clk_pix` + `clk_tmds_5x`)

### Co robi i po co istnieje
Generuje pełny sygnał wideo 60 Hz metodą **„racing the beam” (renderowanie w locie)** — bez bufora ramki w SDRAM. Każdy piksel `(pix_x, pix_y)` jest wyliczany na bieżąco w momencie wysyłania na monitor.

### Struktura wewnętrzna (4 podmoduły w potoku)

1. **`hdmi_timing_gen` (liczniki synchronizacji):**
   - Zlicza `pix_x` i `pix_y` oraz generuje sygnały `hsync`, `vsync` i `de` (Data Enable — obszar widoczny):
     - **640×480@60Hz** (`clk_pix = 25,175 MHz`): cała linia = `800 px`, cała klatka = `525 linii`. Obszar wykresu np. `512 × 384 px` (siatka 10×8 działek + marginesy na paski OSD).
     - **1280×720@60Hz** (`clk_pix = 74,25 MHz`): cała linia = `1650 px`, cała klatka = `750 linii`. Obszar wykresu np. `1024 × 512 px`.

2. **`waveform_renderer` (rysowanie ciągłego śladu oscyloskopu):**
   - Dla bieżącej kolumny wykresu `plot_x = pix_x - PLOT_X0` czyta z Portu B BSRAM próbkę `s_cur` spod adresu `(disp_start_addr + plot_x)` (przeskalowaną na wysokość piksela `y_cur`) oraz pamięta w rejestrze `y_prev` wysokość z kolumny `plot_x - 1`.
   - **Skalowanie 16-bitowego kodu na wysokość `y` (np. 0..511 lub 0..383):**
     - Dla wysokości `512 px` (720p): to po prostu 9 najstarszych bitów odwróconych (bo `pix_y = 0` jest u góry ekranu!): `y_cur = 9'd511 - sample[15:7]` — **zero mnożenia!**
     - Dla wysokości `384 px` (640×480): `y_cur = 383 - ((sample[15:6] * 3) >> 3)` — proste przesunięcie i dodanie.
   - **Interpolacja pionowa (klucz do ostrego prostokąta!):**
     ```verilog
     wire [9:0] y_lo = (y_cur < y_prev) ? y_cur : y_prev;
     wire [9:0] y_hi = (y_cur > y_prev) ? y_cur : y_prev;
     wire on_trace   = in_plot && (plot_y >= y_lo) && (plot_y <= y_hi);
     ```
     Dzięki temu strome zbocza rysują się jako ciągła pionowa kreska zamiast pojedynczych kropek!

3. **`osd_text_renderer` (nakładka tekstowa pisana przez RISC-V):**
   - Korzysta z dwóch małych pamięci BSRAM:
     - **`osd_char_ram`** (Dual-Port BSRAM, np. `80 × 30 = 2400 bajtów`, 2 bloki BSRAM): Port A zapisuje **PicoRV32IM** (kody ASCII), Port B czyta **HDMI**.
     - **`font_rom`** (czcionka `8 × 16 px` dla 96 znaków ASCII = `1536 bajtów`, 1 blok BSRAM).
   - **Jak to działa w 2 taktach potoku (pipeline):**
     - *Takt 1:* wyliczamy komórkę znaku `col = pix_x[10:3]` (dzielenie przez 8), `row = pix_y[9:4]` (dzielenie przez 16) i czytamy kod `ascii_char` z `osd_char_ram`.
     - *Takt 2:* czytamy 8-bitowy wiersz czcionki z `font_rom[{ascii_char, pix_y[3:0]}]` i wybieramy bit `font_row[7 - pix_x[2:0]]` → `osd_pixel`.
   - *Ważny detal:* ponieważ odczyt BSRAM + ROM wprowadza opóźnienie **2 taktów `clk_pix`**, sygnały `hsync`, `vsync`, `de` i `on_grid` muszą przejść przez 2-stopniowy rejestr opóźniający, aby wszystkie warstwy były idealnie wyrównane co do 1 piksela!

4. **Kompozytor warstw + nadajnik TMDS (`tmds_encoder` + `OSER10`):**
   - Priorytet piksela (od najwyższego):
     1. `osd_pixel` → jasny tekst (`#F8FAFC`),
     2. `trig_marker` (pozioma linia przerywana na wysokości `trig_level` + strzałka na osi) → bursztyn (`#F59E0B`),
     3. `on_trace` → cyjan (`#06B6D4`),
     4. `on_grid` (osie centralne i podziałki 10×8) → ciemny grafit (`#1E293B`),
     5. tło → ciemny granat (`#0B111E`).
   - 3 równoległe enkodery TMDS (R, G, B) zamieniają 8-bitowe kanały w 10-bitowe symbole zbalansowane DC, które 4 prymitywy Gowin `OSER10` + `ELVDS_OBUF` (3 linie danych + 1 zegar TMDS) wystawiają na fizyczne złącze HDMI płytki Tang Nano 20K.

---

## 8. Procesor Softcore `PicoRV32IM` i sterownik w języku C

### Co robi i po co istnieje
Rdzeń **PicoRV32** (Clifford Wolf — jeden otwarty plik `picorv32.v`) z włączonym rozszerzeniem **M** (`ENABLE_MUL = 1`, `ENABLE_DIV = 1`) pełni funkcję mózgu przyrządu. Nie zajmuje się czasem rzeczywistym — ma za zadanie:
- konfigurować sprzętowe rejestry FPGA (zakres ADS8681, podstawa czasu, trigger),
- czytać zamrożone ramki i wyliczać parametry pomiarowe bez użycia ciężkich typów `float`,
- formatować napisy HUD do `osd_char_ram`,
- obsługiwać interfejs użytkownika (przyciski na Tang Nano 20K, enkoder obrotowy lub komendy z terminala UART przez USB-C).

### Mapa pamięci MMIO (dekoder adresów w Verilogu)
PicoRV32 używa prostego interfejsu `mem_valid / mem_ready / mem_wstrb / mem_addr / mem_wdata / mem_rdata`. Górne 4 bity adresu (`mem_addr[31:28]`) wybierają urządzenie:

| Adres bazowy | Rozmiar / Typ | Moduł docelowy | Przeznaczenie |
| :--- | :--- | :--- | :--- |
| `0x0000_0000` | 32 KB (BSRAM) | `prog_ram` | Kod programu C, stałe, zmienne i stos (inicjalizowany przez `$readmemh`) |
| `0x1000_0000` | Rejestry 32-bit | `uart_gpio` | Konsola UART 115200 bps (USB-C BL616), diody LED, przyciski S1/S2, enkoder |
| `0x2000_0000` | Rejestry 32-bit | `scope_regs` | Rejestry sterujące i statusowe oscyloskopu (szczegóły w tabeli poniżej) |
| `0x2001_0000` | 4 KB (okno RO) | `sample_bsram` | Odczyt zamrożonego banku 2048 próbek (`*(uint16_t*)(0x20010000 + 2*i)`) |
| `0x3000_0000` | 4 KB (BSRAM) | `osd_char_ram` | Tablica znaków ASCII ekranu OSD (`80 × 30` bajtów, zapis przez CPU) |

### Szczegółowa mapa rejestrów sterujących (`0x2000_0000`)

| Offset | Nazwa | R/W | Znaczenie bitów |
| :--- | :--- | :--- | :--- |
| `+0x00` | `SCOPE_CTRL` | R/W | `[0]` RUN/HOLD, `[1]` SINGLE, `[2]` TRIG_SLOPE (0=↑, 1=↓), `[3]` AUTO_MODE, `[4]` ARM (impuls) |
| `+0x04` | `SCOPE_STATUS` | RO | `[0]` FRAME_READY, `[1]` TRIGGERED, `[2]` SPI_CFG_BUSY, `[15:8]` FRAME_SEQ_ID (licznik ramek) |
| `+0x08` | `TRIG_LEVEL` | R/W | `[15:0]` Próg wyzwalacza w kodzie ADC (`0x8000` = 0 V w trybie bipolarnym), `[23:16]` Histereza |
| `+0x0C` | `TIMEBASE` | R/W | `[15:0]` `sample_period` dla SPI Mastera, `[31:16]` `decim_div` dla Decymatora |
| `+0x10` | `ADS_SPI_CMD` | WO | Zapis 32-bitowego słowa (np. `0xD0140004`) zleca SPI Masterowi jednorazową zmianę rejestru ADS8681 |
| `+0x14` | `DISPLAY_CFG` | R/W | `[0]` Pokaż siatkę, `[1]` Pokaż linię triggera, `[2]` Tryb zamrożenia klatki na HDMI |

### Struktura programu `main.c` (bare-metal RISC-V, bez `float`)
```c
// Kompilacja: riscv64-unknown-elf-gcc -march=rv32im -mabi=ilp32 -Os -nostdlib ...
// Wewnętrzne jednostki: miliwolty (mV) oraz mikrosekundy (µs) — szybkie i małe binarnie!

static int32_t code_to_mv(uint16_t code, int32_t max_mv, int is_bipolar) {
    if (is_bipolar) {
        return (((int32_t)code - 32768) * max_mv) / 32768;
    }
    return ((int32_t)code * max_mv) / 65535;
}

void main(void) {
    ads8681_set_range(0);          // 0xD0140000 -> ±12.288 V, wewnętrzne VREF
    scope_set_timebase(100, 0);    // 500 kSPS, decymacja 1x
    scope_set_trigger(32768, 32);  // 0 V, histereza 32 LSB, zbocze narastające
    osd_clear();

    uint8_t last_seq = 0;
    while (1) {
        // 1. Obsługa wejścia (przyciski S1/S2 lub znaki z UART: zmiana zakresu/czasu/HOLD)
        handle_user_input();

        // 2. Sprawdzenie czy FPGA zamroziło nową ramkę w banku odczytowym
        uint8_t seq = (SCOPE_STATUS >> 8) & 0xFF;
        if (seq != last_seq) {
            last_seq = seq;

            // 3. Jedno przejście po 2048 próbkach: min, max, suma (avg) i przejścia przez środek
            uint16_t s_min = 65535, s_max = 0;
            uint32_t s_sum = 0;
            for (int i = 0; i < 2048; i++) {
                uint16_t v = SAMPLE_BUF[i];
                if (v < s_min) s_min = v;
                if (v > s_max) s_max = v;
                s_sum += v;
            }
            uint16_t mid = (s_min + s_max) >> 1;
            int32_t freq_hz = measure_freq_zero_crossings(mid, 2048, current_fs_hz);

            // 4. Aktualizacja napisów w pamięci OSD (~10 Hz, aby cyfry nie migotały)
            osd_printf_header(active_range, active_timebase, is_hold);
            osd_printf_metrics(code_to_mv(s_max, ...), code_to_mv(s_min, ...),
                               code_to_mv(s_sum >> 11, ...), freq_hz);
        }
    }
}
```
*Wskazówka:* nie linkuj pełnej funkcji `printf` z biblioteki `newlib` — potrafi zająć 20–30 KB pamięci programu. Napisz własną funkcję `fmt_mv(char *dst, int32_t mv)` (ok. 25 linijek w C), dzięki której cały firmware zmieści się w **4–8 KB**!

---

## 9. Budżet zasobów Tang Nano 20K i rekomendowana struktura projektu

### Szacunkowe zużycie zasobów w Gowin GW2AR-18

| Podsystem | LUT4 (z 20 736) | Bloki BSRAM 18Kb (z 46) | Zegar / PLL |
| :--- | :---: | :---: | :--- |
| `ads8681_spi_master` + `decimator` | ~350 | 0 | `clk_sys` (rPLL #2) |
| `scope_trigger` + Ping-Pong MUX | ~450 | 4 (2 × 2048 × 16 bit = 8 KB) | `clk_sys` / `clk_pix` |
| `picorv32` (`RV32IM`) + MMIO + UART | ~2 600 | 16 (32 KB RAM/Kod) | `clk_sys` (rPLL #2) |
| `hdmi_timing` + `renderer` + `TMDS` | ~1 300 | 0 | `clk_pix` + `5x` (rPLL #1) |
| `osd_char_ram` + `font_rom` | ~250 | 3 (2× tekst + 1× czcionka) | `clk_sys` / `clk_pix` |
| **RAZEM** | **~4 950 (~24%)** | **23 (~50%)** | **2 / 2 rPLL (100%)** |

Zostaje ponad **75% wolnych zasobów logicznych** i **połowa pamięci BSRAM** — wystarczająco dużo nawet na późniejszą rozbudowę o kursory pomiarowe, prosty filtr cyfrowy FIR albo analizator widma FFT.

### Sugerowane drzewo plików repozytorium
```text
nanoscope-20k/
├── rtl/
│   ├── top_nanoscope.v         # Połączenie PLL, resetu, ADC, SoC i HDMI
│   ├── adc/
│   │   ├── ads8681_spi_master.v
│   │   └── sample_decimator.v
│   ├── capture/
│   │   ├── scope_trigger.v
│   │   └── pingpong_bsram.v    # 2x Dual-Port BSRAM + synchronizacja vsync
│   ├── cpu/
│   │   ├── picorv32.v          # Oryginalny rdzeń PicoRV32 (RV32IM)
│   │   ├── soc_bus_mmio.v      # Dekoder adresów + rejestry 0x2000_0000
│   │   └── uart_tx_rx.v        # Komunikacja USB-C (115200 bps)
│   └── hdmi/
│       ├── hdmi_timing_gen.v
│       ├── scope_osd_compositor.v
│       ├── font_rom_8x16.v
│       └── tmds_tx_gowin.v     # Enkoder 8b/10b + OSER10 + ELVDS_OBUF
├── fw/
│   ├── start.S                 # Inicjalizacja stosu i skok do main()
│   ├── linker.ld               # Mapa pamięci 32 KB BSRAM (0x0000_0000)
│   ├── main.c                  # Pętla sterująca, pomiary mV/Hz, OSD, UART
│   └── Makefile                # Budowanie firmware.hex dla $readmemh
├── sim/
│   ├── tb_ads8681_spi.v        # Testbench SPI Master (Icarus Verilog + GTKWave)
│   └── tb_scope_trigger.v      # Testbench wyzwalacza i bufora kołowego
└── constraints/
    └── tang_nano_20k.cst       # Przypisanie pinów P6, HDMI, UART, LED, S1/S2
```

### Złota zasada kolejności uruchamiania (żeby nie debugować wszystkiego naraz)
1. **Najpierw HDMI + siatka 640×480** (bez ADC i bez CPU) — potwierdzasz zegary `rPLL #1` i tor TMDS.
2. **Następnie `ads8681_spi_master` + UART** (bez HDMI i bez CPU) — zwierasz wejście VIN do GND i sprawdzasz, czy na komputerze pojawia się stabilne `0x8000` (`~32768`).
3. **Dodajesz `scope_trigger` + 1 bufor BSRAM (Rozwiązanie A)** i podpinasz testowy generator prostokąta 1 kHz z dzielnika w samym FPGA — widzisz pierwszy stabilny przebieg na monitorze!
4. **Uruchamiasz `PicoRV32IM` + MMIO + UART** — sterujesz zakresem ADS8681 z klawiatury komputera.
5. **Dodajesz drugi bank Ping-Pong (Rozwiązanie B) + nakładkę tekstową OSD** — gotowy, czysty oscyloskop bez rozrywania klatek.
6. **Opcjonalnie na koniec:** podnosisz rozdzielczość z 640×480 do 1280×720@60Hz i skracasz kable SPI dla pełnego 1 MSPS.
