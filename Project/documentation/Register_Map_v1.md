# Display IP: Register Map v1

Group B4, Retro Game Console. Owner: Iko. Status: v1, decided by Iko (project lead) on 05.12.2026.

This is the agreement between the hardware (display IP) and the software (console functions). Once the team agrees on it, the hardware and the software can be built in parallel.

## Basic facts

| Item | Value |
| --- | --- |
| Bus | AXI4-Lite, 32-bit data, 18-bit address (256 KB window) |
| Base address | **0x44C0_0000** (set in the Address Editor on 06.12, range 256 KB to 0x44C3_FFFF). Software should use the name from `xparameters.h` (for example `XPAR_B4_DISPLAY_0_BASEADDR`) instead of the number |
| Picture in memory | 320 x 240 pixels, 1 byte per pixel |
| Picture on screen | 640 x 480 at 60 Hz, every pixel shown as 2 x 2 |
| Colour format | RGB332: bits [7:5] red, [4:2] green, [1:0] blue |
| VGA output | 4 bits per colour (Nexys A7). Red and green: top 3 bits plus a copy of the top bit. Blue: 2 bits copied twice |
| Clocks | AXI side 100 MHz, pixel side 25 MHz (Clocking Wizard) |

## Address map (offsets from DISPLAY_BASE)

| Offset | Size | Name | Access | Basic or extra |
| --- | --- | --- | --- | --- |
| 0x00000 | 4 B | CTRL | read/write | Basic |
| 0x00004 | 4 B | STATUS | read only | Basic |
| 0x00008 | 4 B | VERSION | read only | Basic |
| 0x0000C | 4 B | SCROLL_Y | read/write | Extra |
| 0x00010 | 4 B | TRANSPARENT | read/write | Extra (sprites) |
| 0x00040 to 0x0007F | 8 x 8 B | SPRITE_n_POS, SPRITE_n_CTRL | read/write | Extra (sprites) |
| 0x01000 to 0x017FF | 2 KB | Sprite images | write | Extra (sprites) |
| 0x20000 to 0x32BFF | 75 KB | Frame buffer | write (read optional) | Basic |

## Registers

### CTRL (0x00000)
| Bits | Name | Meaning |
| --- | --- | --- |
| 0 | DISPLAY_EN | 1 = show the frame buffer, 0 = black screen (sync still runs) |
| 1 | TEST_PATTERN | 1 = show colour bars instead of the frame buffer (for the first board test) |
| 2 | SPRITES_EN | 1 = draw hardware sprites on top (extra) |
| 31:3 | reserved | write 0 |

Priority: TEST_PATTERN wins over everything. If TEST_PATTERN = 1, colour bars are shown whatever DISPLAY_EN says. If TEST_PATTERN = 0 and DISPLAY_EN = 0, the screen is black.

Reset value: 0x0000_0002, so the first build shows colour bars before any software runs. The software then writes 0x0000_0001 to switch to the frame buffer.

### STATUS (0x00004), read only
| Bits | Name | Meaning |
| --- | --- | --- |
| 0 | IN_VBLANK | 1 while the screen is between frames (lines 480 to 524). Software draws here to avoid tearing |
| 15:1 | reserved | read as 0 |
| 31:16 | FRAME_COUNT | +1 at the start of every frame, wraps at 65535. Used for FPS and timing |

### VERSION (0x00008), read only
| Bits | Meaning |
| --- | --- |
| 31:16 | Fixed ID 0xB4C0 ("B4 console"). If software reads anything else, it is talking to the wrong address |
| 15:0 | Version, 0x0001 for v1 |

Reads as 0xB4C0_0001. The software checks this at start-up.

### SCROLL_Y (0x0000C), extra
| Bits | Meaning |
| --- | --- |
| 7:0 | Vertical offset 0 to 239. The frame buffer is shown starting at this line and wraps around. Moving the road then costs one register write per frame instead of redrawing 75 KB |

### TRANSPARENT (0x00010), extra
| Bits | Meaning |
| --- | --- |
| 7:0 | Sprite pixels with this colour are not drawn. Default 0xE3 (magenta) |

### SPRITE_n_POS (0x00040 + n x 8), n = 0 to 7, extra
| Bits | Meaning |
| --- | --- |
| 9:0 | X position of the top-left corner, signed (-16 to 319), in 320 x 240 coordinates |
| 25:16 | Y position, signed (-16 to 239) |

### SPRITE_n_CTRL (0x00044 + n x 8), extra
| Bits | Meaning |
| --- | --- |
| 0 | ENABLE |
| 3:1 | IMAGE, which of the 8 sprite images to show |

Sprite 0 is drawn on top of sprite 1, and so on.

## Memory windows

### Frame buffer (0x20000 + pixel index)
- Pixel index = y x 320 + x, one byte per pixel, 76,800 bytes.
- Byte writes change one pixel. 32-bit writes change 4 pixels in a row (fast clear and fill).

### Sprite images (0x01000 + image x 256 + y x 16 + x), extra
- 8 images, each 16 x 16 pixels, RGB332, 256 bytes per image.

## VGA timing (640 x 480 at 60 Hz) for the testbench

| | Visible | Front porch | Sync | Back porch | Total |
| --- | --- | --- | --- | --- | --- |
| Horizontal (pixels) | 640 | 16 | 96 | 48 | 800 |
| Vertical (lines) | 480 | 10 | 2 | 33 | 525 |

- Both sync signals are active low.
- hsync low for hcount 656 to 751, vsync low for vcount 490 to 491.
- At 25 MHz one frame takes 800 x 525 / 25 MHz = 16.8 ms, so about 59.5 Hz, which monitors accept.

## Decided (05.12.2026)
1. Colours: 256 colours (RGB332), 1 byte per pixel.
2. Frame buffer: write only for now. The read port stays in the hardware for later (screenshots over UART).
3. Frame sync: software polls STATUS.IN_VBLANK. The vblank interrupt is a later idea.
