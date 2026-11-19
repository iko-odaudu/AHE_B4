// Lab 3 - 2.2 LEDs and switches
// change MODE to try the extend tasks:
//   0 = leds follow switches
//   1 = inverted switch pattern
//   2 = only LED 0 on if any switch is up

#include "xil_io.h"

#define GPIO0_BASE 0x40000000u  // address editor
#define GPIO_LED   0x08u        // ch2 data
#define GPIO_SW    0x00u        // ch1 data

#define MODE 0

int main(void)
{
    while (1) {
        u32 sw = Xil_In32(GPIO0_BASE + GPIO_SW) & 0xFFFF;  // read switches
        u32 led;

        if (MODE == 1)
            led = ~sw & 0xFFFF;          // inverted
        else if (MODE == 2)
            led = (sw != 0) ? 0x1 : 0x0; // led 0 if any switch up
        else
            led = sw;                    // same as switches

        Xil_Out32(GPIO0_BASE + GPIO_LED, led);  // write leds
    }
    return 0;
}
