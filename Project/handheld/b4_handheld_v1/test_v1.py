"""Fixed byte vectors and deterministic loopback tests for the shipped entry points."""
import socket
import unittest

from mock_console import MockConsole
from protocol import (INPUT, STATE, HELLO, WELCOME, PLAYERS, MAX_FRAME, decode, frame,
                      hello, input_packet, newer16, players, state_packet, welcome)
from transport import Client


HEX_STATE = bytes.fromhex("A5 02 16 34 12 02 A5 3F 01 EF 00 A5 00 20 00 23 01 56 04 01 02 01 03 00 A5 15")


class ByteVectors(unittest.TestCase):
    def test_six_byte_hello_name_and_bounds(self):
        data = bytes.fromhex("A5 03 06 52 47 43 75 62 65 21")
        self.assertEqual(hello("RGCube"), data)
        self.assertEqual(decode(data), (HELLO, "RGCube"))
        self.assertEqual(hello("é" * 8)[2], 16)
        with self.assertRaises(ValueError):
            hello("é" * 9)

    def test_welcome_and_players(self):
        self.assertEqual(welcome(1), bytes.fromhex("A5 04 01 01 04"))
        self.assertEqual(decode(welcome(2)), (WELCOME, 2))
        self.assertEqual(players(3), bytes.fromhex("A5 05 01 03 07"))
        self.assertEqual(decode(players(0)), (PLAYERS, 0))

    def test_signed_steering_and_marker_inside_payload(self):
        data = bytes.fromhex("A5 01 05 02 9C 64 3C A5 67")
        self.assertEqual(input_packet(2, -100, 100, 60, 0xA5), data)
        self.assertEqual(decode(data), (INPUT, (2, -100, 100, 60, 0xA5)))
        self.assertIsNone(decode(frame(INPUT, bytes.fromhex("02 9B 64 00 00"))))
        self.assertIsNone(decode(frame(INPUT, bytes.fromhex("02 01 65 00 00"))))

    def test_state_little_endian_and_marker_inside_payload(self):
        self.assertEqual(state_packet(0x1234, 2, 0xA5, (319, 239, 0x123),
                                      (165, 32, 0x456), [(258, 3, 0xA5)]), HEX_STATE)
        kind, state = decode(HEX_STATE)
        self.assertEqual((kind, state["tick"], state["game_state"], state["road_scroll"]),
                         (STATE, 0x1234, 2, 165))
        self.assertEqual(state["cars"][0], {"id": 1, "x": 1, "y": 1, "score": 291})
        self.assertEqual(state["cars"][1]["score"], 1110)
        self.assertAlmostEqual(state["traffic"][0]["x"], 258/319)
        self.assertEqual(state["traffic"][0]["type"], 165)

    def test_maximum_frame_and_malformed_packets(self):
        max_state = state_packet(65535, 3, 239, (0, 0, 0), (319, 239, 65535), [(0, 0, 1)] * 6)
        self.assertEqual(len(max_state), MAX_FRAME)
        self.assertEqual(len(decode(max_state)[1]["traffic"]), 6)
        changed = bytearray(max_state)
        changed[-1] ^= 1
        for bad in (b"", max_state[:-1], max_state + b"\x00", changed, b"\xA5\xFF\x00\xFF",
                    frame(STATE, HEX_STATE[3:19] + bytes([6]) + HEX_STATE[20:-1])):
            self.assertIsNone(decode(bad))

    def test_wraparound(self):
        self.assertTrue(newer16(0, 65535))
        self.assertFalse(newer16(65535, 0))
        self.assertFalse(newer16(7, 7))


class Loopback(unittest.TestCase):
    def setUp(self):
        self.now = 10.0
        self.mock = MockConsole(port=0)
        self.clients = []

    def tearDown(self):
        for c in self.clients:
            c.close()
        self.mock.close()

    def join(self, name):
        c = Client(*self.mock.address, name, clock=lambda: self.now)
        self.clients.append(c)
        return c

    def advance(self, inputs, frames=1):
        for _ in range(frames):
            for c, values in zip(self.clients, inputs):
                c.step(*values)
            self.mock.step(self.now)
            self.now += 1/60

    def test_two_player_round_trip_and_console_only_roster(self):
        left, right = self.join("Muji"), self.join("Deck")
        self.advance([(0, 0, 0, 0)] * 2, 5)
        self.assertEqual((left.player, right.player), (1, 2))
        self.assertEqual(decode(self.mock.console_players_packet), (PLAYERS, 3))
        self.advance([(-100, 100, 0, 0x41), (100, 0, 100, 0x82)], 40)
        a, b = left.state["cars"]
        self.assertLess(a["x"], .36)
        self.assertGreater(b["x"], .64)
        self.assertGreater(a["score"], b["score"])
        self.assertEqual(left.state["cars"], right.state["cars"])
        self.assertEqual(left.state["game_state"], 2)
        self.assertGreater(left.state["road_scroll"], 0)
        self.assertEqual(self.mock.drivers[left.sock.getsockname()].buttons, 0x41)
        self.assertEqual(self.mock.drivers[right.sock.getsockname()].buttons, 0x82)

    def test_input_attempts_at_60hz_while_state_is_available(self):
        c = self.join("Rate")
        idle = (0, 0, 0, 0)
        self.advance([idle], 4)
        sent = []
        original = c._send

        def capture(data):
            if decode(data)[0] == INPUT:
                sent.append(self.now)
            original(data)
        c._send = capture
        self.advance([idle], 60)
        self.assertEqual(len(sent), 60)
        self.assertAlmostEqual(sent[-1] - sent[0], 59/60, places=5)

    def test_udp_has_welcome_and_state_but_never_players(self):
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as handheld:
            handheld.settimeout(.03)
            handheld.sendto(hello("Peek"), self.mock.address)
            self.mock.step(self.now)
            self.assertEqual(decode(handheld.recv(MAX_FRAME)), (WELCOME, 1))
            self.assertEqual(decode(handheld.recv(MAX_FRAME))[0], STATE)
            with self.assertRaises(TimeoutError):
                handheld.recv(MAX_FRAME)
        self.assertEqual(decode(self.mock.console_players_packet), (PLAYERS, 1))

    def test_restart_after_state_timeout(self):
        c = self.join("Replay")
        self.advance([(0, 0, 0, 0)], 8)
        self.assertEqual(c.status, "Live")
        port = self.mock.address[1]
        self.mock.close()
        self.now += 1.1
        c.step(0, 0, 0, 0)
        self.assertEqual(c.status, "Connection lost; rejoining")
        self.assertIsNone(c.state)
        self.mock = MockConsole(port=port)
        self.advance([(0, 0, 0, 0)], 38)
        self.assertEqual(c.status, "Live")
        self.assertEqual(c.player, 1)

    def test_old_state_cannot_move_screen_backward(self):
        c = self.join("Order")
        self.advance([(0, 0, 0, 0)], 5)
        c.step(0, 0, 0, 0)
        snapshot = c.state
        self.mock.sock.sendto(state_packet(0, 0, 0, (0, 0, 0), (0, 0, 0), []),
                              c.sock.getsockname())
        c.step(0, 0, 0, 0)
        self.assertEqual(c.state, snapshot)

    def test_wrong_address_and_wrong_slot_do_not_control_driver(self):
        c = self.join("Bound")
        self.advance([(0, 0, 0, 0)], 4)
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as unknown:
            unknown.sendto(input_packet(1, 100, 100, 0, 1), self.mock.address)
        c.sock.send(input_packet(2, 100, 100, 0, 1))
        self.mock.step(self.now)
        self.assertEqual(self.mock.drivers[c.sock.getsockname()].steer, 0)

    def test_lost_welcome_and_two_second_expiry(self):
        c = self.join("Retry")
        self.mock.loss = 1
        self.advance([(0, 0, 0, 0)], 30)
        self.assertIsNone(c.player)
        self.mock.loss = 0
        self.advance([(100, 100, 0, 1)], 20)
        self.assertEqual(c.status, "Live")
        d = self.mock.drivers[c.sock.getsockname()]
        self.assertEqual(d.steer, 100)
        self.mock.step(self.now + .30)
        self.assertEqual((d.steer, d.throttle, d.brake, d.buttons), (0, 0, 0, 0))
        self.mock.step(self.now + 2.01)
        self.assertFalse(self.mock.drivers)
        self.assertEqual(decode(self.mock.console_players_packet), (PLAYERS, 0))


if __name__ == "__main__":
    unittest.main()
