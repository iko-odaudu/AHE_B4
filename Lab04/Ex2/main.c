// Lab 4 - find out which module is loaded and show a counter on the leds

#include "xil_io.h"
#include "xil_printf.h"
#include "sleep.h"

#define GPIO_BASE 0x40000000u  // check in address editor
#define DIN       0x00u        // ch1 data: to the module
#define DOUT      0x08u        // ch2 data: from the module

// send 0x0001 and check the answer
static const char *identify(void)
{
    Xil_Out32(GPIO_BASE + DIN, 0x0001);
    usleep(100);
    u32 r = Xil_In32(GPIO_BASE + DOUT) & 0xFFFF;

    if (r == 0x0001) return "RM A";
    if (r == 0xFFFE) return "RM B";
    if (r == 0x0100) return "RM C";
    return "unknown";
}

int main(void)
{
    u16 cnt = 0;

    xil_printf("\r\nLab 4 partial reconfiguration\r\n");

    while (1) {
        const char *n = identify();

        Xil_Out32(GPIO_BASE + DIN, cnt);   // counter to the module
        usleep(1000);
        u32 out = Xil_In32(GPIO_BASE + DOUT) & 0xFFFF;  // result

        xil_printf("%s in=%04x out=%04x\r\n", n, cnt, out);

        cnt++;
        usleep(250000);
    }
    return 0;
}
