# Opis architektury — elementy FPGA i firmware (NanoScope 20K)

Szczegółowy opis bloków wewnętrznych FPGA (`Gowin GW2AR-18C` na płytce Sipeed Tang Nano 20K) oraz warstwy oprogramowania RISC-V — element po elemencie.

**Legenda statusu:**
- **[GOTOWE]** — już napisane w repozytorium i przetestowane (symulacja / synteza Gowin EDA).
- **[W TRAKCIE]** — kod napisany, trwa podpinanie do reszty układu.
- **[PLANOWANE]** — opisane w specyfikacji ([PLAN_ARCHITEKTURY_OSCYLOSKOPU.md](PLAN_ARCHITEKTURY_OSCYLOSKOPU.md)), do wykonania w kolejnych etapach.

---

## B. Zegary, prymitywy zegarowe Gowin, reset i CDC (wspólna infrastruktura FPGA)

> **Czym jest „prymityw Gowin”?** To gotowy, fizyczny blok wbudowany w krzem FPGA (nie składany z ogólnych bramek LUT). Wywołuje się go w Verilogu po nazwie producenta, dzięki czemu działa przy setkach MHz. W symulacji komputerowej (`iverilog`) zastępujemy je naszymi prostymi modelami w [gowin_sim_stubs.v](../hw/sim/gowin_sim_stubs.v).

1. **Bufory pinów `IBUF` i `OBUF` (prymitywy Gowin, wstawiane automatycznie) — [GOTOWE]**
   - Elektryczne „drzwi” na krawędzi układu FPGA dla zwykłych sygnałów jednokońcowych (`clk_27m`, `btn_rst`, `led[5:0]`, `uart_tx`, linie SPI). Chronią wnętrze chipu i dostosowują poziomy napięć (`LVCMOS33` = 3,3 V).

2. **Globalne i szybkie sieci zegarowe (`PRIMARY`, `HCLK`, `LW`) — [GOTOWE]**
   - Zegar nie może biec zwykłymi ścieżkami, bo dotarłby do różnych części układu w różnym czasie (*clock skew*). Gowin ma osobne „autostrady”:
     - **`PRIMARY`** (8 w całym FPGA): rozprowadza `clk_27m` / `clk_sys` i `clk_pixel` po całym układzie.
     - **`HCLK`** (*High-Speed Clock*): ultraszybka ścieżka tuż przy pinach I/O (Bank 4 i 5) dla zegara `clk_serial` (`371,25 MHz`) napędzającego serializatory HDMI.
     - **`LW`** (*Long Wire*): magistrale dla sygnałów o dużym obciążeniu (np. `resetn` docierający do setek przerzutników).

3. **`rPLL #1` — pętla PLL toru wideo HDMI (`u_hdmi/u_pll` w [top_hdmi.v](../hw/rtl/video/top_hdmi.v#L12-L48)) — [GOTOWE]**
   - W prostych słowach: **„skrzynia biegów dla zegara”**. Bierze wolny, bardzo stabilny sygnał `27 MHz` z kwarcu i dzięki wewnętrznemu oscylatorowi (VCO) oraz dzielnikom wytwarza bardzo szybki zegar serializacji HDMI (`clk_serial`).
   - Ma wyjście **`LOCK`** — staje się `1` dopiero wtedy, gdy zegar ustabilizuje swoją częstotliwość i fazę. Używa wewnętrznego sprzężenia zwrotnego (`CLKFB_SEL = "internal"`), stałych dzielników (`DYN_* = "false"`).
   - **Aktualnie w kodzie (720p@60Hz):** `IDIV_SEL = 3` (dzieli przez 4), `FBDIV_SEL = 54` (mnoży przez 55), `ODIV_SEL = 2` (`VCO = 742,5 MHz`) → wyjście `27 × 55 / 4 =` **`371,25 MHz`**.
   - **Wariant z planu (640×480@60Hz):** `27 MHz →` **`125,875 MHz`** (gdyby kiedykolwiek trzeba było zejść z rozdzielczością).

4. **`CLKDIV` — sprzętowy dzielnik zegara przez 5 (`u_hdmi/u_clkdiv` w [top_hdmi.v](../hw/rtl/video/top_hdmi.v#L53-L61)) — [GOTOWE]**
   - Prymityw Gowin ustawiony na `DIV_MODE = "5"`. Dzieli `clk_serial` dokładnie przez 5, zachowując sztywną relację fazową z `clk_serial` (wymaganą przez `OSER10`).
   - Daje zegar pikseli `clk_pixel`: **`74,25 MHz`** dla 720p (lub `25,175 MHz` dla 640×480). Resetowany sygnałem `pll_lock`.
   - *Dlaczego nie zwykły licznik w Verilogu?* Licznik na LUT-ach przy `371 MHz` wprowadza opóźnienia i rozjeżdża fazę względem `OSER10`.

5. **`rPLL #2` — pętla PLL zegara systemowego `clk_sys` — [PLANOWANE]**
   - Układ GW2AR-18 ma **dokładnie 2 sprzętowe `rPLL`**. Obecnie CPU, RAM i UART działają wprost z `27 MHz`, więc druga pętla jest wolna (`1/2`).
   - Docelowo przyspieszy `27 MHz` do **`50 MHz`** (lub jeszcze lepiej **`54 MHz`** = idealne mnożenie `×2`, zero błędu pętli!) dla procesora, SPI Mastera, Decymatora i Triggera. Wtedy zajmiemy `2/2 rPLL` (100%).

6. **Generator Power-on Reset (POR) + przycisk `btn_rst` ([top.v](../hw/rtl/top.v#L11-L20)) — [GOTOWE]**
   - Po włączeniu zasilania układ potrzebuje chwili na ustabilizowanie się. 6-bitowy licznik `reset_cnt` odlicza ok. **64 takty zegara** (`~2,3 µs` przy 27 MHz), trzymając `resetn = 0`. Dopiero gdy wszystkie bity są jedynkami (`&reset_cnt`), puszcza reset.
   - Wciśnięcie przycisku `S1` (`btn_rst`) zeruje licznik i restartuje system. *(Drobiazg do dodania: synchronizator 2-FF na samo wejście `btn_rst`.)*

7. **Synchronizator resetu domeny piksela (`rst_sync` w [top_hdmi.v](../hw/rtl/video/top_hdmi.v#L64-L69)) — [GOTOWE]**
   - Dwa przerzutniki D połączone szeregowo w schemacie *asynchroniczne załączenie, synchroniczne zwolnienie*: gdy `pll_lock` spadnie do `0`, cały tor HDMI resetuje się natychmiast; gdy `pll_lock` wróci na `1`, reset zwalnia się równo ze zboczem `clk_pixel`.

8. **Przejścia między domenami zegarowymi (CDC — *Clock Domain Crossing*) — [PLANOWANE]**
   - Ponieważ `clk_sys` i `clk_pixel` to **dwa niezależne zegary**, nie wolno bezpośrednio przekazywać sygnału z jednego do drugiego (grozi to **metastabilnością** — przerzutnik „zawiesza się” pomiędzy `0` a `1`). W projekcie każde przejście jest zabezpieczone:
     - **Wejścia zewnętrzne (`adc_rvs`, przyciski, enkoder, `uart_rx`) → `clk_sys`:** synchronizator **2-FF** (dwa przerzutniki D jeden za drugim).
     - **Próbki ADC (`clk_sys`) → HDMI (`clk_pixel`):** dwuportowa pamięć **BSRAM** z osobnym zegarem na Porcie A i Porcie B.
     - **Tekst OSD (`clk_sys`) → HDMI (`clk_pixel`):** dwuportowa pamięć **BSRAM**.
     - **Sygnał przerwy pionowej `vsync` (`clk_pixel`) → `clk_sys`:** synchronizator **2-FF + detektor zbocza** (`vsync_sys_edge`) do bezpiecznej zamiany banków Ping-Pong.
     - **Rejestry sterujące obrazem (`trig_level`, `DISPLAY_CFG`, `disp_start_addr`):** zmieniane tylko podczas przerwy pionowej `vsync` (plus 2-FF dla bitów sterujących).

---

## C. Szybki tor akwizycji danych (FPGA, domena `clk_sys`) — [PLANOWANE]

Te 4 bloki tworzą **100% sprzętowy rurociąg** od nóżek ADC aż do pamięci obrazu.

1. **`ads8681_spi_master` — sprzętowy kontroler SPI (Mode 0: `CPOL=0, CPHA=0`)**
   - **Co robi:** W idealnie równych odstępach czasu (bez jittera!) każe przetwornikowi zmierzyć napięcie i odbiera 16-bitową liczbę. Gdy CPU zleci zmianę zakresu, bezkolizyjnie wstrzykuje między pomiary 32-bitową ramkę konfiguracyjną (np. `0xD0140004` = ±2,56 V).
   - **Elementy w środku:**
     - **Licznik okresu `period_cnt`** (porównywany z `sample_period[15:0]` z CPU): przy 50 MHz wartość `200` daje dokładnie `250 kSPS`, `100` → `500 kSPS`, `50` → `1 MSPS`.
     - **Dzielnik zegara SPI `sclk_div`:** generuje `SCLK` (`12,5 MHz` lub `25 MHz` na bezpieczny start).
     - **Synchronizator 2-FF dla `adc_rvs`:** (`rvs_ff1`, `rvs_ff2`) chroni przed metastabilnością.
     - **Rejestry przesuwne:** `tx_shift[31:0]` (wysyła zera `NOP` lub komendę `WRITE_HWORD` na `SDI`) i `rx_shift[15:0]` (wsuwa bity z `SDO0`).
     - **Zatrzask konfiguracji `cfg_pending` + flaga `cfg_busy`:** zapamiętuje żądanie z CPU, jeśli przyszło w środku odczytu próbki.
     - **5-stanowa maszyna stanów (FSM):**
       1. `S_IDLE` — czeka na przepełnienie `period_cnt`; sprawdza czy CPU zgłosiło `cfg_req`.
       2. `S_CONVST` — podnosi `CS = 1` (narastające zbocze wyzwala konwersję SAR w ADS8681).
       3. `S_WAIT_CONV` — czeka aż minie czas konwersji (`≤ 665 ns`, licznik `conv_cnt`) **ORAZ** `rvs_ff2 == 1` (podwójne zabezpieczenie).
       4. `S_SHIFT` — opuszcza `CS = 0`, taktuje `SCLK`: na zboczu opadającym wystawia bit na `SDI`, na narastającym czyta bit z `SDO0`. Przesyła `16` bitów (próbka) lub `32` bity (konfiguracja).
       5. `S_DONE` — podnosi `CS = 1`, wystawia gotową próbkę `sample_data[15:0]` i impuls `sample_valid = 1` na dokładnie **1 takt zegara** (przy ramce konfiguracyjnej zeruje `cfg_busy`).
     - **Linia `adc_rst_n`:** wyjście resetu sprzętowego do pinu `RST` modułu ADC.
   - **Bonus testowy:** prosty **wewnętrzny generator prostokąta `1 kHz`** (dzielnik zegara na wolny pin FPGA) — pozwala od razu przetestować oscyloskop bez zewnętrznego generatora funkcyjnego.

2. **`sample_decimator` — decymator (podstawa czasu)**
   - **Po co istnieje:** Bufor mieści `2048` próbek. Przy `500 kSPS` to tylko `4,096 ms` czasu — dla sygnału `50 Hz` (okres `20 ms`) zobaczylibyśmy ledwie 1/5 okresu! Decymator pozwala spowolnić zapis (od `µs/div` po `100 ms/div`) bez zmieniania taktowania SPI.
   - **Jak działa (wersja podstawowa):** Licznik rośnie przy każdym `sample_valid`; gdy dobije do `decim_div[15:0]` (`0` = co 1., `1` = co 2., `9` = co 10., `999` = co 1000.), zeruje się i przepuszcza próbkę dalej z impulsem `decim_valid`.
   - **Opcjonalne rozszerzenia (na później):** *Hi-Res / Boxcar* (uśrednianie `2^k` próbek przez dodawanie i przesunięcie bitowe `>> k` — zmniejsza szum) lub *Peak-Detect* (zapamiętuje `min` i `max` w oknie — nie gubi krótkich szpilek zakłóceń).

3. **`scope_trigger` + kontroler bufora kołowego**
   - **Po co istnieje:** Bez wyzwalacza każda klatka zaczynałaby się w losowym miejscu fali — wykres „latałby” po ekranie. Ponadto chcemy widzieć fragment sygnału **przed** zboczem (*pre-trigger*, ok. 25% ekranu = `512` próbek).
   - **Elementy w środku:**
     - **Wskaźnik pierścienia `wr_ptr[10:0]`:** 11-bitowy adres (`0..2047`). Po `2047` sam zawija się na `0` — nie potrzeba żadnego dzielenia ani modulo!
     - **Komparator zbocza z histerezą:** dla zbocza narastającego (`slope = 0`) najpierw czeka, aż sygnał spadnie poniżej `trig_level - HYST` (np. `HYST = 32 LSB`, ustawia `armed = 1`), i dopiero potem przekroczenie `trig_level` w górę wyzwala pomiar (`trig_hit`). Dla opadającego (`slope = 1`) odwrotnie. Dzięki histerezie **drobny szum nie wyzwala fałszywych ramek**.
     - **Licznik `auto_timeout` (~100 ms):** w trybie `AUTO`, jeśli nie ma żadnego zbocza (np. mierzymy baterię DC), sam wymusza wyzwolenie — użytkownik zawsze widzi płaską linię na żywo.
     - **4-stanowa maszyna stanów (FSM):**
       1. `T_PREFILL` — zapisuje pierwsze `512` świeżych próbek (gwarantuje brak śmieci ze starej ramki przed zboczem).
       2. `T_WAIT_TRIG` — ciągle zapisuje w kółko (nadpisując najstarsze próbki) i wypatruje `trig_hit` lub `auto_timeout`.
       3. `T_POSTFILL` — po wyzwoleniu dopisuje dokładnie `1536` próbek (`2048 - 512`).
       4. `T_DONE` — zapamiętuje `frame_start_addr <= wr_ptr` (w pełnym pierścieniu następne pole za ostatnim zapisem to najstarsza próbka!), zgłasza gotowość ramki (`swap_req_sys`) i w trybie `SINGLE` czeka na ręczne `ARM`, a w `RUN` zaczyna od nowa.
   - **Sprytny odczyt chronologiczny:** zarówno HDMI, jak i CPU czytają `i`-tą próbkę przez zwykłe 11-bitowe dodawanie `(disp_start_addr + i) & 11'h7FF`.

4. **`pingpong_bsram` — podwójny bufor w pamięci Dual-Port BSRAM (prymitywy `DPB` / `SDPB`)**
   - **Problem do rozwiązania:** Fizyczny blok BSRAM w Gowin ma dokładnie **2 porty (A i B)**, a dostępu potrzebują **3 układy**: ADC (zapis), CPU (odczyt do pomiarów) i HDMI (ciągły odczyt 60 FPS na innym zegarze).
   - **Wariant A — startowy (Etap 3):** 1 bufor (`2048 × 16 bit` = 4 KB = 2 BSRAM) + multiplekser 2:1 na Porcie A (CPU czyta, gdy ADC akurat nie zbiera). Najprostsze na pierwszy test, ale może lekko „rozrywać” wykres (*tearing*).
   - **Wariant B — docelowy Ping-Pong (Etap 4–6):** **2 niezależne banki** po `2048 × 16 bit` (razem 8 KB = **4 bloki BSRAM**, niecałe 9% zasobów!):
     - Gdy `write_bank == 0`: **Bank 0** służy tylko do zapisu przez ADC (Port A, `clk_sys` — 1 użytkownik), a **Bank 1** jest zamrożony i jednocześnie czytają go CPU (Port A, `clk_sys`) oraz HDMI (Port B, `clk_pixel` — 2 użytkowników).
     - Gdy nowa ramka jest gotowa, czekamy na początek **przerwy pionowej `vsync` HDMI** (moment, gdy monitor nie rysuje ekranu) i jednym ruchem zamieniamy role banków (`write_bank <= ~write_bank`), przepisujemy `disp_start_addr` i podbijamy licznik ramek `frame_seq_id`.
     - **Efekt:** żaden BSRAM nigdy nie ma >2 użytkowników naraz, brak kolizji, zero *tearingu*.
   - *(Rozważany wariant C — arbiter time-slicing na 1 porcie wstrzymujący CPU na 1 takt przez `mem_ready = 0` — odrzucony na rzecz prostszego Ping-Pong, bo pamięci BSRAM jest pod dostatkiem.)*

---

## D. Podsystem procesora SoC (FPGA, obecnie `clk_27m`, docelowo `clk_sys`)

1. **Rdzeń procesora `picorv32` (`u_cpu`, RV32IM w [top.v](../hw/rtl/top.v#L31-L52)) — [GOTOWE]**
   - Popularny, otwarty, 32-bitowy procesor **RISC-V** w jednym pliku ([picorv32.v](../hw/rtl/cpu/picorv32.v)). Zoptymalizowany pod małe FPGA (wykonuje instrukcję w kilku taktach, za to jest bardzo kompaktowy i osiąga wysokie taktowanie).
   - Włączone podmoduły i ustawienia:
     - **`ENABLE_MUL = 1` → koprocesor `pcpi_mul`:** sprzętowe mnożenie (potrzebne do przeliczania próbek na miliwolty i herce).
     - **`ENABLE_DIV = 1` → koprocesor `pcpi_div`:** sprzętowe dzielenie (do `Vavg`, `Freq` i zamiany liczb na cyfry ASCII).
     - **`ENABLE_COUNTERS = 1`:** wbudowane liczniki cykli/instrukcji (do odmierzania czasu).
     - **`ENABLE_IRQ = 0`:** bez przerwań — prostszy, przewidywalny program z pętlą odpytywania (*polling*).
     - **`PROGADDR_RESET = 0x0000_0000`:** po resecie CPU startuje od adresu `0`.
     - **Plik rejestrów `x0–x31`:** syntezator Gowin automatycznie umieścił go w **2 blokach BSRAM (`SDPB`)** zamiast zużywać ~1000 przerzutników!
     - Nieużywane wejścia koprocesora (`pcpi_*`) i przerwań (`irq`) podpięte na stałe do `0`.
   - **Prosta magistrala natywna (handshake):** zamiast ciężkiego AXI/Wishbone używa 7 prostych sygnałów: `mem_valid` (CPU prosi o dostęp), `mem_ready` (układ odpowiada „gotowe”), `mem_instr` (pobranie kodu vs danych), `mem_addr[31:0]` (adres bajtowy), `mem_wdata[31:0]` (dane do zapisu), `mem_wstrb[3:0]` (4-bitowa maska bajtów: `0000` = odczyt, np. `0001` = zapis 1 bajtu), `mem_rdata[31:0]` (dane odczytane).

2. **Pamięć programu i danych `ram` (`u_ram` w [ram.v](../hw/rtl/cpu/ram.v)) — [GOTOWE (16 KB → docelowo 32 KB)]**
   - Jednoportowa synchroniczna pamięć w blokach **BSRAM (prymityw `SP`)** — obecnie **`4096 × 32 bit = 16 KB`** (8 bloków `SP`), docelowo `32 KB` (16 bloków `SP`).
   - Wspólna dla kodu, stałych, zmiennych i stosu (architektura von Neumanna).
   - **Wstępna inicjalizacja `$readmemh`:** zawartość pliku `firmware.hex` jest zaszywana **bezpośrednio w bitstreamie FPGA** — po włączeniu zasilania procesor od razu ma swój program w RAM, bez bootloadera i zewnętrznego Flasha.
   - Obsługuje zapis pojedynczych bajtów (`wstrb[0..3]`), adresowana numerem 32-bitowego słowa `mem_addr[13:2]`.

3. **Dekoder adresów MMIO i multiplekser `mem_rdata` ([top.v](../hw/rtl/top.v#L55-L120)) — [CZĘŚCIOWO GOTOWE]**
   - „Centrala telefoniczna” magistrali: sprawdza `mem_addr` (docelowo górne 4 bity `mem_addr[31:28]`), uruchamia odpowiednie urządzenie, wystawia `mem_ready` na 1 takt i przełącza `mem_rdata = is_ram ? ram_rdata : io_rdata`.
   - **Jednolita mapa pamięci** (zsynchronizowana między [memory_map.md](memory_map.md), [mmap.vh](../hw/rtl/include/mmap.vh) i [mmap.h](../fw/include/mmap.h)):

| Adres | Rozmiar | Moduł / Rejestr | Dostęp | Status | Przeznaczenie |
|---|---|---|---|---|---|
| `0x0000_0000` | 16 KB *(→32 KB)* | `prog_ram` (BSRAM) | R/W/X | **[GOTOWE]** | Kod C, stałe, zmienne, stos |
| `0x1000_0000` | 4 B | `LED` | R/W | **[GOTOWE]** | Bity `[5:0]` → diody `LED0–LED5` |
| `0x1000_0100` | 4 B | `UART_DATA` | R/W | **[W TRAKCIE]** | `[7:0]` zapis = wyślij TX; odczyt = odbierz RX |
| `0x1000_0104` | 4 B | `UART_STATUS` | RO | **[W TRAKCIE]** | `[0]` `TX_BUSY`, `[1]` `RX_VALID` |
| `0x1000_0200` | 4 B | `GPIO_BTN` | RO | [PLANOWANE] | Odfiltrowany stan przycisków |
| `0x1000_0204` | 4 B | `GPIO_ENC` | R/W | [PLANOWANE] | Licznik obrotu enkodera |
| `0x2000_0000` | 4 B | `SCOPE_CTRL` | R/W | [PLANOWANE] | `RUN/HOLD`, `SINGLE`, `TRIG_SLOPE`, `AUTO`, `ARM` |
| `0x2000_0004` | 4 B | `SCOPE_STATUS` | RO | [PLANOWANE] | `FRAME_READY`, `TRIGGERED`, `SPI_CFG_BUSY`, `FRAME_SEQ_ID[15:8]` |
| `0x2000_0008` | 4 B | `TRIG_LEVEL` | R/W | [PLANOWANE] | `[15:0]` próg ADC, `[23:16]` histereza |
| `0x2000_000C` | 4 B | `TIMEBASE` | R/W | [PLANOWANE] | `[15:0]` `sample_period`, `[31:16]` `decim_div` |
| `0x2000_0010` | 4 B | `ADS_SPI_CMD` | WO | [PLANOWANE] | Zapis słowa 32-bit (np. `0xD0140004`) → komenda SPI |
| `0x2000_0014` | 4 B | `DISPLAY_CFG` | R/W | [PLANOWANE] | Wł./wył. siatki, linii triggera, zamrożenie HDMI |
| `0x2001_0000` | 4 KB | `sample_bsram` | RO | [PLANOWANE] | Okno odczytu zamrożonego banku (`2048 × 16 bit`) |
| `0x3000_0000` | 4 KB *(lub 8 KB)* | `osd_char_ram` | R/W | [PLANOWANE] | Tablica znaków ASCII ekranu OSD |

4. **Sterownik diod `LED` (`led_reg` w [top.v](../hw/rtl/top.v#L99-L113)) — [GOTOWE]**
   - 6-bitowy rejestr + prosty inwerter `assign led = ~led_reg` (w C wpisujemy intuicyjnie `1` = zapalona, a RTL zamienia na `0`, którego wymaga płytka).

5. **Nadajnik `uart_tx` ([uart_tx.v](../hw/rtl/periph/uart_tx.v)) — [W TRAKCIE]**
   - Wysyła bajty do komputera przez USB-C (`115200 bps`, format `8N1`: 1 bit startu, 8 danych od LSB, 1 bit stopu).
   - Składa się z dzielnika `BAUD_DIV = 234` (dla `27 MHz`, błąd tylko `+0,16%`; parametryzowany `CLK_FREQ`), licznika czasu bitu `baud_cnt[15:0]`, licznika bitu `bit_idx[2:0]`, rejestru przesuwnego `tx_shift[7:0]` oraz 4-stanowej maszyny FSM (`IDLE → START → DATA → STOP`). Flaga `tx_busy` mówi CPU, kiedy można wysłać kolejny znak.

6. **Odbiornik `uart_rx` — [PLANOWANE]**
   - Pozwoli sterować oscyloskopem z klawiatury komputera (np. zmiana zakresu, podstawy czasu, `HOLD`, zrzut próbek CSV). Zawiera synchronizator 2-FF, detektor bitu startu i próbkowanie w połowie każdego bitu.

7. **Kontroler przycisków i enkodera (`gpio_btn` + `gpio_enc`) — [PLANOWANE]**
   - **Debouncer:** mechaniczny przycisk podczas kliknięcia „drży” przez kilka milisekund (dziesiątki fałszywych zboczy). Licznik czasu (np. `10–20 ms`) za synchronizatorem 2-FF przepuszcza tylko stabilną zmianę.
   - **Dekoder enkodera kwadraturowego:** czyta dwa przesunięte w fazie sygnały `A`/`B` gałki obrotowej i zlicza w górę lub w dół w rejestrze `GPIO_ENC`.

8. **Blok rejestrów `scope_regs` — [PLANOWANE]**
   - 6 rejestrów 32-bitowych spod `0x2000_0000`, z generatorami jednotaktowych impulsów (`ARM` oraz `cfg_req` po zapisie do `ADS_SPI_CMD`).

---

## E. Tor wideo HDMI i renderowanie w locie (FPGA, `clk_pixel` + `clk_serial`)

> **Dlaczego „renderowanie w locie” (*racing the beam*) bez pamięci obrazu?**
> Pełna klatka `1280×720` w 24-bitowym kolorze zajmuje `1280 × 720 × 3 =` **`2,76 MB`** — ponad **25× więcej** niż cała pamięć BSRAM w FPGA! Zamiast zapisywać obraz w SDRAM, wyliczamy kolor piksela `(x, y)` **na bieżąco**, dokładnie w ułamku mikrosekundy, gdy leci do monitora.

1. **`video_timing` (`u_hdmi/u_timing` w [video_timing.v](../hw/rtl/video/video_timing.v)) — [GOTOWE]**
   - Dwa liczniki: poziomy `h_cnt[11:0]` (kolumna) i pionowy `v_cnt[10:0]` (wiersz). Monitor oprócz widocznego obrazu potrzebuje niewidocznych marginesów (*blanking*: *front porch*, impuls *sync*, *back porch*).
   - **Aktualnie w kodzie (`1280×720@60Hz`, `74,25 MHz`):**
     - Poziomo: `1280` widocznych + `110` FP + `40` SYNC + `220` BP = **`1650` taktów/linię**.
     - Pionowo: `720` widocznych + `5` FP + `5` SYNC + `20` BP = **`750` linii/klatkę**.
     - Rachunek: `1650 × 750 × 60 = 74 250 000 Hz = 74,25 MHz`.
   - *(Dla `640×480@60Hz` z planu: `800 × 525 × 60 ≈ 25,175 MHz`.)*
   - Wystawia: `de` (*Data Enable* = `1` na widocznym ekranie), `hsync`, `vsync`. Obecnie generuje **8 kolorowych pasów testowych** po 160 px (biały, żółty, cyjan, zielony, magenta, czerwony, niebieski, czarny) — docelowo zastąpi je kompozytor oscyloskopu.

2. **Generator siatki `graticule` — [PLANOWANE]**
   - Czysta logika kombinacyjna (porównania współrzędnych `plot_x`, `plot_y`). Rysuje ramkę wykresu (`1024×512 px` w 720p lub `512×384 px` w 640×480), podziałkę `10×8` działek i wyraźniejsze osie centralne. **Zużywa 0 bajtów pamięci.**

3. **`waveform_renderer` (rysowanie ciągłego przebiegu) — [PLANOWANE]**
   - Dla każdej kolumny `plot_x` pobiera z Portu B zamrożonego banku BSRAM 16-bitową próbkę `s_cur` i przelicza ją na wysokość piksela `y_cur` (odwróconą, bo `y = 0` jest u góry monitora!):
     - w `720p` (wysokość `512 px`): `511 - sample[15:7]` — **zero mnożenia**, samo wzięcie 9 górnych bitów!
     - w `640×480` (wysokość `384 px`): `383 - ((sample[15:6] * 3) >> 3)`.
   - **Interpolacja pionowa (`y_prev`):** zapamiętuje wysokość z poprzedniej kolumny `plot_x - 1` i zapala **wszystkie piksele od `min(y_prev, y_cur)` do `max(y_prev, y_cur)`**. Bez tego strome zbocza fali prostokątnej znikają i widać tylko górne oraz dolne kropki!

4. **Znacznik poziomu wyzwalacza `trig_marker` — [PLANOWANE]**
   - Proste porównanie `plot_y == trig_y` rysujące przerywaną poziomą linię oraz małą strzałkę przy lewej krawędzi wykresu.

5. **`osd_text_renderer` (nakładka tekstowa HUD) — [PLANOWANE]**
   - Rysuje górny pasek (zakres, podstawa czasu, `RUN/HOLD`) i dolny pasek (`Vpp`, `Vmax`, `Vmin`, `Vavg`, `Freq`). Składa się z 2 małych pamięci BSRAM:
     - **`osd_char_ram` (Dual-Port BSRAM `SDPB`):** tablica kodów ASCII pisana przez CPU (Port A) i czytana przez HDMI (Port B). Dla `640×480` to `80×30 = 2400 B` (**2 BSRAM**). Dla `720p` w skali 1× to `160×45 = 7200 B` (**4 BSRAM**), a z powiększeniem czcionki 2× (`16×32 px` — czytelniejsze!) tylko `80×22 = 1760 B` (**1–2 BSRAM**).
     - **`font_rom` (BSRAM `SP`/ROM, 1 blok):** bitmapy czcionki `8×16 px` dla 96 znaków ASCII (`96 × 16 = 1536 B`).
   - **Potok 2-taktowy:**
     - *Takt 1:* wylicza komórkę znaku (`col = x >> 3`, `row = y >> 4`) i czyta kod ASCII z `osd_char_ram`.
     - *Takt 2:* czyta 8-bitowy pasek z `font_rom[{ascii, y[3:0]}]` i wybiera pojedynczy bit `font_row[7 - x[2:0]]` → `osd_pixel`.

6. **Rejestry opóźniające potoku (*Pipeline Delay Line*) — [PLANOWANE]**
   - Ponieważ odczyt BSRAM i ROM trwa **2 takty `clk_pixel`**, sygnały `hsync`, `vsync`, `de`, `on_grid` i `trig_marker` muszą przejść przez 2-stopniowy rejestr przesuwny, żeby wszystkie warstwy pokrywały się co do **1 piksela**.

7. **Kompozytor warstw (multiplekser priorytetowy RGB) — [PLANOWANE]**
   - Prosty łańcuch `if / else if` decydujący o finalnym 24-bitowym kolorze piksela (od najwyższego priorytetu):
     1. Tekst OSD (`#F8FAFC` — jasny biały)
     2. Linia / strzałka triggera (`#F59E0B` — bursztyn)
     3. Linia przebiegu (`#06B6D4` — cyjan)
     4. Siatka działek (`#1E293B` — ciemny grafit)
     5. Tło (`#0B111E` — ciemny granat)

8. **3× `tmds_encoder` — kodery 8b/10b (`u_enc_b`, `u_enc_g`, `u_enc_r` w [tmds_encoder.v](../hw/rtl/video/tmds_encoder.v)) — [GOTOWE]**
   - Standard DVI/HDMI nie wysyła surowych 8-bitowych kolorów, tylko **10-bitowe symbole TMDS** (po jednym enkoderze na kanał R, G, B):
     - **Etap 1 (mniej zmian `0↔1`):** liczy jedynki w bajcie i koduje go przez `XOR` albo `XNOR`, żeby w kablu było jak najmniej szybkich przełączeń (mniejsze zakłócenia EMI). 9. bit mówi monitorowi, czego użyto.
     - **Etap 2 (równowaga DC):** licznik `cnt` pilnuje, żeby długofalowo wysłać tyle samo `1` co `0`. Jeśli jedynek jest za dużo, odwraca słowo i ustawia 10. bit na `1` — napięcie średnie na kablu nie „pływa”.
     - **Podczas przerw (`de == 0`):** zeruje `cnt` i wysyła 4 specjalne, łatwo rozpoznawalne 10-bitowe kody sterujące (`1101010100`, `0010101011`, `0101010100`, `1010101011`). **Kanał 0 (niebieski)** przenosi w ten sposób `{vsync, hsync}`, a kanały 1 i 2 wysyłają `2'b00`.

9. **4× `OSER10` — sprzętowe serializatory 10:1 DDR (prymityw Gowin `IOLOGIC` w [top_hdmi.v](../hw/rtl/video/top_hdmi.v#L123-L170)) — [GOTOWE]**
   - W prostych słowach: **„lejek z 10 kabli w 1”**. Co takt wolnego zegara `PCLK = clk_pixel` (`74,25 MHz`) połyka 10 bitów (`D0..D9`) naraz i wypluwa je pojedynczo na wyjście `Q` w rytmie szybkiego `FCLK = clk_serial` (`371,25 MHz`).
   - Działa w trybie **DDR** (*Double Data Rate* — wysyła bit zarówno na zboczu narastającym, jak i opadającym zegara), więc `371,25 MHz × 2 =` **`742,5 Mb/s`** na każdą linię!
   - Używamy **3 sztuk** dla danych (B, G, R) + **4. sztuki dla zegara HDMI (`u_oser_clk`)**, która w kółko wysyła stały wzorzec `11111_00000` — dzięki temu sygnał zegarowy przechodzi przez identyczny tor fizyczny i ma dokładnie takie samo opóźnienie jak dane.

10. **4× `ELVDS_OBUF` — bufory różnicowe (prymityw Gowin w [top_hdmi.v](../hw/rtl/video/top_hdmi.v#L143-L176)) — [GOTOWE]**
    - Z jednego sygnału `I` robią parę przeciwnych sygnałów **`O` (`+`)** i **`OB` (`-`)** (standard `LVCMOS33D`, `DRIVE=8`).
    - Zakłócenia w kablu HDMI dodają się jednakowo do obu przewodów pary, a monitor mierzy ich różnicę — więc szum sam się znosi.

---

## F. Firmware (oprogramowanie bare-metal dla RISC-V, bez systemu operacyjnego)

1. **Kod startowy w asemblerze ([start.S](../fw/startup/start.S)) — [GOTOWE]**
   - Uruchamiany jako pierwszy pod adresem `0x0000_0000`:
     1. Ustawia rejestr **`gp`** (*global pointer*, z `.option norelax`) — przyspiesza dostęp do małych zmiennych globalnych.
     2. Ustawia wskaźnik stosu **`sp`** na sam koniec pamięci RAM (`_estack`, wyrównany do 16 B pod ABI `ilp32`).
     3. Zeruje sekcję **`.bss`** (zmienne globalne bez wartości początkowej).
     4. Zeruje argumenty `a0`, `a1` i skacze do funkcji `main()`.
     5. Zawiera pętlę pułapkę `.Lhalt`, gdyby `main()` kiedykolwiek wrócił.

2. **Skrypt linkera ([sections.lds](../fw/linker/sections.lds)) — [GOTOWE]**
   - Mówi kompilatorowi, jak ułożyć sekcje programu w `16 KB` RAM (docelowo `32 KB`): `.text` (z `KEEP(*(.text.start))`, żeby optymalizator nie usunął `_start`), `.rodata` (stałe), `.data` (zmienne), `.sdata` (małe dane w zasięgu `±2 KB` od `gp`), `.bss`. Usuwa zbędne metadane (`.comment`, `.eh_frame`, `.note`).
   - Zawiera **automatyczny bezpiecznik `ASSERT`**: jeśli program + min. `1 KB` stosu nie zmieści się w BSRAM, kompilacja od razu zgłosi błąd.

3. **Nagłówek mapy pamięci ([mmap.h](../fw/include/mmap.h)) — [GOTOWE]**
   - Definiuje wszystkie adresy rejestrów jako wskaźniki `volatile` (żeby kompilator nie pominął zapisu/odczytu do sprzętu) oraz maski bitowe.

4. **Program główny ([main.c](../fw/src/main.c)) — [SZKIELET GOTOWY, LOGIKA OSCYLOSKOPU PLANOWANA]**
   - *Obecnie:* prosty test licznika binarnego na 6 diodach LED (zajmuje zaledwie **144 bajty** kodu!).
   - *Docelowo:*
     - inicjalizacja ADS8681 (`ads8681_set_range()` → `0xD01400xx`), podstawy czasu i wyzwalacza,
     - obsługa przycisków / enkodera / komend UART,
     - czekanie na zmianę `FRAME_SEQ_ID` (nowa zamrożona ramka w banku Ping-Pong),
     - **jedno przejście po 2048 próbkach**: wyznaczenie `s_min`, `s_max`, `s_sum` → przeliczenie na **`Vmin`, `Vmax`, `Vpp`, `Vavg` w miliwoltach (`int32_t`, zero `float`!)**,
     - wyliczenie częstotliwości `Freq [Hz]` metodą zliczania przejść przez środek `mid = (s_min + s_max) >> 1` (z małą histerezą),
     - **własne lekkie formatowanie tekstu** (`fmt_mv`, `uart_puts` — bez ciężkiego `printf` z `newlib`, które zjada 20–30 KB!) — cały firmware zmieści się w **4–8 KB**,
     - odświeżanie `OSD_CHAR_RAM` ok. **10 razy/s** (co 100 ms), żeby cyfry nie migotały.

5. **Łańcuch kompilacji ([fw/Makefile](../fw/Makefile) + [bin2hex.py](../scripts/bin2hex.py)) — [GOTOWE]**
   - `start.S` + `main.c` → `riscv-none-elf-gcc` (`-march=rv32im -mabi=ilp32 -Os -ffreestanding -nostdlib -Wl,--gc-sections`) → `firmware.elf` (+ `.map` i `.dis`) → `objcopy` → `firmware.bin` → własny skrypt Pythona `bin2hex.py` (konwersja *little-endian* na 32-bitowe słowa HEX + opcjonalne dopełnienie zerami `--words 4096`) → `firmware.hex` czytany przez Verilog `$readmemh`.
