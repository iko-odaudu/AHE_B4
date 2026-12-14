# Project / esp32_firmware

Retro Game Console, Group B4. Firmware for the lab's **Pmod ESP32**: the Wi-Fi bridge between the handhelds and the Nexys A7.

```
handhelds <-> Wi-Fi B4-Console (UDP port 4210) <-> Pmod ESP32 <-> UART 115200 <-> Nexys A7 (axi_uartlite_1, Pmod JA)
```

## What it does
- Makes its own Wi-Fi network `B4-Console` (password `qwerty12345`, demo only). The ESP32 is always at **192.168.4.1**.
- HELLO from a handheld: gives it player 1 or 2 and answers WELCOME. A third device is ignored.
- INPUT from a handheld: sets the player number and passes it to the board over the UART.
- STATE from the board: passes it to every connected handheld.
- PLAYERS to the board whenever a handheld joins or leaves (gone after 2 s without a packet).
- Packets as in Packet_Format_v1. On the UART a 0xA5 alone is never trusted: type, length and checksum must fit, otherwise one byte is dropped and it searches again.
- LED LD0 on the Pmod is on while a handheld is connected. Debug text on the J2 header (115200 baud).

## Pins (Pmod ESP32 schematic)
| Pmod J1 pin | ESP32 pin | Use |
| --- | --- | --- |
| 2 | IO16 | UART receive, from the board (JA2, D18) |
| 3 | IO17 | UART send, to the board (JA3, E18) |
| J2 RX / TX | RXD0 / TXD0 | upload and debug text (Pmod USBUART) |

## Build and upload
1. Arduino IDE 2, board package "esp32 by Espressif Systems", board **ESP32 Dev Module**.
2. Open `b4_esp32_bridge/b4_esp32_bridge.ino`, click Verify.
3. Upload (lab): Pmod ESP32 in Pmod port JA of the powered Nexys, SW1 SPI = OFF. Pmod USBUART wired to J2: USBUART pin 3 (TXD) to J2 RX, pin 2 (RXD) to J2 TX, pin 5 (GND) to J2 GND, USBUART VCC not connected. SW1 BOOT = ON, press BTN1, Upload, then BOOT = OFF and press BTN1.
4. Serial Monitor at 115200 shows "B4 bridge ready" and every join and leave.

