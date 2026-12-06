# Project / hardware

Retro Game Console, Group B4. Base hardware platform for the Nexys A7-100T (Vivado 2025.1).

| File | What it is |
| --- | --- |
| `console_bd.tcl` | Rebuilds the block design `console` (MicroBlaze, clocks, UART, GPIO, timer, accelerometer SPI) |
| `console_acl.xdc` | Pins for the onboard accelerometer. All other pins come from the Nexys A7 board files |
| `console_base.xsa` | Hardware platform with bitstream, for Vitis |

## Rebuild the hardware
1. Vivado 2025.1: create a new RTL project with the board **Nexys A7-100T** (Digilent board files installed).
2. In the Tcl console: `source <path>/console_bd.tcl`
3. Sources: right-click `console.bd` > Create HDL Wrapper > Let Vivado manage.
4. Add `console_acl.xdc` as a constraints file.
5. Generate Bitstream, then File > Export > Export Hardware (include bitstream).

Address map and details: see the project documents (Base_Platform_v1).
