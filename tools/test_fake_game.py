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
        self.boosted = False
        self.stamina = 100.0
        self.dead = False
        self.drunk = 0.0
        self.aiming = False
        self.calls = []
        self.model = None
        self.using_item = None
        self.item_id = None         # TASK::GET_ITEM_INTERACTION_ITEM_ID (None = not in this build)
        self.stamina_max = 100.0
        self.prop = None            # the prop in the hand while using an item
        self.prop_model = None
        self.item_hash = None
        self.coords = (0.0, 0.0, 0.0)
        self.cutscene = False
        self.clock = [12, 0]
        self.in_vehicle = False
        self.wallet = None          # None = no money native in this build
        self.rects = []
        self.logs = []
        self.keys_pressed = set()
        self.keys_down = set()
        self.timers = []            # vise.timer.after callbacks: (due, f)
        self.save_gen = 0           # story saves (vise.gameui.save_get / save_set)
        self.save_loaded = None     # our blob in the save that was loaded
        self.save_current = None    # what the next game save would write
        self.save_calls = 0

    def native(self, name, sig, *args):
        self.calls.append((name, args))
        if name == "PLAYER::PLAYER_PED_ID":
            return PED
        if name == "PLAYER::GET_PLAYER_INDEX":
            return 0
        if name == "PLAYER::IS_PLAYER_DEAD":
            return self.dead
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
        if name == "0x74C5D2DAF356C98E":  # focus set: a FRACTION of the bar, as in the real game
            self.focus = max(0.0, min(1.0, args[2])) * self.focus_max()
            return None
        if name == "0x21568C7116B0B85B":  # boost: bigger bar
            self.boosted = bool(args[1])
            self.focus = min(self.focus, self.focus_max())
            return None
        if name == "PED::_GET_PED_STAMINA":
            return self.stamina
        if name == "PLAYER::IS_SPECIAL_ABILITY_ACTIVE":
            return self.focus_active
        if name == "PED::_SET_PED_DRUNKNESS":
            self.drunk = args[2] if args[1] else 0.0
            return None
        if name == "PED::_RESET_PED_DRUNKNESS":
            self.drunk = 0.0
            return None
        if name == "PED::_GET_PED_DRUNK_LEVEL":
            return self.drunk
        if name == "PED::_IS_PED_EFFECTIVELY_DRUNK":
            return self.drunk > 0
        if name == "LOCALIZATION::GET_CURRENT_LANGUAGE":
            return self.language
        if name == "ENTITY::_GET_INVENTORY_HASH_FROM_ENTITY":
            return self.item_hash
        if name == "ENTITY::_IS_ENTITY_IN_ITEM_INTERACTION":
            return self.using_item
        if name == "ENTITY::GET_ENTITY_MODEL":
            if self.prop is not None and args and args[0] == self.prop:
                return self.prop_model
            return self.model
        if name == "PED::_GET_PED_MAX_STAMINA":
            return self.stamina_max
        if name == "TASK::GET_ITEM_INTERACTION_ITEM_ID":
            return self.item_id
        if name == "TASK::_GET_ITEM_INTERACTION_PROP_ENTITY":
            return self.prop
        if name == "ENTITY::GET_ENTITY_COORDS":
            return self.coords
        if name == "ANIMSCENE::_IS_CUTSCENE_PLAYING":
            return self.cutscene
        if name == "CLOCK::GET_CLOCK_HOURS":
            return self.clock[0]
        if name == "CLOCK::GET_CLOCK_MINUTES":
            return self.clock[1]
        if name == "CLOCK::SET_CLOCK_TIME":
            self.clock = [args[0], args[1]]
            return None
        if name == "PED::IS_PED_IN_ANY_VEHICLE":
            return self.in_vehicle
        if name == "VISE::_ADD_CASH":
            if self.wallet is None:
                raise RuntimeError("unknown native")
            self.wallet = max(0, self.wallet + args[1])
            return self.wallet
        if name.startswith("PLAYER::_REGISTER_STANDALONE_INTERACTION"):
            raise RuntimeError("no prompts here")
        return None

    def focus_max(self):
        return 25.0 if self.boosted else 20.0

    def count(self, name):
        return sum(1 for n, _ in self.calls if n == name)


def make_runtime(game, storage=None, release=False, story_saves=False):
    """release=False lets the "test" keys work with the debug panel closed
    (as most checks below press HOME / PAGEUP / INSERT on their own)."""
    L = lua51.LuaRuntime(unpack_returned_tuples=True)
    G = L.globals()
    storage = {} if storage is None else storage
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
    nat.resolve = lambda n: (n == "VISE::_ADD_CASH" and game.wallet is not None) or None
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
    tm.after = lambda ms, f: game.timers.append((game.timer + ms, f)) or 1
    vise.timer = tm
    if story_saves:
        gu = L.eval("{}")

        def save_get(name):
            game.save_calls += 1
            return game.save_gen, game.save_loaded
        def save_set(name, gen, payload):
            if gen != game.save_gen:
                return False, "not_found"
            game.save_current = payload
            return True
        gu.save_get = save_get
        gu.save_set = save_set
        vise.gameui = gu
    ui = L.eval("{}")
    ui.on_hud = lambda f: huds.append(f)
    ui.viewport_size = lambda: (1920, 1080)
    ui.draw_rect = lambda *a: game.rects.append(a)
    ui.draw_text = lambda *a: None
    vise.ui = ui
    G.vise = vise
    code = BUNDLE
    if not release:
        code = code.replace("testKeysNeedPanel = true", "testKeysNeedPanel = false", 1)
    L.execute(code)
    return L, ticks, huds, storage


def step(game, ticks, ms=100):
    game.timer += ms
    due = [t for t in game.timers if t[0] <= game.timer]
    game.timers = [t for t in game.timers if t[0] > game.timer]
    for _, f in due:
        f()
    for f in ticks:
        f(ms / 1000)
    game.keys_pressed.clear()


failures = 0


def check(cond, msg):
    global failures
    print(("PASS " if cond else "FAIL ") + msg)
    if not cond:
        failures += 1


def press(game, ticks, key, ms=100):
    game.keys_pressed.add(key)
    step(game, ticks, ms)


def use_focus(game, ticks, per_tick, n):
    """Hold Focus: the game drains per_tick points every tick."""
    game.focus_active = True
    start = game.focus
    for _ in range(n):
        game.focus = max(0.0, game.focus - per_tick)
        step(game, ticks)
    game.focus_active = False
    return start - game.focus


def main():
    g = Game()
    L, ticks, huds, storage = make_runtime(g)
    check(len(ticks) == 1, "registers one tick handler")
    for _ in range(20):
        step(g, ticks)
    check(any("Focus calibration: full bar = 20.00" in s and "writes OK" in s for s in g.logs),
          "measures the Focus bar (20 points) and checks that writing works")
    check(abs(g.focus - 10.0) < 0.01, f"calibration leaves Focus where it was ({g.focus:.2f})")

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
    check(any("cigarette finished (game)" in s for s in g.logs), "detects the game's cigarette")
    check(lost <= 5, f"gives back most of the 27 health the puffs took (lost {lost})")
    check(any("health refund works" in s for s in g.logs), "checks that the health refund works")
    check(g.count("0x21568C7116B0B85B") == 0, "never touches the player's Focus boost")

    # Second cigarette, as in the second real log: irregular gaps (walking),
    # natural regen ticks in the middle, Focus rise ~5 s after the last puff.
    for _ in range(700):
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
            g.focus = min(g.focus_max(), g.focus + 5)
        else:
            g.health += what
    for _ in range(20):
        step(g, ticks)
    smokes = sum("cigarette finished (game)" in s for s in g.logs)
    check(smokes == 2, f"detects a cigarette smoked while walking ({smokes} counted)")
    lost = start_hp - g.health
    check(lost <= 2, f"refunds that one too (net {lost} with +7 regen)")

    # A slow cigarette with a long pause in the middle (the "I needed that"
    # out of nowhere bug): 5 puffs, a 12 s pause, 3 more puffs, Focus rise.
    for _ in range(700):
        step(g, ticks)
    g.focus = 10.0
    step(g, ticks)
    before = sum("cigarette finished (game)" in s for s in g.logs)
    t0 = g.timer
    events = [(k * 900, -3) for k in range(5)] + [(16000 + k * 900, -3) for k in range(3)] + [(21000, "focus")]
    for at, what in events:
        while g.timer - t0 < at:
            step(g, ticks)
        if what == "focus":
            g.focus = min(g.focus_max(), g.focus + 5)
        else:
            g.health += what
    for _ in range(100):
        step(g, ticks)
    after = sum("cigarette finished (game)" in s for s in g.logs)
    check(after - before == 1, f"a cigarette with a long pause is counted once ({after - before})")
    for _ in range(700):
        step(g, ticks)

    # Two cigarettes back to back: both count.
    before = sum("cigarette finished" in s for s in g.logs)
    for _ in range(2):
        g.focus = 10.0
        step(g, ticks)
        for _ in range(9):
            g.health -= 3
            for _ in range(9):
                step(g, ticks)
        for _ in range(40):
            step(g, ticks)
        g.focus += 5
        for _ in range(5):
            step(g, ticks)
    after = sum("cigarette finished" in s for s in g.logs)
    check(after - before == 2, f"two cigarettes in a row both count ({after - before})")
    for _ in range(1300):
        step(g, ticks)

    # Real damage is never refunded.
    hp = g.health
    g.health -= 40
    for _ in range(40):
        step(g, ticks)
    check(g.health == hp - 40, "does not refund real damage")

    # A couple of puffs and then put it out: the nicotine counts, no "finished".
    step(g, ticks)
    hp = g.health
    for _ in range(3):
        g.health -= 3
        for _ in range(8):
            step(g, ticks)
    for _ in range(1300):
        step(g, ticks)
    check(hp - g.health <= 2, f"puffs give back most of their health ({hp - g.health} lost of 9)")
    check(sum("cigarette finished" in s for s in g.logs) == 5, "3 puffs alone do not count as a finished cigarette")
    check(any("puff 3 (" in s for s in g.logs[-200:]), "each puff is counted")
    check(any("left unfinished after 3 puffs" in s for s in g.logs), "notices the cigarette was put out")

    # THE main feature: while buzzed, Focus drains slower when you use it.
    press(g, ticks, "HOME")
    for _ in range(10):
        step(g, ticks)
    g.focus = 20.0
    step(g, ticks)
    lost = use_focus(g, ticks, 0.5, 10)
    check(1.2 < lost < 3.6, f"Focus drains slower while buzzing (lost {lost:.2f} of 5.0)")

    # Natural refill is untouched while buzzed.
    start = g.focus
    for _ in range(10):
        g.focus += 0.1
        step(g, ticks)
    check(g.focus - start > 0.9, "Focus refills normally while buzzed")

    for _ in range(50):
        step(g, ticks)
    check(sum("cigarette finished" in s for s in g.logs) == 5, "counts each game cigarette only once")

    # The player's own boost turns on (bigger bar): the mod follows it.
    g.boosted = True
    g.focus = 22.0
    step(g, ticks)
    lost = use_focus(g, ticks, 0.5, 10)
    check(any("Focus bar size changed" in s for s in g.logs), "notices when the game's boost changes the bar size")
    check(lost < 4.5, f"still drains slower with the bigger bar (lost {lost:.2f} of 5.0)")
    g.boosted = False
    g.focus = min(g.focus, 20.0)

    # Build a habit with the test key: 15 cigarettes 8 minutes apart, then stop.
    for _ in range(15):
        press(g, ticks, "HOME")
        for _ in range(8 * 60):
            step(g, ticks, 1000)
    for _ in range(45 * 60):
        step(g, ticks, 1000)
    check(any("-> withdrawal" in s for s in g.logs), "reaches withdrawal after quitting")
    check(any(s.startswith("[SubstancesOverhaul] status: withdrawal") for s in g.logs), "logs status lines")

    # Shaky hands all the time in withdrawal, stronger when aiming.
    g.calls.clear()
    step(g, ticks)
    g.aiming = True
    g.calls.clear()
    step(g, ticks)
    amps = [a[0] for n, a in g.calls if n == "CAMERA::SET_GAMEPLAY_CAM_SHAKE_AMPLITUDE"]
    amps += [a[1] for n, a in g.calls if n == "CAMERA::SHAKE_GAMEPLAY_CAM" and a[0] == 0xEC6AA82D]
    check(amps and max(amps) > 0.3, f"hands shake harder while aiming ({amps})")
    g.aiming = False
    g.calls.clear()
    step(g, ticks)
    amps = [a[0] for n, a in g.calls if n == "CAMERA::SET_GAMEPLAY_CAM_SHAKE_AMPLITUDE"]
    check(g.count("CAMERA::STOP_GAMEPLAY_CAM_SHAKING") == 0 and amps and max(amps) < 0.35,
          f"hands keep shaking (softer) when not aiming ({amps})")

    # Focus drains faster in withdrawal and does not refill by itself.
    g.focus = 20.0
    step(g, ticks)
    lost = use_focus(g, ticks, 0.5, 10)
    check(lost > 7, f"Focus drains faster in withdrawal (lost {lost:.2f} of 5.0)")
    check(g.focus_active is False, "never cuts Focus off by itself")
    start = g.focus
    for _ in range(10):
        g.focus += 0.1
        step(g, ticks)
    check(abs(g.focus - start) < 0.01, "Focus does not refill by itself in withdrawal")

    # Smoking ends withdrawal.
    press(g, ticks, "HOME")
    for _ in range(30):
        step(g, ticks, 1000)
    check(any("withdrawal -> " in s for s in g.logs), "smoking pulls you out of withdrawal")

    # ---- debug panel ----
    press(g, ticks, "NUMPAD6")
    check(not any("DEBUG preset" in s for s in g.logs), "number keys do nothing while the panel is closed")
    press(g, ticks, "END")
    check(any("debug panel open" in s for s in g.logs), "END opens the debug panel")
    press(g, ticks, "NUMPAD6")
    for _ in range(10):
        step(g, ticks)
    check(any("DEBUG preset 6 Overdose" in s for s in g.logs), "NUMPAD6 jumps to overdose")
    check(any("-> overdose" in s for s in g.logs), "stage becomes overdose")
    check(g.drunk > 0.5, f"overdose makes you walk drunk (drunk level {g.drunk:.2f})")
    check(any("drunk walk check" in s and "works" in s for s in g.logs), "checks that the drunk walk works")
    g.calls.clear()
    press(g, ticks, "NUMPAD1")
    for _ in range(5):
        step(g, ticks)
    check(g.drunk == 0, "clean preset stops the drunk walk")
    check(any("drunk walk OFF" in s for s in g.logs), "logs drunk walk OFF")
    press(g, ticks, "NUMPAD0")
    check(any("addiction clock frozen" in s for s in g.logs), "NUMPAD0 freezes the clock")
    press(g, ticks, "NUMPAD0")

    # HUD with the panel open draws without errors.
    try:
        for h in huds:
            h()
        check(True, "debug panel draws without errors")
    except Exception as e:  # noqa: BLE001
        check(False, f"debug panel draws without errors ({e})")

    # ---- autotest ----
    press(g, ticks, "NUMPAD4")
    step(g, ticks)
    press(g, ticks, "NUMPAD9")
    g.focus = 20.0
    t_end = g.timer + 15 * 10 * 1000   # 8 nicotine + 6 cocaine steps
    while g.timer < t_end:
        if (g.timer // 1000) % 10 == 3:  # use Focus a bit in every step
            g.focus_active = True
            g.focus = max(0.0, g.focus - 0.2)
        else:
            g.focus_active = False
            g.focus = min(g.focus_max(), g.focus + 0.3)
        step(g, ticks)
    g.focus_active = False
    results = [s for s in g.logs if "AUTOTEST result" in s]
    check(any("AUTOTEST Focus write" in s for s in g.logs), "autotest checks Focus writing")
    check(len(results) == 15 * 3, f"autotest logs every step ({len(results)} lines)")
    check(any("AUTOTEST result 14: cocaine overdose" in s for s in g.logs), "autotest step 14 really is a cocaine overdose")
    check(any("AUTOTEST result 11: cocaine crash" in s for s in g.logs), "autotest step 11 really is the comedown")
    check(any("AUTOTEST done" in s for s in g.logs), "autotest finishes")
    check(all(len(s) <= 255 for s in g.logs), "every log line fits in vise.log (255 chars)")
    step(g, ticks)
    check(any(s.startswith("[SubstancesOverhaul] AUTOTEST result 6: overdose") for s in g.logs),
          "autotest step 6 really is overdose")
    check(any("AUTOTEST result 2: Focus used" in s and "x0." in s for s in g.logs),
          "autotest measures slower Focus drain in the buzz step")

    # Saves state.
    for _ in range(20):
        step(g, ticks, 1000)
    check("state_player" in storage, "saves progress with vise.storage (per character)")

    # Nicotine bar: shows while smoking and during the buzz, then disappears.
    g4 = Game()
    L4, ticks4, huds4, _ = make_runtime(g4)
    for _ in range(20):
        step(g4, ticks4)

    def amber_width():
        g4.rects.clear()
        for h in huds4:
            h()
        amber = [r for r in g4.rects if abs(r[4] - 238 / 255) < 0.01 and r[7] > 0.3]
        return max((r[2] for r in amber), default=0)

    full = 167 - 3
    check(amber_width() == 0, "no nicotine bar before smoking")
    for _ in range(9):
        g4.health -= 3
        for _ in range(8):
            step(g4, ticks4)
    g4.focus += 5
    for _ in range(30):
        step(g4, ticks4)
    w_full = amber_width()
    check(w_full > full * 0.9, f"bar is full when the cigarette ends ({w_full:.0f}px)")
    for _ in range(90):
        step(g4, ticks4, 1000)
    w_mid = amber_width()
    check(0 < w_mid < w_full * 0.7, f"bar drains during the buzz ({w_mid:.0f}px after 1.5 min)")
    for _ in range(240):
        step(g4, ticks4, 1000)
    check(amber_width() == 0, "bar disappears when the buzz is over")

    # The bar sits under the game's visible bars (dynamic HUD).
    def amber_y():
        g4.rects.clear()
        for h in huds4:
            h()
        amber = [r for r in g4.rects if abs(r[4] - 238 / 255) < 0.01 and r[7] > 0.3]
        return min((r[1] for r in amber), default=None)

    press(g4, ticks4, "HOME")
    for _ in range(80):  # 8 s: nothing changing, no game bar on screen
        step(g4, ticks4)
    y0 = amber_y()
    check(y0 is not None and abs(y0 - 29.5) < 1, f"alone on screen it takes the first row (y {y0})")
    press(g4, ticks4, "DOWN")
    for _ in range(20):
        step(g4, ticks4)
    y3 = amber_y()
    check(y3 is not None and abs(y3 - 119.5) < 1, f"after pressing down it moves under the 3 game bars (y {y3})")
    for _ in range(100):
        step(g4, ticks4)
    g4.stamina -= 5
    for _ in range(20):
        step(g4, ticks4)
    y1 = amber_y()
    check(y1 is not None and abs(y1 - 59.5) < 1, f"when only stamina shows, it goes under it (y {y1})")
    for _ in range(100):
        step(g4, ticks4)
    g4.aiming = True
    for _ in range(20):
        step(g4, ticks4)
    ya = amber_y()
    check(ya is not None and abs(ya - 59.5) < 1, f"aiming shows Focus, the bar goes under it (y {ya})")
    g4.aiming = False
    for _ in range(100):
        step(g4, ticks4)
    g4.keys_down.add("TAB")
    for _ in range(20):
        step(g4, ticks4)
    yw = amber_y()
    check(yw is not None and abs(yw - 119.5) < 1, f"the item wheel shows every bar, the bar goes last (y {yw})")
    g4.keys_down.discard("TAB")
    step(g4, ticks4)
    step(g4, ticks4)
    step(g4, ticks4)
    yr = amber_y()
    check(yr is not None and yr < 119.5 - 20, f"closing the wheel moves the bar back right away (y {yr})")
    g4.dead = True
    for _ in range(5):
        step(g4, ticks4)
    check(amber_y() is None, "the bar is gone when you die")
    check(any("what was in the blood is gone" in s for s in g4.logs), "dying resets the nicotine in blood")
    g4.dead = False

    # Withdrawal: the empty bar flashes red every now and then.
    g5 = Game()
    L5, ticks5, huds5, _ = make_runtime(g5)
    step(g5, ticks5)
    press(g5, ticks5, "END")
    press(g5, ticks5, "NUMPAD5")
    def red_rects():
        g5.rects.clear()
        for h in huds5:
            h()
        return [r for r in g5.rects if r[4] > 0.25 and r[5] < r[4] * 0.5 and abs(r[2] - 164) < 1]
    seen = 0
    for i in range(700):
        step(g5, ticks5)
        if i % 5 == 0 and red_rects():
            seen += 1
    check(seen > 0, f"withdrawal flashes the empty bar in red ({seen} frames)")
    check(not red_rects(), "the red flash goes away between flashes")

    # Spanish game -> Spanish lines.
    g2 = Game()
    g2.language = 4
    L2, ticks2, huds2, _ = make_runtime(g2)
    step(g2, ticks2)
    press(g2, ticks2, "HOME")
    spanish = ("Ahh... qué bien que pega.", "Uff, lo necesitaba.")
    check(any(any(x in s for x in spanish) for s in g2.logs), "uses the game's language (Spanish)")
    texts = []
    L2.globals().vise.ui.draw_text = lambda *args: texts.append(args)
    for h in huds2:
        h()
    check(any(any(x in str(t[2]) for x in spanish) and t[1] > 900 for t in texts), "messages show as subtitles at the bottom")

    # The player can pick the language in the panel (numpad "."), and it is saved.
    g3 = Game()
    g3.language = 123456  # a language id the mod does not know
    L3, ticks3, _, storage3 = make_runtime(g3)
    step(g3, ticks3)
    press(g3, ticks3, "END")
    press(g3, ticks3, "DECIMAL")
    press(g3, ticks3, "DECIMAL")
    check(storage3.get("language") == "es", f"numpad . cycles the language and saves it ({storage3.get('language')})")
    check(any(any(x in s for x in spanish) for s in g3.logs), "messages switch to the chosen language")


    # ---- v1.6: per character, pause, sleep, hospital ----
    JASON, LUCIA = "0xB7431D4F0C0A634F", "0xA6B910D64A400959"
    g6 = Game()
    g6.model = JASON
    st6 = {}
    L6, ticks6, huds6, st6 = make_runtime(g6, st6)
    step(g6, ticks6)
    check(any("character jason: new body (tolerance 20)" in s for s in g6.logs), "Jason starts with tolerance 20")
    press(g6, ticks6, "HOME")
    press(g6, ticks6, "HOME")
    step(g6, ticks6)
    # switch to Lucia: a new ped
    g6.model = LUCIA
    g6_native = g6.native
    def lucia_native(name, sig, *args):
        if name == "PLAYER::PLAYER_PED_ID":
            return "PEDHANDLE0000002"
        return g6_native(name, sig, *args)
    g6.native = lucia_native
    step(g6, ticks6)
    check(any("switched character: jason -> lucia" in s for s in g6.logs), "notices the switch to Lucia")
    check(any("character lucia: new body (tolerance 0)" in s for s in g6.logs), "Lucia has her own, clean body")
    check("state_jason" in st6 and "state_lucia" in st6, "saves each character apart")
    g6.native = g6_native
    g6.model = JASON
    step(g6, ticks6)
    check(any("character jason: progress loaded" in s for s in g6.logs), "Jason gets his own progress back")

    # Old saves (one "state") go to the first character played.
    g7 = Game()
    g7.model = LUCIA
    L7, ticks7, _, st7 = make_runtime(g7)
    st7["state"] = L7.eval("{v=1, lungs=33, minSinceSmoke=0, subs={nicotine={tolerance=40, dependence=30}}}")
    step(g7, ticks7)
    check(any("took over the progress from before v1.6" in s for s in g7.logs), "moves an old save to the character")
    check("state_lucia" in st7 and st7["state_lucia"].lungs == 33, "the old progress is kept")

    # Cutscene: effects off, nothing shown, back after.
    logs_before = len(g6.logs)
    g6.cutscene = True
    for _ in range(5):
        step(g6, ticks6)
    check(any("paused (cutscene" in s for s in g6.logs[logs_before:]), "pauses in a cutscene")
    g6.rects.clear()
    for h in huds6:
        h()
    check(not g6.rects, "draws nothing in a cutscene")
    g6.cutscene = False
    step(g6, ticks6)
    check(any(s.endswith("resumed") for s in g6.logs), "resumes after the cutscene")

    # Sleep: the clock jumps 8 hours.
    g6.clock = [20, 0]
    step(g6, ticks6)
    g6.clock = [4, 0]
    step(g6, ticks6)
    check(any("time skip: 480 game minutes -> body moved on 120 min" in s for s in g6.logs),
          "sleeping 8 h moves the body on 2 h")

    # Hospital: heavy lungs, walk up, hold F, pay, lungs down to 15.
    def with_lungs(game, lungs):
        L_, t_, h_, st_ = make_runtime(game)
        st_["state_jason"] = L_.eval("{v=1, lungs=%d, minSinceSmoke=0, subs={}}" % lungs)
        return L_, t_, h_, st_
    g8b = Game()
    g8b.model = JASON
    g8b.wallet = 5000
    L8b, ticks8b, huds8b, _ = with_lungs(g8b, 80)
    step(g8b, ticks8b)
    lung_ok = any("progress loaded" in s for s in g8b.logs)
    g8b.coords = (-1090.0, 950.0, 6.6)   # 10 m from Vice City Hospital
    for _ in range(8):
        step(g8b, ticks8b)
    check(any("near hospital 1 (lungs 80," in s for s in g8b.logs), "notices the hospital nearby" + ("" if lung_ok else " (save not loaded)"))
    texts = []
    L8b.globals().vise.ui.draw_text = lambda *a: texts.append(a)
    for h in huds8b:
        h()
    check(any("$2000" in str(t[2]) for t in texts), "offers the check-up with the right price ($2000)")
    g8b.keys_down.add("F")
    for _ in range(17):
        step(g8b, ticks8b)
    g8b.keys_down.discard("F")
    check(g8b.wallet == 3000, f"charges $2000 ({g8b.wallet} left)")
    for _ in range(14):
        step(g8b, ticks8b)
    g8b.rects.clear()
    for h in huds8b:
        h()
    check(any(r[2] == 1920 and r[3] == 1080 for r in g8b.rects), "the screen goes black during the visit")
    for _ in range(30):
        step(g8b, ticks8b)
    check(any("check-up: lungs 80 -> 15" in s for s in g8b.logs), "the doctor leaves the lungs at 15")
    check(g8b.clock[0] == 14, f"two hours go by ({g8b.clock[0]}:00)")
    check(any("abuelo de 80" in s or "hechos pelota" in s for s in g8b.logs), "the doctor's line for heavy damage")
    for _ in range(10):
        step(g8b, ticks8b)
    texts.clear()
    for h in huds8b:
        h()
    check(not any("$" in str(t[2]) for t in texts), "no more check-up offered at 15")

    # Not enough money; in a car nothing is offered.
    g9 = Game()
    g9.model = JASON
    g9.wallet = 100
    L9, ticks9, huds9, _ = with_lungs(g9, 50)
    g9.coords = (-1100.0, 947.0, 6.6)
    for _ in range(8):
        step(g9, ticks9)
    g9.keys_down.add("F")
    for _ in range(17):
        step(g9, ticks9)
    g9.keys_down.discard("F")
    check(g9.wallet == 100 and any("No me alcanza" in s or "Not enough cash" in s for s in g9.logs),
          "no money, no check-up")
    g9.in_vehicle = True
    for _ in range(8):
        step(g9, ticks9)
    texts = []
    L9.globals().vise.ui.draw_text = lambda *a: texts.append(a)
    for h in huds9:
        h()
    check(not any("$" in str(t[2]) for t in texts), "nothing offered from inside a car")
    g6.logs += g7.logs + g8b.logs + g9.logs


    # Craving: a short soft red flash now and then, and no status label.
    gc = Game()
    Lc, ticksc, hudsc, _ = make_runtime(gc)
    step(gc, ticksc)
    press(gc, ticksc, "END")
    press(gc, ticksc, "NUMPAD3")
    press(gc, ticksc, "END")
    frames, flashes, was = 0, 0, False
    labels = []
    Lc.globals().vise.ui.draw_text = lambda *a: labels.append(str(a[2]))
    for i in range(2000):  # 200 s
        step(gc, ticksc)
        if i % 2 == 0:
            gc.rects.clear()
            for h in hudsc:
                h()
            red = any(r[4] > 0.2 and r[5] < r[4] * 0.5 and abs(r[2] - 164) < 1 for r in gc.rects)
            if red:
                frames += 1
                if not was:
                    flashes += 1
            was = red
    check(1 <= flashes <= 3 and frames <= flashes * 8, f"craving: short red flash about every 90 s ({flashes} flashes, {frames} frames)")
    check(not any("Nicotin" in t for t in labels), "no 'Nicotine: ...' label on screen")

    # False alarms: bumps while driving (small hits) and a Focus gain must not count as a cigarette.
    gd = Game()
    Ld, ticksd, _, _ = make_runtime(gd)
    for _ in range(20):
        step(gd, ticksd)
    hp0 = gd.health
    gd.in_vehicle = True
    gd.health -= 3
    for _ in range(30):
        step(gd, ticksd)
    gd.health -= 2
    for _ in range(10):
        step(gd, ticksd)
    gd.focus += 5
    for _ in range(200):
        step(gd, ticksd)
    for _ in range(6):   # one small hit every 20 s while driving
        gd.health -= 3
        for _ in range(200):
            step(gd, ticksd)
    gd.in_vehicle = False
    for _ in range(3):   # on foot, a small hit every 3 minutes
        gd.health -= 3
        for _ in range(1800):
            step(gd, ticksd)
    check(not any("cigarette finished" in s or "smoking confirmed" in s for s in gd.logs),
          "two bumps in the car and a Focus gain are not a cigarette")
    check(gd.health == hp0 - 32, f"real damage is not given back ({hp0 - gd.health} lost)")
    check(any("not a cigarette" in s for s in gd.logs), "logs the false alarm")

    # Once the game is seen reporting item use on every puff, drops without it are ignored.
    gi = Game()
    gi.using_item = False
    Li, ticksi, _, sti = make_runtime(gi)
    for _ in range(40):
        step(gi, ticksi)
    gi.using_item = True
    for _ in range(9):
        gi.health -= 3
        for _ in range(8):
            step(gi, ticksi)
    gi.focus += 5
    for _ in range(5):
        step(gi, ticksi)
    check(sti.get("itemInteractionWorks") == "1", "learns that the game reports item use while smoking")
    for _ in range(1300):
        step(gi, ticksi)
    puffs_before = sum(s.startswith("[SubstancesOverhaul] puff ") for s in gi.logs)
    for _ in range(3):   # one puff, a minute's wait, another...
        gi.health -= 3
        for _ in range(600):
            step(gi, ticksi)
    check(sum(s.startswith("[SubstancesOverhaul] puff ") for s in gi.logs) - puffs_before == 3,
          "then single puffs a minute apart count each, right away")
    gi.using_item = False
    n_before = sum("smoking confirmed" in s for s in gi.logs)
    for _ in range(9):
        gi.health -= 3
        for _ in range(8):
            step(gi, ticksi)
    check(sum("smoking confirmed" in s for s in gi.logs) == n_before and any("not using an item" in s for s in gi.logs),
          "then ignores health drops without item use")


    # ---------------------------------------------------------------- joints
    def smoke(game, ticks_, puffs=9):
        for _ in range(puffs):
            game.health -= 3
            for _ in range(8):
                step(game, ticks_)
        game.focus = min(game.focus_max(), game.focus + 5)
        for _ in range(5):
            step(game, ticks_)

    gj = Game()
    gj.item_hash = 0x1234ABCD
    Lj, ticksj, hudsj, stj = make_runtime(gj)
    for _ in range(20):
        step(gj, ticksj)
    smoke(gj, ticksj)
    check(any("cigarette finished (game)" in s and "1234ABCD" in s for s in gj.logs),
          "an unknown item still counts as a cigarette, and its id is logged")
    hp_before = gj.health
    press(gj, ticksj, "END")
    press(gj, ticksj, "PAGEDOWN")
    check(any("relabel: last smoke" in s and "is now a joint" in s and "1234ABCD learned" in s for s in gj.logs),
          "PAGEDOWN relabels the last smoke as a joint and learns its item id")
    jl = stj.get("jointItems")
    check(jl is not None and "1234ABCD" in list(jl.values()), "the learned joint id is saved")
    state = stj.get("state_player")
    nic = state.subs.nicotine
    thc = state.subs.thc
    check(nic.doses < 0.01 and thc.doses > 0.99, f"after relabelling: 0 cigarettes, 1 joint ({nic.doses:.2f} / {thc.doses:.2f})")
    check(nic.level < 1 and thc.level > 30, f"nicotine taken out, THC put in ({nic.level:.1f} / {thc.level:.1f})")
    check(gj.health == hp_before, "relabelling does not touch health")
    press(gj, ticksj, "END")

    def green_width(game, huds_):
        game.rects.clear()
        for h in huds_:
            h()
        green = [r for r in game.rects if abs(r[4] - 150 / 255) < 0.01 and abs(r[5] - 206 / 255) < 0.01 and r[7] > 0.3]
        return max((r[2] for r in green), default=0)

    for _ in range(10):
        step(gj, ticksj)
    check(green_width(gj, hudsj) > 150, "a green bar shows the joint high")
    # second joint: recognised by the learned id
    for _ in range(60):
        step(gj, ticksj, 1000)
    smoke(gj, ticksj)
    check(any("joint finished (game)" in s for s in gj.logs), "the next joint is recognised by its item id")
    check(any("smoking confirmed" in s and ": joint" in s for s in gj.logs), "its puffs count as a joint from the start")

    # With the game's item-use signal, a known joint counts from its first puff.
    gj.using_item = False
    for _ in range(600):
        step(gj, ticksj)
    n_joint = sum("joint finished" in s for s in gj.logs)
    for _ in range(9):
        gj.using_item = True
        step(gj, ticksj)
        gj.health -= 3
        step(gj, ticksj)
        gj.using_item = False
        for _ in range(6):
            step(gj, ticksj)
    for _ in range(100):
        step(gj, ticksj)
    check(any(s.startswith("[SubstancesOverhaul] puff 1 ") and "): joint," in s for s in gj.logs),
          "with the item-use signal, the first puff of a known joint counts as a joint")
    check(sum("joint finished" in s for s in gj.logs) == n_joint + 1, "and the joint is finished as a joint")

    # A joint's high: Focus drains slower, health comes back faster.
    gj.focus = 18.0
    step(gj, ticksj)
    gj.calls.clear()
    used = use_focus(gj, ticksj, 0.2, 20)
    check(used < 4.0 * 0.85, f"Focus drains slower while high ({used:.2f} of 4.00)")

    # Greening out: three in a row with no tolerance.
    gg = Game()
    Lg, ticksg, hudsg, stg = make_runtime(gg)
    for _ in range(20):
        step(gg, ticksg)
    for _ in range(3):
        press(gg, ticksg, "PAGEUP")
        for _ in range(30):
            step(gg, ticksg)
    check(any("THC stage: buzz -> overdose" in s or "THC stage: normal -> overdose" in s for s in gg.logs),
          "three joints in a row: greening out")
    check(gg.drunk > 0.3, f"greening out makes you walk wobbly (drunk {gg.drunk:.2f})")
    hp_mult = [a[1] for n, a in gg.calls if n == "0x57C5EAAF21E4E6F8"]
    check(hp_mult and max(hp_mult) > 1.3, f"while high, health comes back faster (x{max(hp_mult) if hp_mult else 0:.2f})")
    for _ in range(40):
        step(gg, ticksg, 1000)

    # Joint presets and low dependence.
    gp = Game()
    Lp, ticksp, hudsp, stp = make_runtime(gp)
    for _ in range(20):
        step(gp, ticksp)
    press(gp, ticksp, "END")
    gp.keys_down.add("DELETE")
    for _ in range(4):
        press(gp, ticksp, "PAGEDOWN")
        for _ in range(30):
            step(gp, ticksp)
    check(any("DEBUG preset / Joint: withdrawal" in s for s in gp.logs), "DELETE + PAGEDOWN cycles the joint stages")
    texts = []
    Lp.globals().vise.ui.draw_text = lambda *a: texts.append(str(a[2]))
    for h in hudsp:
        h()
    check(any(t.startswith("THC: Withdrawal") for t in texts) and any("Joint item ids" in t for t in texts),
          "the debug panel shows the THC numbers and the learned joint ids")
    check(any("THC stage:" in s and "-> withdrawal" in s for s in gp.logs), "THC withdrawal stage is reached for a heavy user")
    check(gp.drunk == 0 and not any(n == "CAMERA::SHAKE_GAMEPLAY_CAM" and a[0] == 0xEC6AA82D for n, a in gp.calls[-200:]),
          "THC withdrawal has no shaking hands")

    # With the game's item-use signal, the very first single puff counts at once.
    gs = Game()
    gs.using_item = False
    Ls, tickss, _, _ = make_runtime(gs)
    for _ in range(20):
        step(gs, tickss)
    gs.using_item = True
    step(gs, tickss)
    gs.health -= 3
    step(gs, tickss)
    gs.using_item = False
    for _ in range(5):
        step(gs, tickss)
    check(any(s.startswith("[SubstancesOverhaul] puff 1 ") for s in gs.logs), "a single first puff counts right away with the item-use signal")
    hp = gs.health
    for _ in range(600):
        step(gs, tickss)
    gs.health -= 3
    for _ in range(5):
        step(gs, tickss)
    check(any("not using an item" in s for s in gs.logs) and gs.health == hp - 3, "a drop without item use is ignored")

    # Guided test session: marks, redo, skip, cutscene inside a step.
    gt = Game()
    Lt, tickst, hudst, _ = make_runtime(gt)
    gt.using_item = False
    for _ in range(20):
        step(gt, tickst)
    press(gt, tickst, "ADD")
    check(not any(" TEST " in s for s in gt.logs), "test keys do nothing before the session starts")
    press(gt, tickst, "END")
    press(gt, tickst, "DIVIDE")
    check(any("TEST session start" in s for s in gt.logs), "numpad / with the panel open starts the test session")
    press(gt, tickst, "END")  # close the panel: the marks still work
    press(gt, tickst, "ADD")
    check(any("TEST >>> START step 1/" in s for s in gt.logs), "numpad + opens step 1 with the panel closed")
    for _ in range(10):
        step(gt, tickst)
    press(gt, tickst, "ADD")
    check(any("TEST <<< END step 1 idle" in s for s in gt.logs), "numpad + closes step 1")
    press(gt, tickst, "ADD")
    gt.using_item = True
    step(gt, tickst)
    gt.health -= 3
    step(gt, tickst)
    gt.using_item = False
    for _ in range(5):
        step(gt, tickst)
    press(gt, tickst, "ADD")
    end2 = [s for s in gt.logs if "TEST <<< END step 2 cig_puff" in s]
    check(end2 and "health drops 1 (total -3)" in end2[0] and "cigarettes counted by the mod +0.11" in end2[0],
          "step 2 summary shows the puff: " + (end2[0][:160] if end2 else "missing"))
    check(any("TEST step 2 +" in s and "health 130 -> 127 (-3)" in s for s in gt.logs), "raw health drop logged inside the step")
    press(gt, tickst, "ADD")
    gt.cutscene = True  # e.g. a phone call or cutscene in the middle
    for _ in range(5):
        step(gt, tickst)
    gt.cutscene = False
    press(gt, tickst, "SUBTRACT")
    check(any("TEST xxx REDO step 3" in s for s in gt.logs) and any("TEST step 3 +" in s and "busy false -> true" in s for s in gt.logs),
          "numpad - in an open step discards it; the pause shows in the log")
    press(gt, tickst, "SUBTRACT")
    check(any("TEST --- SKIP step 3" in s for s in gt.logs), "numpad - with no step open skips it")
    for _ in range(10):
        press(gt, tickst, "SUBTRACT")
    check(any("TEST session end (all steps done)" in s for s in gt.logs), "the session ends after the last step")
    gt.rects.clear()
    for f in hudst:
        f()
    check(any(abs(r[2] - 760 * 1080 / 1080) < 1 for r in gt.rects), "the 'test done' banner is drawn")
    press(gt, tickst, "END")
    press(gt, tickst, "DIVIDE")
    gt.rects.clear()
    for f in hudst:
        f()
    check(not any(abs(r[2] - 760) < 1 for r in gt.rects), "numpad / hides the 'test done' banner")

    coke_logs = test_cocaine()
    coke_logs += test_v19()
    coke_logs += test_story_saves()

    errors = [s for s in gt.logs + coke_logs + gs.logs + gj.logs + gg.logs + gp.logs + gd.logs + gi.logs + gc.logs + g6.logs + g.logs + g2.logs + g3.logs + g4.logs + g5.logs if "error" in s.lower()]
    check(not errors, "no errors in the log" + (f": {errors[:2]}" if errors else ""))

    pathlib.Path("/tmp/fake_test_log.txt").write_text("\n".join(gt.logs), encoding="utf-8")
    pathlib.Path("/tmp/fake_game_log.txt").write_text("\n".join(g.logs), encoding="utf-8")
    print(f"\n{failures} failures")
    sys.exit(1 if failures else 0)


def use_item(game, ticks, item_id, secs=3.0, boost_to=None, prop_model=None, puffs=0):
    """The player uses an inventory item for a few seconds."""
    game.using_item = True
    game.item_id = item_id
    if prop_model:
        game.prop, game.prop_model = "PROPHANDLE00001", prop_model
    n = int(secs * 10)
    for i in range(n):
        if puffs and i % (n // puffs) == n // puffs // 2:
            game.health -= 3
        step(game, ticks)
    if boost_to:
        game.stamina_max = boost_to
        game.stamina = boost_to
    game.using_item = False
    game.item_id = 0
    game.prop, game.prop_model = None, None
    for _ in range(40):   # settle
        step(game, ticks)


def coke_level(L):
    return L.eval("nil") if False else None


def test_cocaine():
    print("-- cocaine --")
    all_logs = []

    # 1. First bag: unknown id, recognised by the game's stamina boost, id learned.
    g = Game()
    g.using_item = False
    g.item_id = 0
    L, ticks, huds, storage = make_runtime(g)
    for _ in range(30):
        step(g, ticks)
    use_item(g, ticks, 4242, boost_to=125.0)
    check(any("ITEM used: id 4242" in s and "boost yes" in s for s in g.logs), "logs the item use with its id and the boost")
    check(any("cocaine bag (game, stamina boost" in s for s in g.logs), "a bag is recognised by the stamina boost")
    check(storage.get("learnedItems") is not None and storage["learnedItems"]["4242"] == "cocaine", "the bag's id is learned")
    check(any("merca" in s or "invencible" in s or "anything" in s or "good stuff" in s for s in g.logs), "says a high line")
    dep_calls = [a[1] for n, a in g.calls if n == "PED::_SET_STAMINA_DEPLETION_MULTIPLIER"]
    check(dep_calls and abs(dep_calls[-1] - 0.5) < 0.01, f"stamina drains at half speed in the high ({dep_calls[-1:]})")
    rec_calls = [a[1] for n, a in g.calls if n == "0xC5754B5BCBA36066"]
    check(rec_calls and abs(rec_calls[-1] - 1.5) < 0.01, f"stamina recharges 1.5x in the high ({rec_calls[-1:]})")

    g.rects.clear()
    for h in huds:
        h()
    ice = [r for r in g.rects if abs(r[4] - 172 / 255) < 0.01 and abs(r[5] - 214 / 255) < 0.01 and r[7] > 0.3]
    check(len(ice) > 0 and max(r[2] for r in ice) > 100, "an ice-blue cocaine bar shows the high")

    # 2. Second bag, boost already on: known id is enough.
    n_before = sum("cocaine bag (game" in s for s in g.logs)
    use_item(g, ticks, 4242)
    check(sum("cocaine bag (game, known item id" in s for s in g.logs) == 1 and
          sum("cocaine bag (game" in s for s in g.logs) == n_before + 1, "the second bag counts by its id, no boost needed")
    dep_calls = [a[1] for n, a in g.calls if n == "PED::_SET_STAMINA_DEPLETION_MULTIPLIER"]
    check(abs(dep_calls[-1] - 0.3) < 0.05, f"two bags stack: stamina drains even slower ({dep_calls[-1]:.2f})")

    # 3. A snack: no boost, nothing happens.
    n_before = sum("cocaine bag" in s for s in g.logs)
    use_item(g, ticks, 777)
    check(sum("cocaine bag" in s for s in g.logs) == n_before and any("ITEM used: id 777" in s and "=> unknown" in s for s in g.logs),
          "another item without a boost is logged and not counted")

    # 4. Comedown after the high, with its line.
    for _ in range(12 * 60):
        step(g, ticks, 1000)
    check(any("cocaine stage: buzz -> crash" in s for s in g.logs), "the high ends in a comedown")
    check(any("bajón" in s or "coming down" in s or "Se fue el viaje" in s or "garbage" in s for s in g.logs), "says a comedown line")
    all_logs += g.logs

    # 5. The bag's prop is enough, even the first time and without a boost.
    gp = Game()
    gp.using_item = False
    gp.item_id = 0
    Lp, ticksp, _, storagep = make_runtime(gp)
    for _ in range(30):
        step(gp, ticksp)
    use_item(gp, ticksp, 9001, prop_model="0xA1360BD78B054A34")
    check(any("cocaine bag (game, prop model" in s for s in gp.logs), "a bag is recognised by its prop model")

    # 6. A joint (by prop): its puffs are not cigarettes.
    hp = gp.health
    use_item(gp, ticksp, 5555, secs=6, prop_model="0x954972CC61470DE4", puffs=3)
    check(any("using joint, not a cigarette" in s for s in gp.logs) and not any("puff 1 " in s for s in gp.logs),
          "puffs while holding a joint don't count as a cigarette")
    check(storagep["learnedItems"]["5555"] == "joint", "the joint's id is learned too")
    all_logs += gp.logs

    # 7. A build without any item signal: the boost alone counts (not right after loading).
    gb = Game()
    Lb, ticksb, _, _ = make_runtime(gb)
    for _ in range(30):
        step(gb, ticksb)
    gb.stamina_max = 125.0
    step(gb, ticksb)
    check(not any("cocaine bag" in s for s in gb.logs), "a boost right after loading doesn't count")
    gb.stamina_max = 100.0
    for _ in range(120):
        step(gb, ticksb)
    gb.stamina_max = 125.0
    step(gb, ticksb)
    check(any("cocaine bag (game, stamina boost 100.0 -> 125.0, no item signal" in s for s in gb.logs),
          "without an item signal the boost alone counts as a bag")
    all_logs += gb.logs

    # 8. Overdose: three test bags in a row (INSERT). Heart races, health drains but never below 25.
    go = Game()
    Lo, tickso, _, _ = make_runtime(go)
    for _ in range(20):
        step(go, tickso)
    for _ in range(3):
        press(go, tickso, "INSERT")
        for _ in range(10):
            step(go, tickso)
    check(any("cocaine bag (key" in s and "stage overdose" in s for s in go.logs), "three bags in a row is an overdose")
    hp0 = go.health
    for _ in range(40):
        step(go, tickso, 1000)
    check(go.health < hp0 and go.health >= 25, f"overdose drains health slowly ({hp0} -> {go.health})")
    check(any(n == "CAMERA::SHAKE_GAMEPLAY_CAM" for n, _ in go.calls), "overdose shakes the hands")
    go.health = 26
    for _ in range(60):
        step(go, tickso, 1000)
    check(go.health >= 25, f"the overdose never takes you below 25 health ({go.health})")
    # dependence rolls are logged
    check(any("dependence +" in s for s in go.logs), "each bag logs its dependence roll")
    all_logs += go.logs

    # 9. Panel and presets: numpad + walks the cocaine stages.
    gq = Game()
    Lq, ticksq, hudsq, _ = make_runtime(gq)
    for _ in range(10):
        step(gq, ticksq)
    press(gq, ticksq, "END")
    gq.keys_down.add("DELETE")
    for i in range(5):
        press(gq, ticksq, "INSERT")
    gq.keys_down.clear()
    step(gq, ticksq)
    check(any("DEBUG preset +5 Cocaine: withdrawal" in s for s in gq.logs), "DELETE + INSERT in the panel steps through the cocaine stages")
    check(any("cocaine stage:" in s and "-> withdrawal" in s for s in gq.logs), "the withdrawal preset is really withdrawal")
    for h in hudsq:
        h()
    # DELETE + INSERT with the panel closed forgets learned items
    press(gq, ticksq, "END")
    gq.keys_down.add("DELETE")
    press(gq, ticksq, "INSERT")
    gq.keys_down.clear()
    check(any("learned items forgotten" in s for s in gq.logs), "DELETE + INSERT forgets the learned items")
    all_logs += gq.logs

    # 10. Dependence: random per bag, sometimes zero, sometimes a big jump.
    gains = []
    for line in go.logs + g.logs + gp.logs:
        if "dependence +" in line:
            gains.append(float(line.split("dependence +")[1].split(" ")[0]))
    check(len(gains) >= 5, f"collected {len(gains)} dependence rolls: {gains}")
    return all_logs


def with_state(game, lua_state, storage=None, release=False):
    L_, t_, h_, st_ = make_runtime(game, storage, release)
    st_["state_player"] = L_.eval(lua_state)
    return L_, t_, h_, st_


def saved(storage, key):
    st = storage.get("state_player")
    return st[key] if st is not None else None


def test_v19():
    print("-- v1.9: test keys, first-run line, heart, check-up with detox --")
    all_logs = []

    # 1. Release build: the test keys do nothing with the panel closed.
    g = Game()
    L, ticks, huds, storage = make_runtime(g, release=True)
    for _ in range(10):
        step(g, ticks)
    press(g, ticks, "HOME")
    press(g, ticks, "INSERT")
    press(g, ticks, "PAGEUP")
    check(not any("cocaine bag (key" in s or "cigarette (key" in s or "joint (key" in s
                  for s in g.logs), "panel closed: HOME / INSERT / PAGEUP do nothing")
    press(g, ticks, "END")
    press(g, ticks, "INSERT")
    check(any("cocaine bag (key" in s for s in g.logs), "panel open: INSERT gives a test bag")
    all_logs += g.logs

    # 2. First-run line, once.
    for _ in range(70):
        step(g, ticks)
    intro = [s for s in g.logs if "Substances Overhaul activado" in s or "Substances Overhaul is on" in s]
    check(len(intro) == 1 and storage.get("introShown") == "1", f"the first-run line shows once ({len(intro)})")
    g2 = Game()
    L2, ticks2, _, _ = make_runtime(g2, storage)
    for _ in range(100):
        step(g2, ticks2)
    check(not any("Substances Overhaul activado" in s or "Substances Overhaul is on" in s for s in g2.logs),
          "the first-run line does not come back")

    # 3. Bags wear the heart down, and an overdose much more.
    g3 = Game()
    L3, ticks3, _, st3 = make_runtime(g3)
    for _ in range(10):
        step(g3, ticks3)
    for _ in range(3):
        press(g3, ticks3, "INSERT")
        for _ in range(10):
            step(g3, ticks3)
    for _ in range(60):
        step(g3, ticks3, 1000)
    heart = saved(st3, "heart") or 0
    check(heart > 3 * 1.5 + 1, f"bags and the overdose damage the heart ({heart:.1f})")
    all_logs += g3.logs

    # 4. A damaged heart gives out sooner: two bags are an overdose.
    def two_bags(heart_):
        gx = Game()
        Lx, tx, _, _ = with_state(gx, "{v=1, heart=%d, subs={}}" % heart_)
        for _ in range(10):
            step(gx, tx)
        for _ in range(2):
            press(gx, tx, "INSERT")
            for _ in range(10):
                step(gx, tx)
        return gx
    healthy, weak = two_bags(0), two_bags(100)
    check(not any("stage overdose" in s for s in healthy.logs), "healthy heart: two bags are no overdose")
    check(any("stage overdose" in s for s in weak.logs), "wrecked heart: two bags are an overdose")

    # 5. Chest pains with a damaged heart: they cost health, never below 25.
    g5 = Game()
    L5, ticks5, _, _ = with_state(g5, "{v=1, heart=100, subs={}}")
    for _ in range(40 * 60):
        step(g5, ticks5, 1000)
        if g5.health < 130:
            g5.health += 1   # the game's own regen
    pains = [s for s in g5.logs if "chest pain (heart" in s]
    check(len(pains) >= 1, f"a wrecked heart gives chest pains ({len(pains)} in 40 min)")
    check(any(n == "CAMERA::SHAKE_GAMEPLAY_CAM" for n, _ in g5.calls), "a chest pain jolts the camera")
    g5.health = 27
    for _ in range(60 * 60):
        step(g5, ticks5, 1000)
    check(g5.health >= 25, f"chest pains never take you below 25 ({g5.health})")
    healthy_pains = [s for s in healthy.logs if "chest pain" in s]
    check(not healthy_pains, "a healthy heart has no chest pains")
    all_logs += g5.logs

    # 6. Hospital: heart + detox, in one visit.
    g6 = Game()
    g6.wallet = 10000
    L6, ticks6, huds6, st6 = with_state(g6, "{v=1, lungs=0, heart=60, subs={cocaine={dependence=60, tolerance=50}}}")
    for _ in range(3):
        step(g6, ticks6)
    g6.coords = (-1090.0, 950.0, 6.6)
    for _ in range(8):
        step(g6, ticks6)
    check(any("near hospital 1" in s and "detox cocaine" in s for s in g6.logs), "the hospital offers a detox to a coke addict")
    texts = []
    L6.globals().vise.ui.draw_text = lambda *a: texts.append(a)
    for h in huds6:
        h()
    check(any("$2300" in str(t[2]) for t in texts), "price: heart $800 + detox $1500 = $2300 " + str([t[2] for t in texts if "$" in str(t[2])]))
    g6.keys_down.add("F")
    for _ in range(17):
        step(g6, ticks6)
    g6.keys_down.discard("F")
    check(g6.wallet == 7700, f"charges $2300 ({g6.wallet} left)")
    for _ in range(60):
        step(g6, ticks6)
    check(any("detox cocaine: dependence 60 -> 17" in s for s in g6.logs), "detox leaves dependence just under craving (17)")
    check(any("heart 60 -> 15" in s for s in g6.logs), "the doctor leaves the heart at 15")
    check(g6.clock[0] == 20, f"eight hours go by with a detox ({g6.clock[0]}:00)")
    for _ in range(120):
        step(g6, ticks6)
    check(any("corazón" in s for s in g6.logs) and any("Desintoxicación" in s or "limpio" in s for s in g6.logs),
          "the doctor talks about the heart, then the detox")
    texts.clear()
    for h in huds6:
        h()
    check(not any("$" in str(t[2]) for t in texts), "nothing left to treat: no offer")
    all_logs += g6.logs
    return all_logs


def nic_doses(payload, key="player"):
    """Cigarettes in a body of our story-save blob (nicotine is the 2nd group, doses the 6th field)."""
    for part in (payload or "").split(";")[1:]:
        k, _, rest = part.partition("=")
        if k == key:
            return float(rest.split("|")[2].split(",")[5])
    return None


def test_story_saves():
    print("-- progress per story save --")
    g = Game()
    L, ticks, _, storage = make_runtime(g, story_saves=True)
    for _ in range(5):
        step(g, ticks)
    check(any("progress loaded from the save" in s or "no Substances Overhaul data" in s for s in g.logs),
          "reads the story save it starts in")
    for _ in range(4):
        press(g, ticks, "HOME")
        for _ in range(30):
            step(g, ticks)
    for _ in range(160):
        step(g, ticks)
    save_a = g.save_current
    check(nic_doses(save_a) == 4, f"the progress goes into the story save (4 cigarettes: {nic_doses(save_a)})")
    check("state_player" not in storage, "and not into the file shared by every save")
    check(save_a is not None and len(save_a) < 4096, f"it fits in the save ({len(save_a or '')} bytes)")

    # Load a save the mod has never seen: clean body. The clock jump is not sleep.
    g.save_gen += 1
    g.save_loaded = None
    g.save_current = None
    g.clock = [21, 30]
    for _ in range(5):
        step(g, ticks)
    check(any("no Substances Overhaul data in this save" in s for s in g.logs), "another save without our data...")
    for _ in range(160):
        step(g, ticks)
    check(nic_doses(g.save_current) == 0, f"...starts with a clean body ({nic_doses(g.save_current)} cigarettes)")
    check(not any("time skip" in s for s in g.logs), "loading a save is not counted as sleeping")
    press(g, ticks, "HOME")
    for _ in range(160):
        step(g, ticks)
    save_b = g.save_current
    check(nic_doses(save_b) == 1, f"smoking in save B counts only there ({nic_doses(save_b)})")

    # Back to save A: its 4 cigarettes, not B's.
    g.save_gen += 1
    g.save_loaded = save_a
    g.save_current = save_a
    for _ in range(160):
        step(g, ticks)
    check(any("progress loaded from the save (1 character(s))" in s for s in g.logs), "loading save A again reads its data")
    check(nic_doses(g.save_current) == 4, f"save A has its own progress back ({nic_doses(g.save_current)})")

    # A write for an old load is refused, the loaded save wins.
    check(not any("error" in s.lower() for s in g.logs), "no errors with story saves")

    # Without the VISE feature: one progress for every save, as before.
    g2 = Game()
    L2, ticks2, _, storage2 = make_runtime(g2)
    for _ in range(200):
        step(g2, ticks2)
    check(any("progress: one for every save" in s for s in g2.logs), "no story-save support: falls back to one progress")
    check("state_player" in storage2, "and keeps it in scripts/.data")
    return g.logs + g2.logs


if __name__ == "__main__":
    main()
