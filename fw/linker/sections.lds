ENTRY(_start)

/*
 * Mapa pamięci PicoRV32 (zgodna z hw/rtl/top.v oraz fw/include/mmap.h).
 * Kod, stałe i dane leżą w jednym bloku BSRAM ładowanym przy starcie przez $readmemh.
 */
MEMORY {
    RAM (rwx) : ORIGIN = 0x00000000, LENGTH = 16K
}

/* Wierzchołek stosu: koniec RAM wyrównany w dół do 16 bajtów (wymóg ABI ilp32) */
_estack = (ORIGIN(RAM) + LENGTH(RAM)) & ~0xF;
_min_stack_size = 1K;

SECTIONS {
    .text : {
        . = ALIGN(4);
        KEEP(*(.text.start))
        *(.text*)
        . = ALIGN(4);
    } > RAM

    .rodata : {
        . = ALIGN(4);
        *(.rodata*)
        . = ALIGN(4);
    } > RAM

    .data : {
        . = ALIGN(4);
        _sdata = .;
        *(.data*)
        . = ALIGN(4);
        _edata = .;
    } > RAM

    /*
     * Małe dane (.srodata/.sdata/.sbss) zgrupowane razem w zasięgu 4 KB (+/- 2048 B)
     * względem __global_pointer$, aby dostęp przez rejestr gp działał niezależnie od rozmiaru .rodata.
     */
    .sdata : {
        . = ALIGN(4);
        _ssdata = .;
        *(.srodata*)
        *(.sdata*)
        . = ALIGN(4);
    } > RAM

    PROVIDE(__global_pointer$ = _ssdata + 0x800);

    .bss (NOLOAD) : {
        . = ALIGN(4);
        _sbss = .;
        *(.sbss*)
        *(.bss*)
        *(COMMON)
        . = ALIGN(4);
        _ebss = .;
    } > RAM

    _end = .;

    ASSERT((_end + _min_stack_size) <= _estack,
           "BLAD: Firmware (.text + .rodata + .data + .bss) i minimalny stos nie mieszcza sie w RAM!")

    /DISCARD/ : {
        *(.eh_frame*)
        *(.comment*)
        *(.note*)
    }
}
