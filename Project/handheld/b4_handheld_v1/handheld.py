"""Landscape Pygame handheld client for B4 Packet Format v1."""
import argparse
import time

import pygame

from transport import Client

W, H = 800, 450
ROAD = pygame.Rect(155, 0, 490, H)
COLORS = ("#65e9c2", "#fc8769", "#f7ce68", "#c89efa", "#7bbcff", "#ee86b1")
STALE_S = 1.0
A, B, START, SELECT, UP, DOWN, LEFT, RIGHT = (1 << bit for bit in range(8))
MODES = {0: "MENU", 1: "COUNTDOWN", 2: "RACE", 3: "GAME OVER"}
TRAFFIC_COLORS = ("#a0a9ba", "#f0ac62", "#cd8fb1", "#83a8b8")


def options():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--host", default="127.0.0.1")
    p.add_argument("--port", type=int, default=4210)
    p.add_argument("--name", default="Handheld")
    p.add_argument("--fullscreen", action="store_true")
    p.add_argument("--frames", type=int, default=0, help="Exit after N frames; 0 runs normally")
    p.add_argument("--joystick", type=int, default=0, help="Joystick device index")
    p.add_argument("--steer-axis", type=int, default=0)
    p.add_argument("--invert-steer", action="store_true")
    p.add_argument("--a-button", "--accelerate-button", type=int, default=0)
    p.add_argument("--b-button", "--brake-button", type=int, default=1)
    p.add_argument("--start-button", type=int, default=7)
    p.add_argument("--select-button", type=int, default=6)
    for direction in ("up", "down", "left", "right"):
        p.add_argument(f"--{direction}-button", type=int, default=-1,
                       help="Optional D-pad button index; -1 disables it (joystick hat still works)")
    p.add_argument("--deadzone", type=float, default=.15)
    p.add_argument("--diagnostics", action="store_true", help="Show live joystick axis and button states")
    a = p.parse_args()
    if not 0 <= a.deadzone < 1:
        p.error("--deadzone must be at least 0 and less than 1")
    if min(a.frames, a.joystick, a.steer_axis, a.a_button, a.b_button, a.start_button, a.select_button) < 0:
        p.error("Frame, joystick, axis and button indices cannot be negative")
    if not 1 <= a.port <= 65535:
        p.error("--port must be 1..65535")
    if min(a.up_button, a.down_button, a.left_button, a.right_button) < -1:
        p.error("Optional D-pad button indices must be -1 or higher")
    return a


def scaled_steer(value, deadzone):
    value = max(-1., min(1., value))
    if abs(value) <= deadzone:
        return 0
    return round(100 * (value - (deadzone if value > 0 else -deadzone)) / (1 - deadzone))


class Controls:
    def __init__(self, args):
        self.args = args
        self.pad = None
        self.checked = 0.0

    def refresh(self):
        try:
            if self.pad is not None and not self.pad.get_init():
                self.pad = None
            if self.pad is None and pygame.joystick.get_count() > self.args.joystick:
                self.pad = pygame.joystick.Joystick(self.args.joystick)
                self.pad.init()
        except pygame.error:
            self.pad = None

    def device_event(self, event):
        if event.type == pygame.JOYDEVICEREMOVED and self.pad is not None:
            try:
                if self.pad.get_instance_id() == event.instance_id:
                    self.pad.quit()
                    self.pad = None
            except pygame.error:
                self.pad = None
        self.checked = 0.0

    def read(self, now):
        if now >= self.checked:
            self.refresh()
            self.checked = now + .5
        a = self.args
        keys = pygame.key.get_pressed()
        left = bool(keys[pygame.K_LEFT] or keys[pygame.K_a])
        right = bool(keys[pygame.K_RIGHT] or keys[pygame.K_d])
        up = bool(keys[pygame.K_UP] or keys[pygame.K_w])
        down = bool(keys[pygame.K_DOWN] or keys[pygame.K_s])
        key_dir = left or right
        a_face, b_face = bool(keys[pygame.K_z]), bool(keys[pygame.K_x])
        start, select = bool(keys[pygame.K_RETURN] or keys[pygame.K_KP_ENTER]), bool(keys[pygame.K_BACKSPACE])
        axis = 0
        note = "KEYBOARD  |  ARROWS / WASD"
        detail = "Z: A  •  X: B  •  Enter: Start  •  Backspace: Select"
        if self.pad is not None:
            try:
                pad = self.pad
                axes, buttons = pad.get_numaxes(), pad.get_numbuttons()

                def pressed(index):
                    return 0 <= index < buttons and bool(pad.get_button(index))

                if a.steer_axis < axes:
                    value = pad.get_axis(a.steer_axis)
                    axis = scaled_steer(-value if a.invert_steer else value, a.deadzone)
                hats = pad.get_numhats()
                hx, hy = pad.get_hat(0) if hats else (0, 0)
                pad_left, pad_right = hx < 0 or pressed(a.left_button), hx > 0 or pressed(a.right_button)
                pad_up, pad_down = hy > 0 or pressed(a.up_button), hy < 0 or pressed(a.down_button)
                if not key_dir and (pad_left or pad_right):
                    axis = 100 * (int(pad_right) - int(pad_left))
                    if a.invert_steer:
                        axis = -axis
                left, right = left or pad_left, right or pad_right
                up, down = up or pad_up, down or pad_down
                a_face, b_face = a_face or pressed(a.a_button), b_face or pressed(a.b_button)
                start, select = start or pressed(a.start_button), select or pressed(a.select_button)
                note = pad.get_name()[:30].upper() + "  +  KEYS"
                detail = f"{axes} axes / {buttons} buttons | A {a.a_button} | B {a.b_button} | Start {a.start_button} | Select {a.select_button}"
                if a.diagnostics:
                    v = " ".join(f"{i}:{pad.get_axis(i):+.2f}" for i in range(min(axes, 5)))
                    btn = " ".join(str(i) for i in range(buttons) if pad.get_button(i)) or "-"
                    detail = f"AXES {v}   HAT {hx:+d},{hy:+d}   BUTTONS {btn}"
            except pygame.error:
                self.pad = None
        steer = (100 * (int(keys[pygame.K_RIGHT] or keys[pygame.K_d]) -
                        int(keys[pygame.K_LEFT] or keys[pygame.K_a]))) if key_dir else axis
        throttle, brake = 100 * int(a_face or up), 100 * int(b_face or down)
        mask = sum(bit for bit, on in zip((A, B, START, SELECT, UP, DOWN, LEFT, RIGHT),
                                         (a_face, b_face, start, select, up, down, left, right)) if on)
        return steer, throttle, brake, mask, note, detail[:106]

class RaceView:
    def __init__(self):
        self.canvas = pygame.Surface((W, H)).convert()
        self.shade = pygame.Surface((W, H), pygame.SRCALPHA)
        self.shade.fill((6, 11, 24, 164))
        self.fonts = {size: pygame.font.Font(None, size) for size in (17, 19, 24, 32, 54)}

    def label(self, msg, pos, size=19, color="#e2edf0", center=False):
        rendered = self.fonts[size].render(str(msg), True, color)
        rect = rendered.get_rect(center=pos) if center else rendered.get_rect(topleft=pos)
        self.canvas.blit(rendered, rect)

    @staticmethod
    def locate(obj):
        x = max(0., min(1., float(obj["x"])))
        y = max(0., min(1., float(obj["y"])))
        return round(ROAD.left + 18 + x * (ROAD.w - 36)), round(59 + y * (H - 122))

    def car(self, car, color, own=False, traffic=False):
        x, y = self.locate(car)
        w, h = (19, 32) if traffic else (24, 40)
        body = pygame.Rect(0, 0, w, h)
        body.center = x, y
        shadow = body.move(3, 5).inflate(8, 2)
        pygame.draw.rect(self.canvas, "#111820", shadow, border_radius=5)
        for sx in (body.left - 3, body.right - 1):
            for sy in (body.top + 6, body.bottom - 13):
                pygame.draw.rect(self.canvas, "#0b1118", (sx, sy, 5, 8), border_radius=1)
        pygame.draw.rect(self.canvas, color, body, border_radius=5)
        pygame.draw.rect(self.canvas, "#22364b", (body.x + 4, body.y + 8, w - 8, 10), border_radius=2)
        pygame.draw.rect(self.canvas, "#3b4e60", (body.x + 4, body.bottom - 12, w - 8, 6), border_radius=2)
        for sx in (body.x + 4, body.right - 7):
            pygame.draw.rect(self.canvas, "#f7fbef", (sx, body.y + 2, 3, 3))
            pygame.draw.rect(self.canvas, "#eb5c55", (sx, body.bottom - 4, 3, 3))
        if own:
            pygame.draw.polygon(self.canvas, "#fffbea", [(x - 5, body.y - 7), (x + 5, body.y - 7), (x, body.y - 2)])

    def road(self, scroll):
        c = self.canvas
        c.fill("#10282d")
        for y in range(-60, H, 60):
            h = y + int(scroll) % 60
            pygame.draw.rect(c, "#143439", (0, h, W, 27))
        pygame.draw.rect(c, "#272f3a", ROAD)
        for x in (ROAD.left + 1, ROAD.right - 13):
            for y in range(-48, H, 40):
                h = y + int(scroll) % 40
                pygame.draw.rect(c, "#dcdfd5", (x, h, 12, 20))
                pygame.draw.rect(c, "#c65c55", (x, h + 20, 12, 20))
        for x in (ROAD.left + ROAD.w // 3, ROAD.left + ROAD.w * 2 // 3):
            for y in range(-60, H, 60):
                pygame.draw.rect(c, "#7f8994", (x - 2, y + int(scroll) % 60, 4, 27))

    def draw(self, screen, client, scroll, stale, controls):
        steer, throttle, brake, buttons, input_name, detail = controls
        c = self.canvas
        self.road(scroll)
        state = client.state
        cars = state.get("cars", []) if state else []
        for obstacle in (state.get("traffic", []) if state else []):
            self.car(obstacle, TRAFFIC_COLORS[obstacle.get("type", 0) % len(TRAFFIC_COLORS)], traffic=True)
        for car in sorted(cars, key=lambda car: car["id"] == client.player):
            cid = car["id"]
            self.car(car, COLORS[cid % len(COLORS)], cid == client.player)
        pygame.draw.rect(c, "#111c2a", (0, 0, W, 47))
        pygame.draw.rect(c, "#254656", (0, 46, W, 1))
        self.label("B4 / RETRO RACE", (15, 11), 32, "#65e9c2")
        self.label(MODES.get(state["game_state"], "UNKNOWN") if state else "SEARCHING",
                   (W - 72, 24), 19, "#a6c3ce", center=True)
        self.label(f"SCORE {next((p['score'] for p in cars if p['id'] == client.player), 0):.0f}", (W // 2, 24), 24, center=True)
        for i, car in enumerate(sorted(cars, key=lambda q: q["score"], reverse=True)[:8]):
            x, y = 16, 68 + i * 27
            col = COLORS[car["id"] % len(COLORS)]
            pygame.draw.rect(c, col, (x, y + 3, 5, 13))
            self.label(f"{i + 1}  P{car['id']}" + ("  YOU" if car["id"] == client.player else ""), (x + 11, y), 19)
        self.label("STEER", (717, 80), center=True)
        pygame.draw.line(c, "#465e64", (666, 102), (768, 102), 4)
        pygame.draw.circle(c, "#65e9c2", (717 + round(47 * steer / 100), 102), 6)
        self.label("GO" if throttle else "go", (689, 124), color="#65e9c2" if throttle else "#a6c3ce", center=True)
        self.label("BRAKE" if brake else "brake", (743, 124), color="#ff9d8b" if brake else "#a6c3ce", center=True)
        pygame.draw.rect(c, "#111c2a", (0, H - 48, W, 48))
        self.label(input_name, (15, H - 42), 17, "#c2dfe5")
        self.label(detail, (15, H - 22), 17, "#a6c3ce")
        self.label(f"{buttons:02X}", (W - 32, H - 31), 19, "#a6c3ce")
        if stale:
            c.blit(self.shade, (0, 0))
            pygame.draw.rect(c, "#172637", (160, 155, 480, 122), border_radius=13)
            self.label("NO FRESH RACE STATE" if state else "WAITING FOR THE RACE", (W // 2, 183), 32, "#f7ce68", center=True)
            self.label(str(client.status)[:70], (W // 2, 218), center=True)
            self.label("Inputs are neutral until a new snapshot arrives.", (W // 2, 247), 17, "#a6c3ce", center=True)
        sw, sh = screen.get_size()
        scale = min(sw / W, sh / H)
        size = (max(1, round(W * scale)), max(1, round(H * scale)))
        screen.fill("#08121d")
        screen.blit(pygame.transform.smoothscale(c, size), ((sw - size[0]) // 2, (sh - size[1]) // 2))
        pygame.display.flip()


def main():
    args = options()
    client = None
    try:
        pygame.display.init()
        pygame.font.init()
        pygame.joystick.init()
        mode = pygame.FULLSCREEN if args.fullscreen else pygame.RESIZABLE
        screen = pygame.display.set_mode((0, 0) if args.fullscreen else (W, H), mode)
        pygame.display.set_caption("B4 Retro Race")
        client = Client(args.host, args.port, args.name)
        view, controls, clock = RaceView(), Controls(args), pygame.time.Clock()
        last_tick = None
        last_received = float("-inf")
        frames = 0
        while not args.frames or frames < args.frames:
            for event in pygame.event.get():
                if event.type == pygame.QUIT or (event.type == pygame.KEYDOWN and event.key == pygame.K_ESCAPE):
                    return
                if event.type in (pygame.JOYDEVICEADDED, pygame.JOYDEVICEREMOVED):
                    controls.device_event(event)
            now = time.monotonic()
            if client.state is not None and client.state["tick"] != last_tick:
                last_tick = client.state["tick"]
                last_received = now
            stale = client.state is None or now - last_received > STALE_S
            inputs = controls.read(now) if (pygame.key.get_focused() or pygame.display.get_driver() == 'dummy') else (0, 0, 0, 0, "INPUT PAUSED", "Focus the game window to resume inputs.")
            client.step(*(inputs[:4] if not stale else (0, 0, 0, 0)))
            if client.state is not None and client.state["tick"] != last_tick:
                last_tick, last_received, stale = client.state["tick"], now, False
            if client.state is None:
                stale = True
                last_tick = None
            scroll = client.state["road_scroll"] if client.state is not None else 0
            view.draw(screen, client, scroll, stale, inputs)
            frames += 1
            clock.tick(60)
    except (OSError, ValueError, pygame.error) as error:
        raise SystemExit(f"B4 handheld could not run: {error}") from None
    finally:
        if client is not None:
            client.close()
        pygame.quit()


if __name__ == "__main__":
    main()
