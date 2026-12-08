#include "mmap.h"

void delay(uint32_t cycles)
{
    for (volatile uint32_t i = 0; i < cycles; i++);
}

int main(void)
{
    uint32_t count = 0;
    while (1)
    {
        LED_REG = count++;
        delay(500000);
    }
}