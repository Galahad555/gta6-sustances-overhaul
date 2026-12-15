# Substances Overhaul for GTA VI

An open source Luau mod for **VISE** (VI Script Extender), running on VODKA / larp. It turns the game's substances (tobacco, alcohol, drugs) into an addiction system with tolerance, dependence and withdrawal.

Version 0.3 covers **cigarettes**. Alcohol, weed and the rest come next, on the same engine.

## Why

In the base game a cigarette gives you a little Focus and takes a little health. Focus lasts a long time and is easy to get elsewhere, so there is no reason to smoke more than once. This mod gives smoking a real loop: it helps you, it hurts you, and it helps you less every time.

## What it does

- **Buzz (2 min):** Focus drains 40% slower and boosted Focus turns on.
- **Tolerance:** each cigarette works a little less, down to 30% of the effect if you smoke a lot.
- **Dependence:** smoke often and your body starts asking for it.
  - **Withdrawal:** your aim shakes and Focus cuts out after a few seconds (8 s at first, down to 2 s).
- **Chain smoking** (3 or more in a row): dizziness.
- **Lungs:** damage builds up over time. It causes coughing, slower stamina recharge and slower health regen.
- The game's immediate health loss is cut to 15%. The real cost is the long-term damage.

You smoke with the game's own inventory cigarette. Each puff costs 3 health in the base game; the mod recognises that smoking session (even with pauses while you walk), gives most of that health back while you smoke, and counts the cigarette when the game raises your Focus at the end. Any other damage is never refunded. The health cost shown in the inventory is still the game's own number.

## Install

1. Install **VISE 0.5.2 or newer** on VODKA (0.5.2 fixes the menu on VODKA). VISE goes next to the runner's exe, for example `Larp\bin\`.
2. Copy `dist/scripts/substances_overhaul.luau` into VISE's `scripts/` folder.
3. Optional: copy `dist/scripts/substances_diag.luau` too, to see what the game does when you smoke.
4. Start the game. `vise.log` (next to the exe) should show `[SubstancesOverhaul] v0.3 loaded`.

## Keys

| Key | What it does |
|---|---|
| `END` | Show or hide the debug panel with every number |
| `HOME` | "Test" smoke without a cigarette |
| `DELETE` + `HOME` | Reset all progress |

Keys, language and every tuning value are in `CONFIG` at the top of `substances_overhaul.luau`.

## Languages

The mod follows the game's language automatically: English, Spanish, Portuguese, French, German, Italian, Polish and Russian. Lines are written the way people talk, slang included. Other languages fall back to English. To add one, copy the `en` block in `src/substances_lang.luau`.

GTA VI reports its language as a hash, and only the English one is known so far. If your game is in another language, `vise.log` shows `game language id <number>`: open an issue with that number and your language. Meanwhile you can force a language with `language` in `CONFIG`.

## Diagnostics

`substances_diag.luau` logs every change to health and Focus, and lets you test the game calls one by one with the numpad keys. The instructions are at the top of the file. Remove it when you are done.

## Save data

Progress (nicotine, tolerance, dependence, lungs) is saved in `scripts/.data/substances_overhaul.json`. It is shared by all save games.

## Development

- Source lives in `src/`. `python tools/build.py` bundles it into single files in `dist/scripts/`, so the game does not need `require()`.
- `python tools/simulate.py` shows how the numbers evolve for different play styles.
- `python tools/test_fake_game.py` runs the mod against a fake game.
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
