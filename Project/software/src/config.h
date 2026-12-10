#pragma once
#include "xparameters.h"
/* Fallbacks verified against console_v2.xsa/console.hwh. */
#if defined(XPAR_AXI_GPIO_0_BASEADDR)
#define BUTTON_DATA XPAR_AXI_GPIO_0_BASEADDR
#elif defined(XPAR_XGPIO_0_BASEADDR)
#define BUTTON_DATA XPAR_XGPIO_0_BASEADDR
#else
#define BUTTON_DATA 0x40000000u
#endif
#if BUTTON_DATA != 0x40000000u
#error "Check BUTTON_DATA against console_v2"
#endif
#if defined(XPAR_AXI_GPIO_1_BASEADDR)
#define SWITCH_DATA XPAR_AXI_GPIO_1_BASEADDR
#elif defined(XPAR_XGPIO_1_BASEADDR)
#define SWITCH_DATA XPAR_XGPIO_1_BASEADDR
#else
#define SWITCH_DATA 0x40010000u
#endif
#if SWITCH_DATA != 0x40010000u
#error "Check SWITCH_DATA against console_v2"
#endif
#if defined(XPAR_AXI_QUAD_SPI_0_BASEADDR)
#define SPI_BASE XPAR_AXI_QUAD_SPI_0_BASEADDR
#elif defined(XPAR_XSPI_0_BASEADDR)
#define SPI_BASE XPAR_XSPI_0_BASEADDR
#else
#define SPI_BASE 0x44A00000u
#endif
#if SPI_BASE != 0x44A00000u
#error "Check SPI_BASE against console_v2"
#endif
#if defined(XPAR_AXI_TIMER_0_BASEADDR)
#define TIMER_BASE XPAR_AXI_TIMER_0_BASEADDR
#elif defined(XPAR_XTMRCTR_0_BASEADDR)
#define TIMER_BASE XPAR_XTMRCTR_0_BASEADDR
#else
#define TIMER_BASE 0x41C00000u
#endif
#if TIMER_BASE != 0x41C00000u
#error "Check TIMER_BASE against console_v2"
#endif
#if defined(XPAR_B4_DISPLAY_0_BASEADDR)
#define VIDEO_BASE XPAR_B4_DISPLAY_0_BASEADDR
#elif defined(XPAR_B4_DISPLAY_0_S_AXI_BASEADDR)
#define VIDEO_BASE XPAR_B4_DISPLAY_0_S_AXI_BASEADDR
#else
#define VIDEO_BASE 0x44C00000u
#endif
#if VIDEO_BASE != 0x44C00000u
#error "Check VIDEO_BASE against console_v2"
#endif
#define LED_DATA (BUTTON_DATA + 8u)
#define ACCEL_SS_MASK 1u
