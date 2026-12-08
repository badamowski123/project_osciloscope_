#ifndef MMAP_H
#define MMAP_H

#include <stdint.h>

/*
 * Wspólna mapa adresowa SoC (odpowiednik hw/rtl/include/mmap.vh oraz docs/memory_map.md).
 * Zgodna z docs/PLAN_ARCHITEKTURY_OSCYLOSKOPU.md.
 */

/* Region 0x0: Pamięć RAM / BSRAM (aktywne 16 KB; docelowo wg planu 32 KB = 0x00008000u) */
#define RAM_BASE                0x00000000u
#define RAM_SIZE                0x00004000u

/* Region 0x1: Peryferia I/O (uart_gpio) */
#define MMIO_IO_BASE            0x10000000u
#define MMIO_LED_ADDR           0x10000000u /* [AKTYWNE] R/W: bity [5:0] LED0-LED5 */
#define LED_REG                 (*(volatile uint32_t *)MMIO_LED_ADDR)

/* UART 115200 bps [PLANOWANE - niezaimplementowane jeszcze w RTL] */
#define MMIO_UART_BASE          0x10000100u
#define MMIO_UART_DATA_ADDR     (MMIO_UART_BASE + 0x00u)
#define MMIO_UART_STATUS_ADDR   (MMIO_UART_BASE + 0x04u)
#define UART_DATA_REG           (*(volatile uint32_t *)MMIO_UART_DATA_ADDR)
#define UART_STATUS_REG         (*(volatile uint32_t *)MMIO_UART_STATUS_ADDR)
#define UART_STATUS_TX_BUSY     (1u << 0)
#define UART_STATUS_RX_VALID    (1u << 1)

/* GPIO / Przyciski / Enkoder [PLANOWANE - niezaimplementowane jeszcze w RTL] */
#define MMIO_GPIO_BASE          0x10000200u
#define MMIO_GPIO_BTN_ADDR      (MMIO_GPIO_BASE + 0x00u)
#define MMIO_GPIO_ENC_ADDR      (MMIO_GPIO_BASE + 0x04u)
#define GPIO_BTN_REG            (*(volatile uint32_t *)MMIO_GPIO_BTN_ADDR)
#define GPIO_ENC_REG            (*(volatile uint32_t *)MMIO_GPIO_ENC_ADDR)

/* Region 0x2: Rejestry oscyloskopu (scope_regs) [PLANOWANE - niezaimplementowane jeszcze w RTL] */
#define MMIO_SCOPE_BASE         0x20000000u
#define MMIO_SCOPE_CTRL_ADDR    (MMIO_SCOPE_BASE + 0x00u)
#define MMIO_SCOPE_STATUS_ADDR  (MMIO_SCOPE_BASE + 0x04u)
#define MMIO_TRIG_LEVEL_ADDR    (MMIO_SCOPE_BASE + 0x08u)
#define MMIO_TIMEBASE_ADDR      (MMIO_SCOPE_BASE + 0x0Cu)
#define MMIO_ADS_SPI_CMD_ADDR   (MMIO_SCOPE_BASE + 0x10u)
#define MMIO_DISPLAY_CFG_ADDR   (MMIO_SCOPE_BASE + 0x14u)

#define SCOPE_CTRL_REG          (*(volatile uint32_t *)MMIO_SCOPE_CTRL_ADDR)
#define SCOPE_STATUS_REG        (*(volatile uint32_t *)MMIO_SCOPE_STATUS_ADDR)
#define TRIG_LEVEL_REG          (*(volatile uint32_t *)MMIO_TRIG_LEVEL_ADDR)
#define TIMEBASE_REG            (*(volatile uint32_t *)MMIO_TIMEBASE_ADDR)
#define ADS_SPI_CMD_REG         (*(volatile uint32_t *)MMIO_ADS_SPI_CMD_ADDR)
#define DISPLAY_CFG_REG         (*(volatile uint32_t *)MMIO_DISPLAY_CFG_ADDR)

/* Bity SCOPE_CTRL (+0x00) */
#define SCOPE_CTRL_RUN          (1u << 0)
#define SCOPE_CTRL_SINGLE       (1u << 1)
#define SCOPE_CTRL_TRIG_SLOPE   (1u << 2) /* 0 = narastające, 1 = opadające */
#define SCOPE_CTRL_AUTO_MODE    (1u << 3)
#define SCOPE_CTRL_ARM          (1u << 4) /* impuls */

/* Bity SCOPE_STATUS (+0x04) */
#define SCOPE_STATUS_FRAME_READY   (1u << 0)
#define SCOPE_STATUS_TRIGGERED     (1u << 1)
#define SCOPE_STATUS_SPI_CFG_BUSY  (1u << 2)
#define SCOPE_STATUS_SEQ_ID_SHIFT  8u
#define SCOPE_STATUS_SEQ_ID_MASK   (0xFFu << SCOPE_STATUS_SEQ_ID_SHIFT)

/* Bity DISPLAY_CFG (+0x14) */
#define DISPLAY_CFG_GRID        (1u << 0)
#define DISPLAY_CFG_TRIG_LINE   (1u << 1)
#define DISPLAY_CFG_FREEZE      (1u << 2)

/* Okno odczytu próbek (sample_bsram: 2048 x 16 bit, RO) [PLANOWANE] */
#define MMIO_SAMPLE_BASE        0x20010000u
#define MMIO_SAMPLE_SIZE        0x00001000u
#define SAMPLE_BUF              ((volatile const uint16_t *)MMIO_SAMPLE_BASE)

/* Region 0x3: Nakładka tekstowa OSD (osd_char_ram, BSRAM) [PLANOWANE] */
/* Uwaga: 4 KB dla 640x480 (80x30); dla 1280x720 (160x45) potrzebne 8 KB (0x00002000u). */
#define MMIO_OSD_BASE           0x30000000u
#define MMIO_OSD_SIZE           0x00001000u
#define OSD_CHAR_RAM            ((volatile uint8_t *)MMIO_OSD_BASE)

#endif /* MMAP_H */
