"""UDP join, receive and input scheduling without any Pygame dependency."""
import socket
import time

from protocol import HZ, MAX_FRAME, WELCOME, STATE, decode, hello, input_packet, newer16


class Client:
    def __init__(self, host, port, name, *, clock=time.monotonic):
        self.clock = clock
        self.hello = hello(name)
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        try:
            self.sock.connect((host, port))
            self.sock.setblocking(False)
        except (OSError, OverflowError):
            self.sock.close()
            raise
        self._reset("Searching for console")

    def _reset(self, status):
        self.player = self.state = self.last_tick = self.last_link_at = None
        self.next_hello = self.next_input = None
        self.status = status

    def _send(self, packet):
        try:
            self.sock.send(packet)
        except OSError:
            pass  # The peer may not be listening yet; rejoin logic continues.

    def _receive(self, now):
        for _ in range(128):
            try:
                raw = self.sock.recv(MAX_FRAME + 1)
            except OSError:
                break
            packet = decode(raw)
            if packet is None:
                continue
            kind, value = packet
            if kind == WELCOME and self.player is None:
                # A queued or unsolicited WELCOME is not a response to this join.
                if self.next_hello is None:
                    continue
                self.player = value
                self.last_link_at = now
                self.status = "Waiting for race state"
            elif kind == STATE and self.player is not None and newer16(value["tick"], self.last_tick):
                self.state = value
                self.last_tick = value["tick"]
                self.last_link_at = now
                self.status = "Live"

    def step(self, steer, throttle, brake, buttons):
        now = self.clock()
        if self.last_link_at is not None and now - self.last_link_at >= 1:
            self._reset("Connection lost; rejoining")
        self._receive(now)
        if self.player is None:
            if self.next_hello is None or now >= self.next_hello:
                self._send(self.hello)
                self.next_hello = now + .5
            return
        if self.next_input is None or now + .00001 >= self.next_input:
            if self.state is None:
                steer = throttle = brake = buttons = 0
            self._send(input_packet(self.player, steer, throttle, brake, buttons))
            # Hold the 60 Hz phase through small UI jitter; skip rather than burst after stalls.
            deadline = (self.next_input if self.next_input is not None else now) + 1 / HZ
            self.next_input = deadline if deadline > now else now + 1 / HZ

    def close(self):
        if self.player is not None and self.sock.fileno() >= 0:
            self._send(input_packet(self.player, 0, 0, 0, 0))
        self.sock.close()
