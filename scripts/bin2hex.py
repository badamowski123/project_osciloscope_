"""Konwertuje plik binarny firmware (.bin) na format 32-bit hex dla Verilog $readmemh."""

import argparse
import pathlib
import sys


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Konwertuje plik .bin na 32-bitowe slowa HEX dla Verilog $readmemh."
    )
    parser.add_argument("src", type=pathlib.Path, help="Sciezka do wejsciowego pliku .bin")
    parser.add_argument("dst", type=pathlib.Path, help="Sciezka do wyjsciowego pliku .hex")
    parser.add_argument(
        "--words",
        type=int,
        default=0,
        help="Opcjonalny padding zerami do podanej liczby 32-bitowych slow (0 = bez paddingu).",
    )
    args = parser.parse_args()

    if args.words < 0:
        print("Blad: --words nie moze byc ujemne.", file=sys.stderr)
        return 1

    data = args.src.read_bytes()
    padding = (4 - len(data) % 4) % 4
    data += b"\x00" * padding

    word_count = len(data) // 4
    if args.words and word_count > args.words:
        print(
            f"Blad: firmware ma {word_count} slow, co przekracza limit --words {args.words}.",
            file=sys.stderr,
        )
        return 1

    args.dst.parent.mkdir(parents=True, exist_ok=True)
    with args.dst.open("w", encoding="ascii") as f:
        for i in range(0, len(data), 4):
            word = int.from_bytes(data[i : i + 4], "little")
            f.write(f"{word:08x}\n")
        for _ in range(args.words - word_count):
            f.write("00000000\n")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
