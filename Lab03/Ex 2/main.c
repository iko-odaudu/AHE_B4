// Lab 3 - switches control LEDs, 7-seg display and RGB LED

#include "xil_io.h"
#include "xil_printf.h"
#include "sleep.h"

// base addresses from address editor
#define GPIO0_BASE 0x40000000u  // switches + LEDs
#define GPIO1_BASE 0x40010000u  // 7 segment
#define PWM_BASE   0x44A00000u  // our pwm ip from lab 1

// gpio registers
#define GPIO_SW    0x00u  // ch1 data (switches)
#define GPIO_LED   0x08u  // ch2 data (leds)
#define SEG_REG    0x00u  // ch1 data (segments)
#define SEG_TRI    0x04u  // ch1 direction
#define AN_REG     0x08u  // ch2 data (digit enables)
#define AN_TRI     0x0Cu  // ch2 direction

// pwm registers
#define PWM_CTRL   0x00u  // bit 0 = enable
#define PWM_R      0x04u
#define PWM_G      0x08u
#define PWM_B      0x0Cu

// segment patterns 0-F, active low
static const u8 seg[16] = {
    0xC0, 0xF9, 0xA4, 0xB0, 0x99, 0x92, 0x82, 0xF8,
    0x80, 0x90, 0x88, 0x83, 0xC6, 0xA1, 0x86, 0x8E
};

// show 4 hex digits, one digit at a time (multiplexing)
static void show_hex(u16 v)
{
    for (int d = 0; d < 4; d++) {
        u32 nib = (v >> (4 * d)) & 0xF;
        Xil_Out32(GPIO1_BASE + AN_REG, 0xFF);               // all digits off
        Xil_Out32(GPIO1_BASE + SEG_REG, seg[nib]);          // set segments
        Xil_Out32(GPIO1_BASE + AN_REG, ~(1u << d) & 0xFF);  // turn on digit d
        usleep(1000);
    }
}

int main(void)
{
    xil_printf("\r\nLab 03 running\r\n");

    // set display pins as outputs
    Xil_Out32(GPIO1_BASE + SEG_TRI, 0x00);
    Xil_Out32(GPIO1_BASE + AN_TRI,  0x00);

    // turn pwm on
    Xil_Out32(PWM_BASE + PWM_CTRL, 1);

    while (1) {
        u32 sw = Xil_In32(GPIO0_BASE + GPIO_SW) & 0xFFFF;  // read switches

        Xil_Out32(GPIO0_BASE + GPIO_LED, sw);  // leds = switches

        // 4 bit value * 17 -> 0..255
        Xil_Out32(PWM_BASE + PWM_R, ((sw >> 0) & 0xF) * 17);
        Xil_Out32(PWM_BASE + PWM_G, ((sw >> 4) & 0xF) * 17);
        Xil_Out32(PWM_BASE + PWM_B, ((sw >> 8) & 0xF) * 17);

        show_hex((u16)sw);
    }

    return 0;
}
