# Base Hardware Platform v1 (console_base)

Group B4, Retro Game Console. Built by Iko on 05.12.2026. For Umer (Vitis) and everyone who rebuilds the hardware.

## Files
| File | What it is |
| --- | --- |
| `console_base.xsa` | Hardware platform for Vitis, with the bitstream inside |
| `console_bd.tcl` | Rebuilds the block design (`source` it in an empty Nexys A7-100T project) |
| `console_acl.xdc` | Pins for the onboard accelerometer. All other pins come from the board files |

Vivado project on Iko's PC: `UNIVERSITY\AHE\project\project.xpr` (block design `console`, top `console_wrapper`).

## What is inside
| Block | Settings |
| --- | --- |
| MicroBlaze | 128 KB local memory, debug module, no caches, no interrupt controller (polling) |
| Clocking Wizard | Board clock 100 MHz in. clk_out1 100 MHz (system), clk_out2 25 MHz (pixel clock, not used yet) |
| AXI UART Lite | USB-UART to the PC, 115200 baud |
| AXI GPIO 0 | Channel 1: 5 push buttons (in). Channel 2: 16 LEDs (out) |
| AXI GPIO 1 | Channel 1: 16 switches (in) |
| AXI Timer | For game timing, FPS and CPU load |
| AXI Quad SPI | Onboard accelerometer ADXL362, standard SPI, 8 bit, about 3 MHz (ratio 16 x 2) |

## Address map
| Block | Base address | Range |
| --- | --- | --- |
| Local memory (code and data) | 0x0000_0000 | 128 KB |
| GPIO 0 (buttons, LEDs) | 0x4000_0000 | 64 KB |
| GPIO 1 (switches) | 0x4001_0000 | 64 KB |
| UART Lite | 0x4060_0000 | 64 KB |
| Timer | 0x41C0_0000 | 64 KB |
| Quad SPI (accelerometer) | 0x44A0_0000 | 64 KB |
| Display IP | not added yet (week 2) | 256 KB |

In code, use the names from `xparameters.h` instead of typing the numbers.

## Pins
| Signal | Pin |
| --- | --- |
| sys_clock | E3 |
| reset (CPU reset button, active low) | C12 |
| UART rx / tx | C4 / D4 |
| Accelerometer MOSI / MISO / SCLK / CS | F14 / E15 / F15 / D15 |

## Build results (05.12.2026)
- All timing constraints met. WNS +2.202 ns, WHS +0.026 ns.
- 2,707 LUTs (4.3 %), 2,974 registers (2.3 %), 32 block RAM tiles (23.7 %, mostly the 128 KB local memory), 0 DSPs.
- Known harmless warnings: no routable loads (clk_out2 unused until the display IP), missing input/output delays, CFGBVS, LUT drives async reset, unknown CDC (MicroBlaze reset logic).
