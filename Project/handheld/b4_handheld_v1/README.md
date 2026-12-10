# B4 Retro Race | Packet Format v1

This replaces the first JSON-only starter. The Pygame app and the laptop mock now exchange the binary frames specified by Group B4. The handheld sends controls and draws the road, cars, and distance locally. It does not stream video.

## Try it on your laptop

Unzip the archive and open two terminals in the `b4_handheld_v1` folder. Python 3.10+ and Pygame are required. On Windows, use `py` in place of `python` if needed.

**Terminal 1:**
```sh
python mock_console.py
```

**Terminal 2:**
```sh
python -m pip install -r requirements.txt
python handheld.py --name Muji
```

Open another terminal and run `python handheld.py --name SteamDeck` for player 2. Expect two joins in the mock terminal. Your own car is highlighted. Both positions are carried in every STATE packet, but a position alone doesn't tell the handheld whether the other controller is connected. A slot can remain assigned for up to two seconds after you close a client.

- **Left/Right or A/D:** steer; **Up/W:** throttle; **Down/S:** brake.
- **Z / X:** A / B plus throttle / brake respectively. **Enter:** Start. **Backspace:** Select. **Esc:** quit.
- Move the controls and watch the mock log the signed steering, throttle, brake, and button byte separately. In the demo, controls change motion or distance, but they don't change game modes. To test the HUD, restart the mock with `--mode 0` (menu), `1` (countdown), `2` (race, default), or `3` (game over).
- Gamepad defaults: steering axis 0; A/B button indices 0/1; Start/Select 7/6. Run with `--diagnostics` and use the displayed indices to remap, e.g. `--a-button 1 --b-button 0`. Use `--help` for all options.
- Try restarting the mock while the client is open. The client clears stale race state and tries to rejoin. The optional `--loss 0.15` on the mock discards about 15% of server-to-client datagrams for testing.

## Connect a second device

For a laptop mock over trusted home Wi-Fi, start `python mock_console.py --bind 0.0.0.0`, connect both devices to the same network, then on the handheld run:

```sh
python handheld.py --host LAPTOP_IP --name SteamDeck --fullscreen --diagnostics
```

Replace `LAPTOP_IP` with the laptop's Wi-Fi IPv4 address. Allow UDP 4210 only on the trusted private network if your laptop firewall prompts. Do not forward the port to the internet. Use Steam Deck Desktop Mode for the first check. This ZIP is not an Android APK; if the RG Cube is on Android, use the laptop for now and port the UI separately.

## First ESP32 bench check

1. Join the board's `B4-Console` Wi-Fi using the lab credentials. The app does not configure Wi-Fi or store a password. Ask the team for the ESP32 IP or inspect the Wi-Fi gateway; Packet Format v1 does not specify the address.
2. Run `python handheld.py --host ESP32_IP --port 4210 --name Muji --diagnostics`, replacing `ESP32_IP` with the confirmed address. No laptop mock is needed for this part. The app expects one complete frame per UDP datagram and replies from the configured IP and UDP port; verify that with the bridge firmware.
3. Check in order: HELLO gets WELCOME (P1 or P2), STATE arrives and frames advance, then steering moves the assigned board car. On the console side, verify PLAYERS goes to the Nexys over UART only. If the handheld says it is waiting after receiving its slot, check the board is sending STATE and the bridge is forwarding it.
4. Repeat with a second handheld, then disconnect it and verify the console's bit clears after two seconds. Check actual wireless timing and pad mappings on hardware; the software tests do not establish end-to-end latency.

## Wire verification

`protocol.py` handles the `0xA5` start byte, packet type, payload length, little-endian fields and XOR checksum. `transport.py` handles UDP and the 60 Hz input target. `mock_console.py` simulates both bridge and console, including the console-side PLAYERS mask; it does not simulate physical UART. STATE includes both car slots, a 16-bit frame counter, game mode, road scroll, distances, and up to six traffic entries. The app discards malformed datagrams and older frames and handles frame-counter rollover. The mock sends STATE at a 60 Hz target. Neither real packet scheduling nor radio jitter is guaranteed.

```sh
python -m unittest -v
```

Packet examples for cross-checking C or ESP32 code:
- HELLO `RGCube`: `A5 03 06 52 47 43 75 62 65 21`
- WELCOME P1: `A5 04 01 01 04`
- PLAYERS both connected: `A5 05 01 03 07` (bridge to console only)
- INPUT P2, steer −100, throttle 100, brake 60, buttons 0xA5: `A5 01 05 02 9C 64 3C A5 67`

Automated checks cover fixed byte vectors, the 51-byte STATE limit, invalid checksums, marker bytes inside payloads, ordering and rollover, two-client steering, input pacing under a controlled clock, dropped WELCOME retries, and board-mock restarts. Two Pygame clients were also exercised against the UDP mock using SDL's dummy display. Nothing was run on the real ESP32, Nexys, or handheld consoles.
