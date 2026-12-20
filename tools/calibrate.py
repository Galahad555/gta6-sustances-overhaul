"""Check the nicotine numbers against the design targets.

Usage: python tools/calibrate.py   (needs: pip install lupa)

Targets (from the design):
  * Buzz lasts 3-5 min the first times, 1-2 min for an experienced smoker.
  * Two cigarettes in a row: stronger, a bit longer, no overdose. Three: overdose.
  * Around 10 cigarettes: a minimal habit (first cravings).
  * Around 20 cigarettes: a real smoker.
"""
import pathlib
from lupa import lua51

SRC = pathlib.Path(__file__).resolve().parent.parent / "src"
L = lua51.LuaRuntime(unpack_returned_tuples=True)
DATA = L.execute((SRC / "substances_data.luau").read_text(encoding="utf-8"))
CORE = L.execute((SRC / "substances_core.luau").read_text(encoding="utf-8"))
STEP = 1.0  # seconds


def fresh(tolerance=0, dependence=0):
    st = CORE.new(DATA)
    CORE.debugSet(st, "nicotine", L.table_from({"level": 0, "tolerance": tolerance, "dependence": dependence}))
    return st


def buzz_after(st, cigs=1, gap_sec=30):
    """Smoke `cigs` cigarettes `gap_sec` apart; return (buzz minutes, peak, max stage)."""
    t, buzz_t, peak, worst = 0, 0, 0, "normal"
    order = ["normal", "buzz", "craving", "withdrawal", "overdose"]
    smoked = 0
    while t < 30 * 60:
        if smoked < cigs and t >= smoked * gap_sec:
            CORE.use(st, "cigarette")
            smoked += 1
        s = CORE.status(st, "nicotine")
        if s.buzz > 0.05:
            buzz_t += STEP
        peak = max(peak, s.buzz)
        if order.index(s.stage) > order.index(worst):
            worst = s.stage
        CORE.update(st, STEP)
        t += STEP
    return buzz_t / 60, peak, worst


def habit(period_min, cigs):
    """Smoke every period_min minutes; report at 5/10/20/30 cigarettes."""
    st = fresh()
    rows = []
    for n in range(1, cigs + 1):
        CORE.use(st, "cigarette")
        if n in (5, 10, 20, 30):
            s = CORE.status(st, "nicotine")
            # how long until craving / withdrawal if you stop now
            probe = CORE.new(DATA)
            CORE.load(probe, CORE.serialize(st))
            crave = wd = None
            for sec in range(0, 180 * 60, 10):
                ps = CORE.status(probe, "nicotine")
                if crave is None and ps.stage in ("craving", "withdrawal"):
                    crave = sec / 60
                if wd is None and ps.stage == "withdrawal":
                    wd = sec / 60
                    break
                CORE.update(probe, 10)
            dur, _, _ = buzz_after(CORE.new(DATA) if False else probe_copy(st), 1)
            rows.append((n, s.tolerance, s.dependence, dur, crave, wd))
        for _ in range(int(period_min * 60 / 10)):
            CORE.update(st, 10)
    return rows


def probe_copy(st):
    c = CORE.new(DATA)
    CORE.load(c, CORE.serialize(st))
    c.subs.nicotine.rush = 0
    c.subs.nicotine.level = 0
    return c


def fmt(v):
    return "never" if v is None else f"{v:5.1f}"


print("BUZZ LENGTH (one cigarette)")
print(" tolerance | minutes | peak")
for tol in (0, 15, 35, 50, 65, 80, 100):
    d, p, _ = buzz_after(fresh(tol), 1)
    print(f"   {tol:3d}     |  {d:4.1f}   | {p:4.2f}")

print("\nSTACKING (no tolerance, 30 s apart)")
for n in (1, 2, 3, 4):
    d, p, w = buzz_after(fresh(0), n)
    print(f"  {n} in a row: buzz {d:4.1f} min, peak {p:4.2f}, worst stage {w}")
for n in (3, 4):
    d, p, w = buzz_after(fresh(65), n)
    print(f"  {n} in a row with tolerance 65: worst stage {w}")

for period in (10, 20, 40):
    print(f"\nHABIT: one every {period} min")
    print(" cigs | tol | dep | buzz min (next one) | craving after | withdrawal after")
    for n, tol, dep, dur, crave, wd in habit(period, 30):
        print(f"  {n:3d} | {tol:3.0f} | {dep:3.0f} |       {dur:4.1f}          |   {fmt(crave)}     |    {fmt(wd)}")


# ------------------------------------------------------------------ joints
# Targets: the high lasts ~8-10 min the first times and ~3 min with high
# tolerance; 2 in a row are fine, 3 in a row green you out; dependence is
# low: no craving before ~20 joints smoked close together.
def thc_fresh(tolerance=0, dependence=0):
    st = CORE.new(DATA)
    CORE.debugSet(st, "thc", L.table_from({"level": 0, "tolerance": tolerance, "dependence": dependence}))
    return st


def joint_run(st, joints=1, gap_sec=120):
    t, high_t, peak, worst = 0, 0, 0, "normal"
    order = ["normal", "buzz", "craving", "withdrawal", "overdose"]
    smoked = 0
    while t < 60 * 60:
        if smoked < joints and t >= smoked * gap_sec:
            CORE.use(st, "joint")
            smoked += 1
        s = CORE.status(st, "thc")
        if s.buzz > 0.05:
            high_t += STEP
        peak = max(peak, s.buzz)
        if order.index(s.stage) > order.index(worst):
            worst = s.stage
        CORE.update(st, STEP)
        t += STEP
    return high_t / 60, peak, worst


print("\n\nJOINT HIGH (one joint)")
print(" tolerance | minutes | peak")
for tol in (0, 25, 50, 75, 100):
    d, p, _ = joint_run(thc_fresh(tol), 1)
    print(f"   {tol:3d}     |  {d:4.1f}   | {p:4.2f}")

print("\nJOINTS IN A ROW (2 min apart)")
for tol in (0, 50):
    for n in (2, 3, 4):
        d, p, w = joint_run(thc_fresh(tol), n)
        print(f"  tolerance {tol:3d}, {n} joints: high {d:4.1f} min, worst stage {w}")

for period in (20, 45, 90):
    print(f"\nJOINT HABIT: one every {period} min")
    print(" joints | tol | dep | craving after stopping")
    st = thc_fresh()
    for n in range(1, 41):
        CORE.use(st, "joint")
        if n in (5, 10, 20, 30, 40):
            s = CORE.status(st, "thc")
            probe = CORE.new(DATA)
            CORE.load(probe, CORE.serialize(st))
            crave = None
            for sec in range(0, 240 * 60, 10):
                if CORE.status(probe, "thc").stage in ("craving", "withdrawal"):
                    crave = sec / 60
                    break
                CORE.update(probe, 10)
            print(f"   {n:3d}  | {s.tolerance:3.0f} | {s.dependence:4.1f} | {fmt(crave)} min")
        for _ in range(int(period * 60 / 10)):
            CORE.update(st, 10)


# ------------------------------------------------------------------- heart
# Targets: casual use barely touches the heart; a habit of ~20 bags (or a few
# overdoses) brings chest pains; a wrecked heart makes two bags an overdose.
print("\n\nHEART (cocaine)")
print(" pattern                               | heart | chest pains / hour (clean, high)")
for label, bags, gap_min in (("10 bags, one every 30 min", 10, 30),
                             ("20 bags, one every 30 min", 20, 30),
                             ("binge: 3 bags 1 min apart (overdose)", 3, 1),
                             ("40 bags, one every 20 min", 40, 20)):
    st = CORE.new(DATA)
    for i in range(bags):
        CORE.use(st, "cocaine_bag")
        for _ in range(int(gap_min * 60 / 10)):
            CORE.update(st, 10)
    h = st.heart
    H = DATA.heart
    t = max(0, (h - H.painFrom) / (100 - H.painFrom))
    clean = H.painPerMinAtMax * t * 60
    high = clean * (1 + H.painStimMult)
    print(f" {label:37s} | {h:5.1f} | {clean:4.1f}, {high:4.1f}")
for heart in (0, 50, 100):
    st = CORE.new(DATA)
    st.heart = heart
    CORE.use(st, "cocaine_bag")
    CORE.update(st, 60)
    CORE.use(st, "cocaine_bag")
    print(f" heart {heart:3d}: two bags 1 min apart -> {CORE.status(st, 'cocaine').stage}")
st = CORE.new(DATA)
st.heart = 60
hours = 0
while st.heart > 30 and hours < 200:
    CORE.update(st, 3600)
    hours += 1
print(f" clean: heart 60 -> 30 in {hours} h of play")
