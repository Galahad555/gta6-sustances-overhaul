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
        self.health = 130
        self.focus = 10.0
        self.language = -1550563088  # what GTA VI returned for English
        self.focus_active = False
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
        if name == "0x8C63A2329E25363C":  # focus change: in the real game only raising works
            if args[2] > 0:
                self.focus = max(0.0, min(100.0, self.focus + args[2]))
            return None
        if name == "0x74C5D2DAF356C98E":  # focus set
            self.focus = max(0.0, min(100.0, args[2]))
            return None
        if name == "PLAYER::IS_SPECIAL_ABILITY_ACTIVE":
            return self.focus_active
        if name == "PLAYER::_SPECIAL_ABILITY_DEACTIVATE":
            self.focus_active = False
            return None
        if name == "LOCALIZATION::GET_CURRENT_LANGUAGE":
            return self.language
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

    # The game's cigarette, as seen in the real log: one puff, ~8 s later
    # eight more puffs ~800 ms apart (-3 health each), then Focus +5.
    start_hp = g.health
    g.health -= 3
    step(g, ticks)
    for _ in range(80):
        step(g, ticks)
    for _ in range(8):
        g.health -= 3
        for _ in range(8):
            step(g, ticks)
    g.focus += 5
    for _ in range(5):
        step(g, ticks)
    lost = start_hp - g.health
    check(any("cigarette (game)" in s for s in g.logs), "detects the game's cigarette")
    check(lost <= 5, f"gives back most of the 27 health the puffs took (lost {lost})")
    check(any("health refund works" in s for s in g.logs), "checks that the health refund works")
    check(g.count("0x21568C7116B0B85B") >= 1, "turns on Focus boost during the buzz")

    # Second cigarette, as in the second real log: irregular gaps (walking),
    # natural regen ticks in the middle, Focus rise ~5 s after the last puff.
    for _ in range(100):
        step(g, ticks)
    start_hp = g.health
    t0 = g.timer
    events = [(0, -3), (4400, -3), (5100, -3), (5750, -3), (8400, -3), (8900, -3), (9400, -3)]
    events += [(9900 + 500 * k, +1) for k in range(7)]
    events += [(14800, -3), (15300, -3), (22100, -3), (26800, "focus")]
    for at, what in events:
        while g.timer - t0 < at:
            step(g, ticks)
        if what == "focus":
            g.focus += 5
        else:
            g.health += what
    for _ in range(20):
        step(g, ticks)
    smokes = sum("cigarette (game)" in s for s in g.logs)
    check(smokes == 2, f"detects a cigarette smoked while walking ({smokes} counted)")
    lost = start_hp - g.health
    check(lost <= 2, f"refunds that one too (net {lost} with +7 regen)")

    # Real damage is never refunded.
    hp = g.health
    g.health -= 40
    for _ in range(40):
        step(g, ticks)
    check(g.health == hp - 40, "does not refund real damage")

    # A short chain of small drops that is not a cigarette is taken back.
    g.focus = 10.0
    step(g, ticks)
    hp = g.health
    for _ in range(3):
        g.health -= 3
        for _ in range(8):
            step(g, ticks)
    for _ in range(110):
        step(g, ticks)
    check(g.health == hp - 9, f"takes back refunds when it was not a cigarette ({hp - g.health} lost)")
    check(sum("cigarette (game)" in s for s in g.logs) == 2, "a short chain is not counted")

    # Focus drains 1 per tick while buzzing: the mod should slow it down.
    g.keys_pressed.add("HOME")
    step(g, ticks)
    g.focus = 60.0
    step(g, ticks)
    start = g.focus
    for _ in range(10):
        g.focus -= 1.0
        step(g, ticks)
    lost = start - g.focus
    check(3.0 < lost < 9.0, f"Focus drains slower while buzzing (lost {lost:.1f} of 10)")

    # No double detection from the same smoke.
    for _ in range(50):
        step(g, ticks)
    check(sum("cigarette (game)" in s for s in g.logs) == 2, "counts each game cigarette only once")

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

    # In withdrawal, Focus cuts out after a few seconds.
    g.focus_active = True
    for _ in range(100):
        step(g, ticks)
    check(not g.focus_active, "Focus cuts out early in withdrawal")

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

    # Spanish game -> Spanish lines.
    g2 = Game()
    g2.language = 4
    L2, ticks2, _, _ = make_runtime(g2)
    step(g2, ticks2)
    g2.keys_pressed.add("HOME")
    step(g2, ticks2)
    spanish = ("Ahh... qué bien que pega.", "Uff, lo necesitaba.")
    check(any(any(x in s for x in spanish) for s in g2.logs), "uses the game's language (Spanish)")

    errors = [s for s in g.logs if "error" in s.lower()]
    check(not errors, "no errors in the log" + (f": {errors[:2]}" if errors else ""))
    print(f"\n{failures} failures")
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
