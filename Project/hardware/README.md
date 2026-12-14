# Project / hardware

Retro Game Console, Group B4. Hardware platform for the Nexys A7-100T (Vivado 2025.1), with our own display IP.

| File | What it is |
| --- | --- |
| `console_bd.tcl` | Rebuilds the block design `console` (MicroBlaze, clocks, 2 UARTs, GPIO, timer, accelerometer SPI, B4 Display IP) |
| `console_acl.xdc` | Pins for the onboard accelerometer |
| `console_vga.xdc` | Pins for the VGA connector |
| `console_esp32.xdc` | Pins for the Pmod ESP32 UART on Pmod port JA (D18 = our tx, E18 = our rx) |
| `console_v3.xsa` | Hardware platform with bitstream, for Vitis (replaces console_v2.xsa; adds the ESP32 UART at 0x4061_0000, everything else unchanged) |

All other pins come from the Nexys A7 board files. Our display IP is in `../ip/display_ip` (shows up in Vivado as **B4 Display IP**).

The Pmod ESP32 plugs into Pmod port **JA** (top row).

## Rebuild the hardware
1. Vivado 2025.1: create a new RTL project with the board **Nexys A7-100T** (Digilent board files installed).
2. Settings > IP > Repository > **+** > select the `Project/ip` folder of this repo (Vivado should find 1 IP, B4 Display IP).
3. In the Tcl console: `source <path>/console_bd.tcl`
4. Sources: right-click `console.bd` > Create HDL Wrapper > Let Vivado manage.
5. Add `console_acl.xdc`, `console_vga.xdc` and `console_esp32.xdc` as constraints files.
6. Generate Bitstream, then File > Export > Export Hardware (include bitstream).

Address map and details: see `../documentation/Base_Platform_v1.md`. Display IP registers: `../documentation/Register_Map_v1.md` (base address 0x44C0_0000).
