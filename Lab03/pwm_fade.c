// Lab 3 - 2.5 RGB LED fade with our pwm ip

#include "xil_io.h"
#include "sleep.h"

#define PWM_BASE 0x44A00000u  // address editor
#define PWM_CTRL 0x00u        // bit 0 = enable
#define PWM_R    0x04u
#define PWM_G    0x08u
#define PWM_B    0x0Cu

int main(void)
{
    Xil_Out32(PWM_BASE + PWM_CTRL, 1);    // enable pwm
    Xil_Out32(PWM_BASE + PWM_B, 128);     // blue fixed at half

    while (1) {
        for (int v = 0; v < 256; v++) {
            Xil_Out32(PWM_BASE + PWM_R, v);        // red goes up
            Xil_Out32(PWM_BASE + PWM_G, 255 - v);  // green goes down
            usleep(5000);
        }
    }
    return 0;
}
