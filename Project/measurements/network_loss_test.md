# Network test with packet loss (mock console)

## Setup
- Mock console: `py mock_console.py --loss 0.15` (drops about 15 % of the datagrams sent from the console to the handheld).
- Handheld app: `py handheld.py --name Jaleel` (Pygame, Packet Format v1, UDP 127.0.0.1:4210).
- Both ran on one Windows laptop, Python 3.13, Pygame 2.6.1. No ESP32, Nexys or real handheld was involved.

## Results
| Check | Result |
|---|---|
| Handheld connects to the mock and shows the race (road, traffic, own car marked P1) | Pass |
| Car moves and the score keeps going up with 15 % loss | Pass |
| Handheld freezes or loses the connection during the run | No |
| Mock restarted while the handheld is open: handheld rejoins by itself | Pass |

## Notes
- The mock does not simulate collisions, so driving into other cars has no effect here. Crash and restart behaviour has to be checked on the real board (see demo_checklist.md).
- This test does not measure wireless timing or input latency. It only shows that the app copes with lost packets and with a console restart.
