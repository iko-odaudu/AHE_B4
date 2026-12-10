
# Display IP testbenches (Group B4)

Self-checking VHDL-2008 testbenches for our display IP. Each one prints `RESULT: PASS` (0 errors) or `RESULT: FAIL` at the end of the Questa Transcript.
Simulator: Questa Altera Starter FPGA Edition 2025.2. All five were also re-run in GHDL 4.1 (`--std=08`): all PASS.

## What each testbench checks

| Testbench | Design under test | What it checks | Result |
|---|---|---|---|
| `tb_vga_timing.vhd` | `vga_timing` | Every clock of a full frame: counters 0..799 / 0..524 stepping by 1, hsync low at 656..751, vsync low on lines 490..491, active only in 640 x 480, in_vblank, frame_start only at (0,0). Then a reset in the middle of a frame (line 200, pixel 300) and a clean restart (frame_start every 420000 clocks). | PASS, 0 errors |
| `tb_framebuffer_ram.vhd` | `framebuffer_ram` | 8 tests: starts at zero, word write, byte writes (each byte enable), read-first, 1-clock read latency on both ports, enables, first/last/out-of-range address, all 19200 words written on port A (100 MHz) and read back on port B (25 MHz). | PASS, 0 errors |
| `tb_frame_dump.vhd` | `vga_timing` | Saves one frame (`frame.ppm`) using a colour pattern made in the testbench. Checks exactly 307200 visible pixels. Note: this tests the timing only, the colours are not from our IP. | PASS, 307200 pixels |
| `tb_display_ip_top.vhd` | `display_ip_top` (whole IP) | Over AXI4-Lite: VERSION (0x08) = 0xB4C00001 and read-only, CTRL (0x00) = 0x2 after reset, FRAME_COUNT (STATUS 0x04 bits 31:16) +1 after one frame (16.8 ms), frame buffer (0x20000) word write/read, byte write with wstrb = "0001" changes only byte 0, SCROLL_Y (0x0C) write 37 / read 37. Every response must be OKAY. | PASS, 0 errors |
| `tb_display_ip_frame_dump.vhd` | `display_ip_top` (whole IP) | Saves 2 frames from the real IP outputs vga_r/g/b: `ip_frame1_bars.ppm` (after reset: 10 colour bars of 64 px, white border) and `ip_frame2_fb.ppm` (frame buffer filled over AXI, CTRL = 0x1: top half red, bottom half blue). Every pixel is compared with the expected colour; 307200 pixels per frame. | PASS, 0 errors |

## How to run (Questa)

1. Open Questa, **File > Change Directory...** and pick this folder (`Project/testbenches`).
2. If a simulation is open, type `quit -sim`.
3. Type one command in the Transcript, for example `do run_tb_vga_timing.do`:

| Command | Simulated time | Output |
|---|---|---|
| `do run_tb_vga_timing.do` | about 57 ms | waves + PASS/FAIL |
| `do run_tb_framebuffer_ram.do` | about 1 ms | waves + PASS/FAIL |
| `do run_tb_frame_dump.do` | about 34 ms | `frame.ppm` |
| `do run_tb_display_ip_top.do` | about 17 ms | AXI waves + PASS/FAIL |
| `do run_tb_display_ip_frame_dump.do` | about 67 ms (a few minutes) | `ip_frame1_bars.ppm`, `ip_frame2_fb.ppm` |

4. Look at the end of the Transcript for `errors: 0` and `RESULT: PASS`.

The scripts find the design files by themselves: `../ip/display_ip/src` (repo layout) or `../src` (if the testbenches sit next to a `src` folder). The Transcript prints `Design files from: ...` at the top. The display_ip_top scripts compile in this order: `vga_timing`, `framebuffer_ram`, `display_ip_top`, then the testbench.

PPM files can't be opened on Windows directly: convert them to PNG (for example with GIMP, IrfanView, or Python Pillow).
