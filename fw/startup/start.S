.section .text.start
.global _start
.type _start, @function

_start:
    /* 1. Inicjalizacja wskaźnika globalnego (gp) bez relaksacji linkera */
    .option push
    .option norelax
    la   gp, __global_pointer$
    .option pop

    /* 2. Inicjalizacja wskaźnika stosu (sp) na koniec pamięci RAM */
    la   sp, _estack

    /* 3. Wyzerowanie sekcji .bss (.sbss + .bss + COMMON) */
    la   t0, _sbss
    la   t1, _ebss
    bgeu t0, t1, .Lbss_done
.Lbss_loop:
    sw   zero, 0(t0)
    addi t0, t0, 4
    bltu t0, t1, .Lbss_loop
.Lbss_done:

    /* 4. Przekazanie pustych argumentów argc=0, argv=NULL i skok do main() */
    li   a0, 0
    li   a1, 0
    call main

    /* 5. Zabezpieczenie na wypadek powrotu z main() */
.Lhalt:
    j    .Lhalt

.size _start, . - _start
