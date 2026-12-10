# B4 Night Run | Single player v3

Software contribution by Muhammad Umer Hayat, Group B4. See [work log](WORK_LOG.md) for build figures and open board checks.

## Rebuild from the team repository

Create b4_platform from ../hardware/console_v2.xsa in Vitis Unified IDE 2025.2. Select microblaze_0 and standalone. Build the platform. Create two empty application components on standalone_microblaze_0. For b4_hello_world import only hello/main.c. For b4_game_console use only the eight files under src. Build separately. Keep the generated linker and CMake files for each component.

## Update an existing Vitis application

1. Back up the current b4_game_console/src folder outside the workspace.
2. Copy the eight files **inside** this package's src into Desktop/B4_ws/b4_game_console/src. Replace the seven matching files and add console.h. Keep the existing UserConfig.cmake, CMakeLists.txt, lscript.ld and all Vitis files. Do not copy tests into Vitis.
3. Keep the four USER_COMPILE_SOURCES entries main.c, game.c, display.c and io.c. Select b4_game_console and Build. Look for b4_game_console.elf and check the new size against the 128 KiB limit. Prior v2 size and build success do not apply to v3.
4. Use the existing b4_platform, standalone_microblaze_0 and console_v2.xsa. Program the Nexys A7-100T with its matching bitstream, connect VGA and open USB serial 115200 8N1 before running. Expect reset bars, then the NIGHT RUN menu.

## Check the hardware first

- Up/down moves the selection. Center opens a page. Go to Hardware Test. Switches mirror to LEDs. Verify decimal button masks center 1, up 2, left 4, right 8, down 16. Center returns immediately. If different adapt the raw key mapping in read_input. Check the ADXL status, tilt slowly and note which axis changes. UART diagnostics print five times per second on this page or when video fails. SPI -1 means timeout and -2 means unexpected ID. On failure buttons still work. Restart to retry SPI.
- In Settings use up/down to select a row and left/right to change it. Select OFF, X, -X, Y or -Y. Pick the sign giving increasing values on right tilt. Center returns. Start Games with the board level and steady. Each start or retry samples the neutral pose. Filtered tilt above 180 raw counts changes one lane. Return within 75 counts for three updates before tilting again. Left/right also move one lane per press.
- Dodge cars. PASS counts overtakes. Six scrolling pixels equal one virtual metre. Down returns home. After a collision press center to retry. System Info shows the longest distance since reset.
- FPS is completed update/render loops over elapsed AXI timer time, refreshed roughly once a second. Initial zero is normal. The 25 MHz VGA timing supports about 59.5 Hz. Actual performance needs measurement. Missed refreshes slow gameplay. Full screen transitions may tear on the single write-only buffer. Check repeated runs in both difficulties. If needed benchmark -O2 after the first successful build.

## Offline desktop preview

Download the repository and open preview/B4_Night_Run.html locally in Chrome or Edge. Use Enter to select, arrows to navigate and steer, A/D for tilt, Down to leave a race and Space to pause. This JavaScript preview uses simulated inputs and browser timing.

## Host tests

From Project/software run sh tests/check.sh with GCC and UBSan on Linux. Tests cover game logic, rendering, simulated registers and the board loop. Remove local test executables and raw framebuffer captures before committing. Keep tests outside the Vitis application.
