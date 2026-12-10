#ifndef B4_IO_H
#define B4_IO_H
#include <stdint.h>
typedef struct {
    uintptr_t buttons,switches,leds,timer,spi; /* GPIO DATA addresses, timer and SPI bases */
    uint32_t select;
} Board;
typedef struct {
    uintptr_t base;
} Display;
void board_init(const Board *b);
uint32_t buttons(const Board *b);
uint32_t switches(const Board *b);
void leds(const Board *b,uint32_t value);
uint32_t ticks(const Board *b);
int accel_init(const Board *b);
int accel_read(const Board *b,int xyz[3]);
int put_pixel(const Display *d,unsigned x,unsigned y,uint32_t color);
void clear_screen(const Display *d,uint32_t color);
int wait_vblank(const Display *d,unsigned limit);
int display_start(const Display *d);
#ifdef HOST
void write8(uintptr_t addr,uint8_t v);
uint32_t read32(uintptr_t addr);
void write32(uintptr_t addr,uint32_t value);
#else
#include "xil_io.h"
#define read32 Xil_In32
#define write32 Xil_Out32
#define write8 Xil_Out8
#endif
#endif
