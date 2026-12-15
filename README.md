# Substances Overhaul for GTA VI

An open source Luau mod for **VISE** (VI Script Extender), running on VODKA / larp. It turns the game's substances (tobacco, alcohol, drugs) into an addiction system with tolerance, dependence and withdrawal.

Version 1.0 covers **cigarettes**. Alcohol, weed and the rest come next, on the same engine.

## Why

In the base game a cigarette gives you a little Focus and takes a little health. Focus lasts a long time and is easy to get elsewhere, so there is no reason to smoke more than once. This mod gives smoking a real loop: it helps you, it hurts you, and it helps you less every time.

## What it does

- **Buzz (2 min):** while you use Focus it drains slower. How much slower depends on how much nicotine you have above what your body needs: about 40% slower after one cigarette, up to 60% if you stack them. Smoke in withdrawal and the cigarette mostly makes you feel normal again. The game's own Focus gain at the end of a cigarette, and your Focus boost, are left as they are.
- **Tolerance:** each cigarette works a little less, down to 30% of the effect if you smoke a lot.
- **Dependence:** smoke often and your body starts asking for it.
  - **Craving:** Focus stops refilling by itself.
  - **Withdrawal:** Focus drains up to twice as fast, your hands shake all the time (more when aiming) and stamina recharges slower.
- **Chain smoking** (3 or more in a row): you walk like a drunk and the camera sways, plus a light tremor.
- **Lungs:** damage builds up over time. It causes coughing, slower stamina recharge and slower health regen.
- The game's immediate health loss is cut to 15%. The real cost is the long-term damage.

You smoke with the game's own inventory cigarette. Each puff costs 3 health in the base game; the mod recognises that smoking session (even with pauses while you walk), gives most of that health back while you smoke, and counts the cigarette when the game raises your Focus at the end. Any other damage is never refunded. The health cost shown in the inventory is still the game's own number.

## Install

1. Install **VISE 0.5.2 or newer** on VODKA (0.5.2 fixes the menu on VODKA). VISE goes next to the runner's exe, for example `Larp\bin\`.
2. Copy `dist/scripts/substances_overhaul.luau` into VISE's `scripts/` folder.
3. If you had `substances_diag.luau` from an older version, delete it.
4. Start the game. `vise.log` (next to the exe) should show `[SubstancesOverhaul] v1.0 loaded`.

## Keys

| Key | What it does |
|---|---|
| `END` | Open or close the debug panel |
| `HOME` | "Test" smoke without a cigarette |
| `DELETE` + `HOME` | Reset all progress |

With the debug panel open:

| Key | Puts you in |
|---|---|
| `NUMPAD1` | Clean (no nicotine at all) |
| `NUMPAD2` | Buzz |
| `NUMPAD3` | Craving |
| `NUMPAD4` | Withdrawal, moderate |
| `NUMPAD5` | Withdrawal, severe |
| `NUMPAD6` | Overdose (chain smoking) |
| `NUMPAD7` | Heavy smoker, buzzed (high tolerance) |
| `NUMPAD8` | Wrecked lungs |
| `NUMPAD9` | Automatic test of every stage (see below) |
| `NUMPAD0` | Freeze or unfreeze the addiction clock |
| `DECIMAL` (numpad `.`) | Change the language of the messages (saved) |

Presets change your real progress. `NUMPAD1` or `DELETE` + `HOME` brings you back to zero.

Keys, language and every tuning value are in `CONFIG` at the top of `substances_overhaul.luau`.

## Languages

The mod follows the game's language automatically: English, Spanish, Portuguese, French, German, Italian, Polish and Russian. Lines are written the way people talk, slang included. Other languages fall back to English. To add one, copy the `en` block in `src/substances_lang.luau`.

GTA VI reports its language as a hash, and only the English one is known so far. If the messages come out in the wrong language, open the debug panel and press numpad `.` until it is right; your choice is saved. The panel also shows the game's language id: open an issue with that number and your language so it can be detected automatically.

## Debug panel and automatic test

The panel shows the current **stage** at the top (Normal, Buzz, Craving, Withdrawal, Overdose), then your body numbers (nicotine, tolerance, dependence, lungs), the effects that are active right now, and whether the health refund, Focus control and drunk walk work in your game build.

`NUMPAD9` runs every preset for 10 seconds each, logs what the mod is doing at each step to `vise.log` (lines starting with `AUTOTEST`), and puts your real progress back at the end. Use Focus during the steps and the log also shows how fast it drained compared to the game (for example `x0.63` in the buzz step).

While playing, the mod also logs every stage change and a status line every 10 seconds while something is going on. Set `verboseLog = false` in `CONFIG` to turn that off.

## Save data

Progress (nicotine, tolerance, dependence, lungs) is saved in `scripts/.data/substances_overhaul.json`. It is shared by all save games.

## Development

- Source lives in `src/`. `python tools/build.py` bundles it into single files in `dist/scripts/`, so the game does not need `require()`.
- `python tools/simulate.py` shows how the numbers evolve for different play styles.
- `python tools/test_fake_game.py` runs the mod against a fake game (cigarette detection, Focus control, stages, debug presets, autotest).
- Both tools need `pip install lupa`.
- To add a new substance: add a substance and at least one product in `src/substances_data.luau`.

### How it works

| Variable | Meaning | Goes up with | Goes down with |
|---|---|---|---|
| Level (0–100+) | Nicotine in your blood | Each dose (+40 per cigarette) | Halves every 10 min |
| Tolerance (0–100) | How used to it you are | Each dose (+6) | 1 point every 3 min |
| Dependence (0–100) | How much you need it | Each dose (+4) | 1 point every 5 min, after 30 min without smoking |
| Lungs (0–100) | Long-term damage | Each cigarette (+1) | Very slowly, after 1 h without smoking |

You crave when the level drops below `dependence × 0.5`. All times are real minutes of game time.

## License

MIT. See `LICENSE`.
