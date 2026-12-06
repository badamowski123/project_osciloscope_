.section .text.start
.global _start
_start:
    li sp, 0x4000
    call main
loop:
    j loop