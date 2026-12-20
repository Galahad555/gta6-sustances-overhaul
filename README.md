# Substances Overhaul for GTA VI

An open source Luau mod for **VISE** (VI Script Extender), running on VODKA / larp. It turns the game's substances (tobacco, alcohol, drugs) into an addiction system with tolerance, dependence and withdrawal.

Version 1.6.4 covers **cigarettes**. Alcohol, weed and the rest come next, on the same engine.

## Why

In the base game a cigarette gives you a little Focus and takes a little health. Focus lasts a long time and is easy to get elsewhere, so there is no reason to smoke more than once. This mod gives smoking a real loop: it helps you, it hurts you, and it helps you less every time.

## What it does

- **Buzz (3–4 min the first times, 1–2 min once you are used to it):** while you use Focus it drains slower. At 0.6 speed during a normal buzz, down to 0.3 if you stack cigarettes. The more used to it you are, the shorter and softer the buzz. The game's own Focus gain at the end of a cigarette, and your Focus boost, are left as they are.
- **Tolerance:** each cigarette works a little less, down to 30% of the effect if you smoke a lot.
- **Dependence:** smoke often and your body starts asking for it.
  - **Craving:** Focus stops refilling by itself.
  - **Withdrawal:** Focus drains up to twice as fast, your hands shake all the time (more when aiming) and stamina recharges slower.
- **Chain smoking** (3 or more in a row): you walk like a drunk and the camera sways, plus a light tremor.
- **Death:** dying clears the nicotine in your blood; tolerance, dependence and lungs stay.
- **Lungs:** damage builds up over time. It causes coughing, stamina that drains up to 2.5x faster and recharges slower, and slower health regen. Lungs heal very slowly after an hour without smoking.
- **Lung check-up:** walk up to a hospital on foot (Vice City Hospital or St. Vitus Medical) with lung damage above 15 and pay for a check-up: $250 for light damage, $800 for medium, $2000 for heavy. The screen goes black, two hours pass, the doctor tells you how bad it was, and your lungs come out at 15 at most. It uses the game's own "press Y" prompt when your VISE build has it; otherwise hold **F** (pad **Y**) for 1.5 s. Money comes out of your wallet when VISE can do it (game 1.0.2.1); otherwise the visit is free.
- **Jason and Lucia:** each one has their own body (tolerance, dependence, lungs). Jason starts with some tolerance, he has smoked before.
- **Cutscenes:** in cutscenes, black screens and character switches the mod touches nothing and shows nothing. Your body keeps going.
- **Sleeping and time skips:** when the game clock jumps an hour or more, each hour counts as 15 minutes for your body (`sleepMinutesPerHour`): nicotine clears, cravings grow, lungs heal.
- **Messages:** your character's thoughts show as subtitles at the bottom (`messageStyle` in `CONFIG`).
- **Nicotine bar:** a thin amber bar shows how much buzz you have left. It fills while you smoke, drains during the buzz and disappears at zero. It always sits under the game's health, Focus and stamina bars that are on screen, following the dynamic HUD (bars that just changed, Focus while aiming, all of them for 13 s when you press down or while the item wheel is open). When you crave a smoke the empty bar gives one short, soft red flash every 90 s; in withdrawal it flashes longer, every 20–60 s (more often the worse it is). There is no status text on screen. Set `hudMode` in `CONFIG` to match your HUD setting (`dynamic`, `always`, `never`); position, size and colour are there too.
- The game's immediate health loss is cut to 15%. The real cost is the long-term damage.

You smoke with the game's own inventory cigarette (9 puffs). Each puff costs 3 health in the base game; the mod counts every puff as 1/9 of a cigarette (nicotine, kick, tolerance, dependence, lungs) and gives most of its health back right away. To avoid false alarms (a bump in the car, a fall), the mod watches the game's own "using an item" signal: a health drop while you use the cigarette counts as a puff right away, even a single one, and any other drop is ignored. Only if your game build gives no such signal do small drops wait until three come within 2 minutes on foot. The cigarette counts as finished when the game raises your Focus at the end. Other damage is not refunded (a hit of exactly 2–4 health can be taken for a puff). The health cost shown in the inventory is still the game's own number.

## Install

1. Install **VISE 0.5.2 or newer** on VODKA (0.5.2 fixes the menu on VODKA). VISE goes next to the runner's exe, for example `Larp\bin\`.
2. Copy `dist/scripts/substances_overhaul.luau` into VISE's `scripts/` folder.
3. If you had `substances_diag.luau` from an older version, delete it.
4. Start the game. `vise.log` (next to the exe) should show `[SubstancesOverhaul] v1.6.4 loaded`.

## Keys

| Key | What it does |
|---|---|
| `END` | Open or close the debug panel |
| `HOME` | "Test" smoke without a cigarette |
| `DELETE` + `HOME` | Reset the current character (back to where they start) |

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
| `MULTIPLY` (numpad `*`) | Sound probe: plays the game's pain sounds 0–40 to find a cough; put the numbers in `coughSounds` (default 3 and 6) |
| `DIVIDE` (numpad `/`) | Start or stop the guided test session (see below) |

Presets change your real progress. `NUMPAD1` or `DELETE` + `HOME` brings you back to zero.

Keys, language and every tuning value are in `CONFIG` at the top of `substances_overhaul.luau`.

## Languages

The mod follows the game's language automatically: English, Spanish, Portuguese, French, German, Italian, Polish and Russian. Lines are written the way people talk, slang included. Other languages fall back to English. To add one, copy the `en` block in `src/substances_lang.luau`.

GTA VI reports its language as a hash, and only the English one is known so far. If the messages come out in the wrong language, open the debug panel and press numpad `.` until it is right; your choice is saved. The panel also shows the game's language id: open an issue with that number and your language so it can be detected automatically.

## Debug panel and automatic test

The panel shows the current **stage** at the top (Normal, Buzz, Craving, Withdrawal, Overdose), then your body numbers (nicotine, tolerance, dependence, lungs), the effects that are active right now, and whether the health refund, Focus control and drunk walk work in your game build.

`NUMPAD9` runs every preset for 10 seconds each, logs what the mod is doing at each step to `vise.log` (lines starting with `AUTOTEST`), and puts your real progress back at the end. Use Focus during the steps and the log also shows how fast it drained compared to the game (for example `x0.63` in the buzz step).

While playing, the mod also logs every stage change and a status line every 10 seconds while something is going on. Set `verboseLog = false` in `CONFIG` to turn that off.

## Guided test session

A tool to learn how the game shows each item (cigarette, joint, vape, cocaine) before the mod handles it. With the debug panel open, press numpad `/`. A banner at the top of the screen says what to do at each step: stand still, one cigarette puff, the rest of the cigarette, half a cigarette, one joint puff, the rest of the joint, the vape, a cocaine baggie, and a minute of walking around after it.

| Key | What it does |
|---|---|
| numpad `+` | Start the step / the step is done |
| numpad `-` | Step running: something got in the way (a phone call, a fight), throw it away and redo it. Step not started: you don't have that item, skip it |
| numpad `/` (panel open) | Stop the session, or hide the "test done" banner |

The marks work with the panel closed. While a step is running, every change in what the game reports goes to `vise.log` on lines starting with `TEST`, with the seconds since the step started: health, the item in use (hash, id and the model of the prop in hand), the item-use signal, vehicle, cutscene or black screen, Focus, stamina and max stamina, drunk level, and what the mod counted. Each step ends with a `TEST <<< END` summary line. Outside a step only changes of the item in use are logged. The mod keeps working as usual during the test, so what you smoke counts for your character.

The steps and keys are in `src/substances_testmode.luau` and `CONFIG` (`testModeKey`, `testMarkKey`, `testRedoKey`).

## Save data

Progress (nicotine, tolerance, dependence, lungs) is saved per character in `scripts/.data/substances_overhaul.json`. It is shared by all save games. Progress from before v1.6 goes to the first character you play.

## Development

- Source lives in `src/`. `python tools/build.py` bundles it into single files in `dist/scripts/`, so the game does not need `require()`.
- `python tools/simulate.py` shows how the numbers evolve for different play styles; `python tools/calibrate.py` checks them against the design targets.
- `python tools/test_fake_game.py` runs the mod against a fake game (cigarette detection, Focus control, stages, debug presets, autotest, guided test session).
- Both tools need `pip install lupa`.
- To add a new substance: add a substance and at least one product in `src/substances_data.luau`.

### How it works

Each cigarette adds 40 to two numbers:

| Variable | Meaning | Goes up with | Goes down with |
|---|---|---|---|
| Kick (fast) | The fresh hit. Drives the buzz | +40 per cigarette | Halves every 1.5 min |
| Level (slow) | Nicotine in your blood. Drives craving, withdrawal and overdose | +40 per cigarette | Halves every 10 min |
| Tolerance (0–100) | How used to it you are | +4 per cigarette | 4 points per hour |
| Dependence (0–100) | How much you need it | +2 per cigarette | 2 points per hour, after 1 h without smoking |
| Lungs (0–100) | Long-term damage | +1 per cigarette | Very slowly, after 1 h without smoking |

- **Buzz:** you feel it while the kick is above what you are used to (5 with no tolerance, up to 25 at tolerance 100).
- **Craving:** the level drops below `dependence × 0.4` (only from dependence 15, about 8 cigarettes).
- **Withdrawal:** the level drops below half of that.
- **Overdose:** the level goes above `100 + tolerance × 0.3`.

What that means in play (`python tools/calibrate.py` prints this):

| | Result |
|---|---|
| First cigarettes | Buzz ~3.5 min |
| Experienced (tolerance ~65, about 20 cigarettes) | Buzz ~1.5 min |
| Two in a row | Stronger buzz, ~1.5 min longer |
| Three in a row | Overdose (four if you are experienced) |
| 10 cigarettes | Minimal habit: craving ~25–35 min after the last one |
| 20 cigarettes | A smoker: craving ~15–25 min after, withdrawal 10 min later |

All times are minutes of game time while playing (the clock stops when the game is paused).

## License

MIT. See `LICENSE`.
