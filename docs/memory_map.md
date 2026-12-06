# Mapa pamięci SoC (PicoRV32 + Tang Nano 20K)

Plik służy jako dokumentacja wspólna dla RTL (`hw/rtl/include/mmap.vh`) oraz firmware (`fw/include/mmap.h`).

| Zakres adresów | Rozmiar | Urządzenie | Dostęp | Opis |
|---|---|---|---|---|
| `0x0000_0000` – `0x0000_3FFF` | 16 KB | BSRAM | R/W/X | Pamięć kodu i danych PicoRV32 (`firmware.hex`) |
| `0x1000_0000` | 4 B | LED | R/W | Bity `[5:0]` sterują diodami `LED0`–`LED5` (w RTL aktywne stanem niskim) |

## Planowane obszary MMIO (do uzupełnienia w trakcie rozwoju)

- `0x1000_0100` – UART / Debug
- `0x1000_0200` – Enkodery / Przyciski
- `0x2000_0000` – Kontroler akwizycji ADC i wyzwalania (trigger)
- `0x3000_0000` – Kontroler wyświetlacza / warstwa OSD menu
