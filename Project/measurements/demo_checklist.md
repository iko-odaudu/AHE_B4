# Demo checklist (Group B4)

Run through this list before every demo. Tick each line.

## Before power-on
- [ ] Board, monitor (VGA), controller and USB cable connected
- [ ] Latest bitstream loaded and the latest game software running
- [ ] ESP32 on Pmod JA (top row) if the handheld is part of the demo

## Core checks
- [ ] Board boots straight to the menu, with no black screen
- [ ] 1-player race starts and the car follows the board buttons and tilt
- [ ] Crash, then restart works with no freeze
- [ ] 2-player: the handheld joins and the second car moves
- [ ] Handheld unplugged or switched off: the board controls still work
- [ ] FPS is 60 (check on the UART output)
- [ ] UART shows CPU time per frame in the expected range (from the CPU-time measurement)

## After the demo
- [ ] Note anything that failed and tell the group
