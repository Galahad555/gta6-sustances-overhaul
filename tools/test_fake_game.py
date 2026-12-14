"""Run the built mod against a tiny fake game and check the main behaviours.

Usage: python tools/test_fake_game.py   (needs: pip install lupa)
The real game is not involved: natives are answered by this file.
"""
import pathlib
import sys
from lupa import lua51

ROOT = pathlib.Path(__file__).resolve().parent.parent
BUNDLE = (ROOT / "dist" / "scripts" / "substances_overhaul.luau").read_text(encoding="utf-8")

PED = "PEDHANDLE0000001"


class Game:
    def __init__(self):
        self.timer = 0
        self.health = 200
        self.focus = 50.0
        self.aiming = False
        self.calls = []
        self.logs = []
        self.keys_pressed = set()
        self.keys_down = set()

    def native(self, name, sig, *args):
        self.calls.append((name, args))
        if name == "PLAYER::PLAYER_PED_ID":
            return PED
        if name == "PLAYER::GET_PLAYER_INDEX":
            return 0
        if name == "PLAYER::IS_PLAYER_DEAD":
            return False
        if name == "PLAYER::IS_PLAYER_FREE_AIMING":
            return self.aiming
        if name == "MISC::GET_GAME_TIMER":
            return self.timer
        if name == "ENTITY::GET_ENTITY_HEALTH":
            return self.health
        if name == "ENTITY::SET_ENTITY_HEALTH":
            self.health = args[1]
            return None
        if name == "0xA062B76B21937A68":  # focus enabled
            return True
        if name == "0xCB46515410D66217":  # focus get
            return self.focus
        if name == "0x8C63A2329E25363C":  # focus change
            self.focus = max(0.0, min(100.0, self.focus + args[2]))
            return None
        return None

    def count(self, name):
        return sum(1 for n, _ in self.calls if n == name)


def make_runtime(game):
    L = lua51.LuaRuntime(unpack_returned_tuples=True)
    G = L.globals()
    storage = {}
    ticks, unloads, huds, timers = [], [], [], []

    def native_call(name, sig, *args):
        return game.native(name, sig, *args)

    def log(msg):
        game.logs.append(str(msg))

    vise = L.eval("{}")
    vise.log = log
    vise.on_tick = lambda f: ticks.append(f)
    vise.on_unload = lambda f: unloads.append(f)
    nat = L.eval("{}")
    nat.call = L.eval("function(f) return function(...) return f(...) end end")(native_call)
    nat.available = lambda: True
    nat.handle_valid = lambda h: isinstance(h, str) and len(h) > 0
    vise.native = nat
    st = L.eval("{}")
    st.get = lambda k: storage.get(k)
    st.set = lambda k, v: storage.__setitem__(k, v) or True
    vise.storage = st
    inp = L.eval("{}")
    inp.just_pressed = lambda k: k in game.keys_pressed
    inp.is_down = lambda k: k in game.keys_down
    vise.input = inp
    ev = L.eval("{}")
    ev.emit = lambda *a: 0
    ev.on = lambda *a: 1
    vise.events = ev
    tm = L.eval("{}")
    tm.after = lambda ms, f: timers.append(f) or 1
    vise.timer = tm
    ui = L.eval("{}")
    ui.on_hud = lambda f: huds.append(f)
    ui.viewport_size = lambda: (1920, 1080)
    ui.draw_rect = lambda *a: None
    ui.draw_text = lambda *a: None
    vise.ui = ui
    G.vise = vise
    L.execute(BUNDLE)
    return L, ticks, huds, storage


def step(game, ticks, ms=100):
    game.timer += ms
    for f in ticks:
        f(ms / 1000)
    game.keys_pressed.clear()


failures = 0


def check(cond, msg):
    global failures
    print(("PASS " if cond else "FAIL ") + msg)
    if not cond:
        failures += 1


def main():
    g = Game()
    L, ticks, huds, storage = make_runtime(g)
    check(len(ticks) == 1, "registers one tick handler")
    for _ in range(20):
        step(g, ticks)

    # The game's cigarette: Focus +8 and health -10 in the same tick.
    g.focus += 8
    g.health -= 10
    step(g, ticks)
    check(any("cigarette (game)" in s for s in g.logs), "detects the game's cigarette")
    check(g.health >= 198, f"gives back most of the health loss (health now {g.health})")
    check(g.count("0x21568C7116B0B85B") >= 1, "turns on Focus boost during the buzz")

    # Focus drains 1 per tick while buzzing: the mod should slow it down.
    start = g.focus
    for _ in range(10):
        g.focus -= 1.0
        step(g, ticks)
    lost = start - g.focus
    check(5.0 < lost < 9.0, f"Focus drains slower while buzzing (lost {lost:.1f} of 10)")

    # No double detection from the same smoke.
    for _ in range(50):
        step(g, ticks)
    check(sum("cigarette (game)" in s for s in g.logs) == 1, "counts that cigarette only once")

    # Build a habit with the test key: 15 cigarettes 8 minutes apart.
    for _ in range(15):
        g.keys_pressed.add("HOME")
        step(g, ticks)
        for _ in range(8 * 60):
            step(g, ticks, 1000)
    # Then stop for 45 minutes.
    for _ in range(45 * 60):
        step(g, ticks, 1000)
    check(any("-> withdrawal" in s for s in g.logs), "reaches withdrawal after quitting")

    # Aiming in withdrawal shakes the camera with HAND_SHAKE.
    g.aiming = True
    g.calls.clear()
    step(g, ticks)
    shakes = [a for n, a in g.calls if n == "CAMERA::SHAKE_GAMEPLAY_CAM"]
    check(any(a[0] == 0xEC6AA82D for a in shakes), "hands shake while aiming in withdrawal")
    g.aiming = False
    g.calls.clear()
    step(g, ticks)
    check(g.count("CAMERA::STOP_GAMEPLAY_CAM_SHAKING") >= 1, "shake stops when you stop aiming")

    # Focus drains faster in withdrawal and does not refill by itself.
    g.focus = 60.0
    step(g, ticks)
    start = g.focus
    for _ in range(10):
        g.focus -= 1.0
        step(g, ticks)
    lost = start - g.focus
    check(lost > 14, f"Focus drains faster in withdrawal (lost {lost:.1f} of 10)")
    start = g.focus
    for _ in range(10):
        g.focus += 0.5
        step(g, ticks)
    check(abs(g.focus - start) < 0.01, "Focus does not refill by itself in withdrawal")

    # Smoking ends withdrawal.
    g.keys_pressed.add("HOME")
    step(g, ticks)
    for _ in range(30):
        step(g, ticks, 1000)
    check(any("withdrawal -> " in s for s in g.logs), "smoking pulls you out of withdrawal")

    # Saves state.
    for _ in range(20):
        step(g, ticks, 1000)
    check("state" in storage, "saves progress with vise.storage")

    # HUD callback runs without errors.
    try:
        L.globals().vise  # keep alive
        for h in huds:
            h()
        check(True, "HUD draws without errors")
    except Exception as e:  # noqa: BLE001
        check(False, f"HUD draws without errors ({e})")

    errors = [s for s in g.logs if "error" in s.lower()]
    check(not errors, "no errors in the log" + (f": {errors[:2]}" if errors else ""))
    print(f"\n{failures} failures")
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
