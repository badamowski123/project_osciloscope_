"""Konwertuje plik binarny firmware (.bin) na format 32-bit hex dla Verilog $readmemh."""

import pathlib
import sys


def main() -> int:
    if len(sys.argv) != 3:
        print(f"Uzycie: {sys.argv[0]} <wejscie.bin> <wyjscie.hex>", file=sys.stderr)
        return 1

    src = pathlib.Path(sys.argv[1])
    dst = pathlib.Path(sys.argv[2])

    data = src.read_bytes()
    padding = (4 - len(data) % 4) % 4
    data += b"\x00" * padding

    dst.parent.mkdir(parents=True, exist_ok=True)
    with dst.open("w", encoding="ascii") as f:
        for i in range(0, len(data), 4):
            word = int.from_bytes(data[i : i + 4], "little")
            f.write(f"{word:08x}\n")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
