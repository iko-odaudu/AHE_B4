# B4 | Working notes for the final report

## Umer | 10 December 2026

**Task.** Prepare the single-player console software and hardware checks for the Nexys A7-100T.

**Method.** Built b4_platform from console_v2.xsa in Vitis 2025.2 with standalone_microblaze_0. Built b4_hello_world. Kept game state and controls in plain C, separate from AXI GPIO, timer, UART, SPI and VGA access. Implemented byte pixels, packed 32-bit fills, version check and vblank polling. Added a software car renderer, menu, tilt calibration, distance, pass score and timer-based FPS in v3.

**Issue and fix.** The game configuration failed while CMake looked for lscript_mb.ld.in. UserConfig.cmake showed 0 KB. Restoring settings from the working Hello World component and listing main.c, io.c, display.c and game.c produced a successful v2 build. An older error still appeared in Problems. The later output explicitly showed the linked ELF. Keep the existing linker file and build settings.

**Evidence.** User screenshots show a successful platform, a Hello World section total of 10000 bytes, and the earlier v2 game section total of 17320 bytes. The latter is not a v3 measurement. V3 host checks passed with simulated registers, including GPIO, SPI, timer rollover, VGA bounds, menu, tilt, collisions and scoring. The preview RGB bridge passed. A standalone C STATE fixture decoded correctly in Python. Physical UART, VGA, control mapping, tilt direction, FPS and load remain unverified.

**Next.** Check the two remaining Problems entries against the current build. Save serial traces, an actual monitor photo and input masks. Review Jaleel's test results. Defer live multiplayer until the bridge is available.

## V3 build evidence | 10 December 2026, 14:01:28

Vitis 2025.2 compiled game.c, main.c, io.c and display.c for standalone_microblaze_0 and linked b4_game_console.elf successfully. The screenshot reports text 23,532 bytes, data 192 bytes and BSS 3,524 bytes. Their total is 27,248 bytes (0x6A70), 20.8% of 128 KiB and 9,928 bytes above v2. These figures do not establish peak runtime memory use. Two Problems entries remain visible but their details are collapsed. Hardware results remain pending.

## Desktop preview

Windows rejected the experimental DLL with error 0xc000007b. The replacement offline HTML preview uses JavaScript. An automated comparison with the C renderer matched 1,200 simulated frames. Real browser and board performance still need testing.

AI assistance was used for implementation, debugging, test preparation and documentation. Results above distinguish laptop checks from Vitis build evidence and pending hardware checks.
