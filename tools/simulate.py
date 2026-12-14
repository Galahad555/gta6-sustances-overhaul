"""Run the Substances Overhaul core outside the game and print how a play session feels.

Usage: python tools/simulate.py
Needs: pip install lupa
"""
import pathlib
from lupa import lua51

SRC = pathlib.Path(__file__).resolve().parent.parent / "src"


def load_core():
    L = lua51.LuaRuntime(unpack_returned_tuples=True)
    data = L.execute((SRC / "substances_data.luau").read_text(encoding="utf-8"))
    core = L.execute((SRC / "substances_core.luau").read_text(encoding="utf-8"))
    return L, core, data


def run(name, schedule_min, total_min, step_sec=5, report_every_min=5, start=None):
    """schedule_min: sorted list of (minute, product)."""
    L, Core, data = load_core()
    st = Core.new(data)
    if start:
        Core.load(st, L.table_from(start, recursive=True))
    print(f"\n=== {name} ===")
    print(" min | stage      | nic  | needs  | tol | dep | lung | focusdrain | aimspread | tremor")
    t = 0.0
    queue = list(schedule_min)
    next_report = 0.0
    stages = {}
    while t <= total_min * 60:
        while queue and queue[0][0] * 60 <= t:
            _, prod = queue.pop(0)
            Core.use(st, prod)
        s = Core.status(st, "nicotine")
        stages[s.stage] = stages.get(s.stage, 0) + step_sec
        if t >= next_report * 60:
            m = Core.modifiers(st)
            print(f"{t/60:4.0f} | {s.stage:10s} | {s.level:4.0f} | {s.threshold:6.0f} | {s.tolerance:3.0f} | "
                  f"{s.dependence:3.0f} | {st.lungs:4.1f} | {m.focusDrainMult:10.2f} | {m.inaccuracyMult:9.2f} | {m.aimTremor:7.2f}")
            next_report += report_every_min
        Core.update(st, step_sec)
        t += step_sec
    tot = sum(stages.values())
    print("time per stage:", ", ".join(f"{k} {100*v/tot:.0f}%" for k, v in sorted(stages.items())))
    return Core.serialize(st)


def every(period, until, product="cigarette", start=0):
    out, m = [], start
    while m <= until:
        out.append((m, product))
        m += period
    return out


if __name__ == "__main__":
    # 1. Someone who smokes one now and then (every 40 min).
    run("Occasional smoker (1 every 40 min, 2 h)", every(40, 120), 120, report_every_min=10)
    # 2. Heavy smoker: every 8 minutes for 2 hours.
    heavy = run("Heavy smoker (1 every 8 min, 2 h)", every(8, 120), 120, report_every_min=10)
    # 3. The same heavy smoker stops for an hour.
    run("Heavy smoker quits cold turkey (1 h)", [], 60, report_every_min=5,
        start={k: heavy[k] for k in ("v", "lungs", "minSinceSmoke")} | {"subs": {"nicotine": dict(heavy.subs.nicotine)}})
    # 4. Chain smoking: 4 in a row.
    run("Chain smoking: 4 in a row", [(0, "cigarette"), (0.5, "cigarette"), (1, "cigarette"), (1.5, "cigarette")], 20, report_every_min=1)
