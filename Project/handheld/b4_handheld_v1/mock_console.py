"""Laptop stand-in for the B4 ESP32 plus Nexys console, using the real v1 bytes."""
import argparse
from dataclasses import dataclass
import random
import socket
import time

from protocol import HZ, HELLO, INPUT, MAX_FRAME, PORT, WIDTH, HEIGHT, decode, players, state_packet, welcome


@dataclass
class Driver:
    number: int
    name: str
    seen: float
    x: float
    last_input: float = -1.
    steer: int = 0
    throttle: int = 0
    brake: int = 0
    buttons: int = 0
    speed: float = 22.
    distance: float = 0.


class MockConsole:
    def __init__(self, bind="127.0.0.1", port=PORT, loss=0., verbose=False):
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        try:
            self.sock.bind((bind, port))
            self.sock.setblocking(False)
        except OSError:
            self.sock.close()
            raise
        self.address = self.sock.getsockname()
        self.drivers = {}
        self.tick = 0
        self.scroll = 0.
        self.loss, self.verbose = loss, verbose
        self.rng = random.Random(4210)
        self.console_players_packet = players(0)
        self.game_state = 2

    def _send(self, address, data):
        if self.loss and self.rng.random() < self.loss:
            return
        try:
            self.sock.sendto(data, address)
        except OSError:
            pass

    def _roster(self):
        mask = sum(1 << (d.number - 1) for d in self.drivers.values())
        # This is the frame the in-process ESP32 stand-in would send to its
        # console. PLAYERS never goes out over UDP to handhelds.
        self.console_players_packet = players(mask)
        if self.verbose:
            print(f"ESP32 -> console PLAYERS = {mask:02b}", flush=True)

    def _receive(self, now):
        for _ in range(128):
            try:
                raw, address = self.sock.recvfrom(MAX_FRAME + 1)
            except OSError:
                break
            msg = decode(raw)
            if msg is None:
                continue
            kind, value = msg
            driver = self.drivers.get(address)
            if kind == HELLO:
                if driver is None:
                    used = {d.number for d in self.drivers.values()}
                    number = next((i for i in (1, 2) if i not in used), None)
                    if number is None:
                        continue
                    driver = Driver(number, value, now, .36 if number == 1 else .64)
                    self.drivers[address] = driver
                    if self.verbose:
                        print(f"P{number} joined: {value!r} ({address[0]}:{address[1]})", flush=True)
                    self._roster()
                driver.seen = now
                self._send(address, welcome(driver.number))
            elif kind == INPUT and driver is not None:
                number, steer, throttle, brake, buttons = value
                if number != driver.number:
                    continue
                if self.verbose and (steer, throttle, brake, buttons) != (
                        driver.steer, driver.throttle, driver.brake, driver.buttons):
                    print(f"P{number} INPUT steer={steer:+4d} throttle={throttle:3d} "
                          f"brake={brake:3d} buttons=0x{buttons:02X}", flush=True)
                driver.steer, driver.throttle, driver.brake, driver.buttons = steer, throttle, brake, buttons
                driver.seen = driver.last_input = now

    def step(self, now):
        left = [addr for addr, d in self.drivers.items() if now - d.seen >= 2]
        for addr in left:
            d = self.drivers.pop(addr)
            if self.verbose:
                print(f"P{d.number} timed out", flush=True)
        if left:
            self._roster()
        self._receive(now)
        # Both coordinate slots always exist in STATE, even with one handheld.
        cars = {1: (115, 164, 0), 2: (204, 139, 0)}
        for d in self.drivers.values():
            if now - d.last_input >= .25:
                d.steer = d.throttle = d.brake = d.buttons = 0
            target = max(0, 22 + .34 * d.throttle - .22 * d.brake)
            d.speed += (target - d.speed) * .05
            d.x = max(.07, min(.93, d.x + (d.steer / 100) * .62 / HZ))
            d.distance += d.speed / HZ
            cars[d.number] = (round(d.x * (WIDTH - 1)), 164 if d.number == 1 else 139,
                              int(d.distance) % 65536)
        if self.game_state == 2:
            self.scroll = (self.scroll + 1.4) % HEIGHT
        traffic = [(x, int((self.tick / (210 + 32 * i) + .29 * i) % 1 * HEIGHT), i)
                   for i, x in enumerate((55, 160, 265, 160))]
        state = state_packet(self.tick % 65536, self.game_state, int(self.scroll),
                             cars[1], cars[2], traffic)
        for address in self.drivers:
            self._send(address, state)
        self.tick += 1

    def close(self):
        self.sock.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bind", default="127.0.0.1", help="use 0.0.0.0 on a trusted LAN")
    parser.add_argument("--port", type=int, default=PORT)
    parser.add_argument("--loss", type=float, default=0, help="outbound drop fraction, e.g. 0.15")
    parser.add_argument("--mode", type=int, choices=range(4), default=2, help="freeze the displayed game mode")
    parser.add_argument("--quiet", action="store_true")
    args = parser.parse_args()
    if not 0 <= args.loss <= 1 or not 0 <= args.port <= 65535:
        parser.error("Use --loss between 0 and 1 and a valid UDP port.")
    try:
        mock = MockConsole(args.bind, args.port, args.loss, not args.quiet)
    except OSError as err:
        parser.exit(1, f"Could not bind the mock console: {err}\n")
    mock.game_state = args.mode
    print(f"B4 Packet Format v1 mock listening on UDP {mock.address[0]}:{mock.address[1]}", flush=True)
    deadline = time.monotonic()
    try:
        while True:
            mock.step(time.monotonic())
            deadline += 1/HZ
            now = time.monotonic()
            if now - deadline > 1/HZ:
                deadline = now
            time.sleep(max(0, deadline - now))
    except KeyboardInterrupt:
        pass
    finally:
        mock.close()


if __name__ == "__main__":
    main()
