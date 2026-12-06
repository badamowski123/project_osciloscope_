#ifndef MMAP_H
#define MMAP_H

#include <stdint.h>

/* Pamięć RAM / BSRAM: 0x00000000 - 0x00003FFF (16 KB) */
#define RAM_BASE        0x00000000u
#define RAM_SIZE        0x00004000u

/* Peryferia MMIO (odpowiednik hw/rtl/include/mmap.vh) */
#define MMIO_LED_ADDR   0x10000000u
#define LED_REG         (*(volatile uint32_t *)MMIO_LED_ADDR)

#endif /* MMAP_H */
