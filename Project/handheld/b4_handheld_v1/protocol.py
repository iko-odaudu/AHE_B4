"""Binary codec for the Group B4 Handheld Packet Format v1."""
import struct
from functools import reduce
from operator import xor

PORT, HZ = 4210, 60
START = 0xA5
INPUT, STATE, HELLO, WELCOME, PLAYERS = range(1, 6)
MAX_FRAME = 51
WIDTH, HEIGHT = 320, 240
INPUT_FMT = struct.Struct("<BbBBB")
STATE_FMT = struct.Struct("<HBB6HB")
TRAFFIC_FMT = struct.Struct("<HHB")
LENGTHS = {INPUT: {5}, STATE: set(range(17, 48, 5)), HELLO: set(range(17)),
           WELCOME: {1}, PLAYERS: {1}}


def checksum(data):
    return reduce(xor, data, 0)


def frame(kind, payload):
    if len(payload) not in LENGTHS.get(kind, ()):
        raise ValueError(f"Invalid frame type/length: {kind}, {len(payload)}")
    tail = bytes((kind, len(payload))) + payload
    return bytes((START,)) + tail + bytes((checksum(tail),))


def decode(data):
    """Return one valid UDP frame, or None. Never scan across UDP datagrams."""
    if len(data) < 4 or data[0] != START:
        return None
    kind, length = data[1:3]
    if length not in LENGTHS.get(kind, ()) or len(data) != length + 4:
        return None
    if checksum(data[1:-1]) != data[-1]:
        return None
    payload = data[3:-1]
    if kind == HELLO:
        try:
            return kind, payload.decode("utf-8")
        except UnicodeDecodeError:
            return None
    if kind == WELCOME:
        return (kind, payload[0]) if payload[0] in (1, 2) else None
    if kind == PLAYERS:
        return (kind, payload[0]) if payload[0] <= 3 else None
    if kind == INPUT:
        player, steer, throttle, brake, buttons = INPUT_FMT.unpack(payload)
        if player not in (1, 2) or not -100 <= steer <= 100 or throttle > 100 or brake > 100:
            return None
        return kind, (player, steer, throttle, brake, buttons)

    counter, mode, scroll, x1, y1, x2, y2, d1, d2, count = STATE_FMT.unpack_from(payload)
    if mode > 3 or scroll >= HEIGHT or count > 6 or length != STATE_FMT.size + 5 * count:
        return None

    def point(x, y):
        # No off-screen sentinel is specified. Clip positions for the UI, not on the wire.
        return {"x": min(x, WIDTH - 1) / (WIDTH - 1), "y": min(y, HEIGHT - 1) / (HEIGHT - 1)}

    traffic = [{"type": sprite, **point(x, y)}
               for x, y, sprite in TRAFFIC_FMT.iter_unpack(payload[STATE_FMT.size:])]
    return kind, {"tick": counter, "game_state": mode, "road_scroll": scroll,
                  "cars": [{"id": 1, "score": d1, **point(x1, y1)},
                           {"id": 2, "score": d2, **point(x2, y2)}], "traffic": traffic}


def hello(name):
    payload = name.encode("utf-8")
    if not name or not name.isprintable() or len(payload) > 16:
        raise ValueError("Use a printable device name of 1–16 UTF-8 bytes (ASCII recommended).")
    return frame(HELLO, payload)


def welcome(player):
    if player not in (1, 2):
        raise ValueError("Player must be 1 or 2.")
    return frame(WELCOME, bytes((player,)))


def players(mask):
    if not 0 <= mask <= 3:
        raise ValueError("Players mask must be 0–3.")
    return frame(PLAYERS, bytes((mask,)))


def input_packet(player, steer, throttle, brake, buttons):
    if (player not in (1, 2) or not -100 <= steer <= 100 or not 0 <= throttle <= 100
            or not 0 <= brake <= 100 or not 0 <= buttons <= 255):
        raise ValueError("Invalid INPUT field.")
    return frame(INPUT, INPUT_FMT.pack(player, steer, throttle, brake, buttons))


def state_packet(counter, mode, scroll, car1, car2, traffic):
    if not 0 <= mode <= 3 or not 0 <= scroll < HEIGHT or len(traffic) > 6:
        raise ValueError("Invalid STATE fields.")
    x1, y1, d1 = car1
    x2, y2, d2 = car2
    payload = STATE_FMT.pack(counter, mode, scroll, x1, y1, x2, y2, d1, d2, len(traffic))
    payload += b"".join(TRAFFIC_FMT.pack(*car) for car in traffic)
    return frame(STATE, payload)


def newer16(candidate, previous):
    """Modulo comparison: accept 0 after 65535; reject duplicates/old packets."""
    return previous is None or 0 < (candidate - previous) % 65536 < 32768
