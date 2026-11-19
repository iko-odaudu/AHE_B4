// Lab 3 - 2.4 7 segment display test
// first shows 1234, set TEST to 0 to show the switches instead

#include "xil_io.h"
#include "sleep.h"

#define GPIO0_BASE 0x40000000u  // leds, switches
#define GPIO_LED   0x08u        // ch2 data
#define GPIO_SW    0x00u        // ch1 data
#define GPIO1_BASE 0x40010000u  // 7 segment
#define SEG_REG    0x00u        // ch1: segments
#define AN_REG     0x08u        // ch2: digit enables

#define TEST 1

// patterns 0-F, active low
static const u8 seg[16] = {
    0xC0, 0xF9, 0xA4, 0xB0, 0x99, 0x92, 0x82, 0xF8,
    0x80, 0x90, 0x88, 0x83, 0xC6, 0xA1, 0x86, 0x8E
};

void show_hex(u16 v)
{
    for (int d = 0; d < 4; d++) {
        u32 nib = (v >> (4 * d)) & 0xF;
        Xil_Out32(GPIO1_BASE + AN_REG, 0xFF);               // all digits off
        Xil_Out32(GPIO1_BASE + SEG_REG, seg[nib]);          // set segments
        Xil_Out32(GPIO1_BASE + AN_REG, ~(1u << d) & 0xFF);  // digit d on
        usleep(1000);
    }
}

int main(void)
{
    // directions: 0 = output
    Xil_Out32(GPIO1_BASE + 0x4, 0x00);
    Xil_Out32(GPIO1_BASE + 0xC, 0x00);

    while (1) {
        u32 sw = Xil_In32(GPIO0_BASE + GPIO_SW) & 0xFFFF;
        Xil_Out32(GPIO0_BASE + GPIO_LED, sw);

        if (TEST)
            show_hex(0x1234);
        else
            show_hex(sw);
    }
    return 0;
}
