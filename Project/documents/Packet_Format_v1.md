# Handheld Packet Format v1

Group B4, Retro Game Console. Owner: Iko (ESP32 link). Users: Umer (console code), Mujhtaba (handheld app), Jaleel (latency test).

This is the agreement between the console, the ESP32 and the handheld app. Once it is agreed, all three can be built and tested separately.

## Connections

| Link | Settings |
| --- | --- |
| Handhelds to ESP32 | Wi-Fi. The ESP32 creates its own network: SSID `B4-Console`, password `qwerty12345`. UDP port 4210 |
| ESP32 to Nexys A7 | UART on a Pmod port, 115200 baud, 8N1 |

## Frame layout (same on Wi-Fi and UART)

| Byte | Field | Notes |
| --- | --- | --- |
| 0 | START = 0xA5 | Marks the start of a packet |
| 1 | TYPE | See below |
| 2 | LENGTH | Number of payload bytes |
| 3 .. 3+LENGTH-1 | PAYLOAD | Depends on TYPE |
| last | CHECKSUM | XOR of TYPE, LENGTH and all payload bytes |

All numbers with more than one byte are little endian. A packet with a wrong checksum is dropped.

**Getting back in step:** the value 0xA5 can also appear inside a payload. The receiver therefore never trusts a 0xA5 on its own: it reads LENGTH, waits for the whole packet and checks the checksum. If the checksum is wrong, it throws away only the first byte and searches for the next 0xA5. After a few bytes it is back in step. TYPE must also be a known value (0x01 to 0x05), otherwise the same rule applies.

## Packet types

### 0x01 INPUT (handheld to console), 5 bytes, sent 60 times per second
| Byte | Field | Range |
| --- | --- | --- |
| 0 | player | 1 or 2. Set by the ESP32 (first device to join is 1) |
| 1 | steer | int8, -100 (full left) to +100 (full right) |
| 2 | throttle | 0 to 100 |
| 3 | brake | 0 to 100 |
| 4 | buttons | bit 0 A, 1 B, 2 Start, 3 Select, 4 Up, 5 Down, 6 Left, 7 Right |

### 0x02 STATE (console to all handhelds), up to 47 payload bytes, sent once per frame
| Byte | Field | Notes |
| --- | --- | --- |
| 0..1 | frame | Frame counter |
| 2 | game_state | 0 menu, 1 countdown, 2 race, 3 game over |
| 3 | road_scroll | 0 to 239, same as SCROLL_Y |
| 4..5, 6..7 | p1_x, p1_y | Player 1 car, in 320 x 240 screen coordinates |
| 8..9, 10..11 | p2_x, p2_y | Player 2 car |
| 12..13, 14..15 | p1_dist, p2_dist | Distance in metres |
| 16 | traffic_count | 0 to 6 |
| 17.. | traffic[n] | 5 bytes each: x (2), y (2), type (1) |

### 0x03 HELLO (handheld to ESP32), when a handheld joins
Payload: device name as text, up to 16 bytes (for example `SteamDeck`, `RGCube`).

### 0x04 WELCOME (ESP32 to handheld), reply to HELLO
Payload: 1 byte, the player number given to this device.

### 0x05 PLAYERS (ESP32 to console), when a handheld joins or leaves
| Byte | Field | Notes |
| --- | --- | --- |
| 0 | connected | Bit 0 = player 1 connected, bit 1 = player 2 connected |

The console uses this to show who is connected in the console menu and to allow the 2-player mode only when both are there. If no packet arrives for 2 seconds, the ESP32 marks that handheld as gone.

## Data rate check
STATE: 51 bytes with header x 60 = about 3.1 KB/s. INPUT from 2 players: 9 bytes x 120 = about 1.1 KB/s. 115200 baud carries about 11.5 KB/s, so the UART has room to spare.

## Decided (05.12.2026)
1. Up to 6 traffic cars on screen.
2. The console sends only the game state for now. Sound IDs and rumble are later ideas.
3. Wi-Fi: SSID `B4-Console`, password `qwerty12345` (demo network only).
