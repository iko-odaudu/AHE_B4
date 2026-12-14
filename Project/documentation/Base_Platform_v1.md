# Base Hardware Platform (now console_v3)

Group B4, Retro Game Console. Built by Iko on 05.12.2026, display IP added 06.12.2026 (console_v2), second UART for the ESP32 added 14.12.2026 (console_v3). For Umer (Vitis) and everyone who rebuilds the hardware.

## Files
| File | What it is |
| --- | --- |
| `console_v3.xsa` | Hardware platform for Vitis, with the bitstream inside (replaces `console_v2.xsa`; software for v2 runs unchanged) |
| `console_bd.tcl` | Rebuilds the block design (`source` it in an empty Nexys A7-100T project, after adding `Project/ip` as IP repository) |
| `console_acl.xdc` | Pins for the onboard accelerometer |
| `console_vga.xdc` | Pins for the VGA connector |
| `console_esp32.xdc` | Pins for the Pmod ESP32 UART on Pmod port JA. All other pins come from the board files |
| `Project/ip/display_ip` | Our display IP (VHDL + `component.xml`), shows up as **B4 Display IP** (hshl.de:user:b4_display:1.0) |

Vivado project on Iko's PC: `UNIVERSITY\AHE\project\project.xpr` (block design `console`, top `console_wrapper`).

## What is inside
| Block | Settings |
| --- | --- |
| MicroBlaze | 128 KB local memory, debug module, no caches, no interrupt controller (polling) |
| Clocking Wizard | Board clock 100 MHz in. clk_out1 100 MHz (system), clk_out2 25 MHz (pixel clock for the display IP) |
| AXI UART Lite (`axi_uartlite_0`) | USB-UART to the PC, 115200 baud |
| AXI UART Lite (`axi_uartlite_1`) | UART to the Pmod ESP32 on Pmod port JA, 115200 baud, 8N1 (see Packet_Format_v1). Interrupt not connected (we poll) |
| AXI GPIO 0 | Channel 1: 5 push buttons (in). Channel 2: 16 LEDs (out) |
| AXI GPIO 1 | Channel 1: 16 switches (in) |
| AXI Timer | For game timing, FPS and CPU load |
| AXI Quad SPI | Onboard accelerometer ADXL362, standard SPI, 8 bit, about 3 MHz (ratio 16 x 2) |
| B4 Display IP (`b4_display_0`) | Our own: VGA 640x480, 320x240 frame buffer, registers as in Register_Map_v1. AXI on clk_out1, pixel_clk on clk_out2, irq_vblank not connected (we poll) |

## Address map
| Block | Base address | Range |
| --- | --- | --- |
| Local memory (code and data) | 0x0000_0000 | 128 KB |
| GPIO 0 (buttons, LEDs) | 0x4000_0000 | 64 KB |
| GPIO 1 (switches) | 0x4001_0000 | 64 KB |
| UART Lite (PC) | 0x4060_0000 | 64 KB |
| UART Lite (ESP32) | 0x4061_0000 | 64 KB |
| Timer | 0x41C0_0000 | 64 KB |
| Quad SPI (accelerometer) | 0x44A0_0000 | 64 KB |
| Display IP (B4 Display IP) | 0x44C0_0000 | 256 KB (to 0x44C3_FFFF) |

In code, use the names from `xparameters.h` instead of typing the numbers.

## Pins
| Signal | Pin |
| --- | --- |
| sys_clock | E3 |
| reset (CPU reset button, active low) | C12 |
| UART rx / tx | C4 / D4 |
| Accelerometer MOSI / MISO / SCLK / CS | F14 / E15 / F15 / D15 |
| VGA red [0..3] | A3, B4, C5, A4 |
| VGA green [0..3] | C6, A5, B6, A6 |
| VGA blue [0..3] | B7, C7, D7, D8 |
| VGA hsync / vsync | B11 / B12 |
| ESP32 UART tx / rx (Pmod JA pin 2 / pin 3) | D18 / E18. Our tx goes to the ESP32's RX (its Pmod pin 2), our rx comes from its TX (its Pmod pin 3) |

## Build results (05.12.2026)
- All timing constraints met. WNS +2.202 ns, WHS +0.026 ns.
- 2,707 LUTs (4.3 %), 2,974 registers (2.3 %), 32 block RAM tiles (23.7 %, mostly the 128 KB local memory), 0 DSPs.
- Known harmless warnings: no routable loads (clk_out2 unused until the display IP), missing input/output delays, CFGBVS, LUT drives async reset, unknown CDC (MicroBlaze reset logic).

## Build results with the display IP (06.12.2026, console_v2)
- All timing constraints met. WNS +1.358 ns, WHS +0.040 ns, 0 failing endpoints (including the paths between the 100 MHz and 25 MHz clocks, which come from the same Clocking Wizard).
- 3,036 LUTs (4.8 %), 3,386 registers, 64 block RAM tiles (47 %): 32 for the local memory + 32 for the frame buffer. Vivado builds the 19,200-word frame buffer as 32,768 words (15-bit address), so about 40 % of its block RAM is unused. Can be optimised later if we run short.
- 59 pins used (+14 for VGA).

## Build results with the ESP32 UART (14.12.2026, console_v3)
- All timing constraints met. WNS +1.203 ns, WHS +0.020 ns, 0 failing endpoints.
- 3,125 LUTs (4.9 %), 3,545 registers (2.8 %), 64 block RAM tiles (47 %, unchanged), 61 pins (+2 for the ESP32 UART).
- Pins checked in the IO report: esp32_uart_txd on D18 (output), esp32_uart_rxd on E18 (input), both LVCMOS33.
- New UART checked in the exported hardware: 115200 baud, 8 data bits, no parity, 0x4061_0000 to 0x4061_FFFF.
