# Substances Overhaul for GTA VI

An open source Luau mod for **VISE** (VI Script Extender), running on VODKA / larp. It turns the game's substances (tobacco, alcohol, drugs) into an addiction system with tolerance, dependence and withdrawal.

Version 1.9 covers **cigarettes**, **joints** and **cocaine**. Alcohol and the rest come next, on the same engine.

## Quick start

1. Install VISE 0.5.2 or newer and copy `dist/scripts/substances_overhaul.luau` into VISE's `scripts/` folder (details in [Install](#install)).
2. Play. There is nothing to learn: smoke, toke or take a bag from the game's own inventory, as usual.
3. Your character tells you what is going on (subtitles at the bottom), and a thin bar under the game's bars shows how much high you have left. When the bar flashes red, your body wants more.
4. Hooked, coughing or with chest pains? Walk into a hospital and pay for a check-up.

No keys are needed to play. The keys further down are for testing and tuning only.

## What's new in 1.9

- **Heart:** cocaine wears it down. Chest pains, earlier overdoses, slower healing.
- **Medical check-up:** the hospital now treats the lungs and the heart, and gets you off any habit (detox).
- **Test keys** (`HOME`, `PAGEUP`, `INSERT`, `DELETE` + `HOME`) only work with the debug panel open, so nobody gets a free smoke or loses their progress by accident.
- **First-run line:** the first time the mod runs, your character says in one line what it does.
- **1.9.1: progress per save.** Each story save keeps its own bodies (see [Save data](#save-data)).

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
- **Medical check-up:** see [Hospital](#hospital).
- **Jason and Lucia:** each one has their own body (tolerance, dependence, lungs). Jason starts with some tolerance, he has smoked before.
- **Cutscenes:** in cutscenes, black screens and character switches the mod touches nothing and shows nothing. Your body keeps going.
- **Sleeping and time skips:** when the game clock jumps an hour or more, each hour counts as 15 minutes for your body (`sleepMinutesPerHour`): nicotine clears, cravings grow, lungs heal.
- **Messages:** your character's thoughts show as subtitles at the bottom (`messageStyle` in `CONFIG`).
- **Nicotine bar:** a thin amber bar shows how much buzz you have left. It fills while you smoke, drains during the buzz and disappears at zero. It always sits under the game's health, Focus and stamina bars that are on screen, following the dynamic HUD (bars that just changed, Focus while aiming, all of them for 13 s when you press down or while the item wheel is open). When you crave a smoke the empty bar gives one short, soft red flash every 90 s; in withdrawal it flashes longer, every 20–60 s (more often the worse it is). There is no status text on screen. Set `hudMode` in `CONFIG` to match your HUD setting (`dynamic`, `always`, `never`); position, size and colour are there too.
- The game's immediate health loss is cut to 15%. The real cost is the long-term damage.

You smoke with the game's own inventory cigarette (9 puffs). Each puff costs 3 health in the base game; the mod counts every puff as 1/9 of a cigarette (nicotine, kick, tolerance, dependence, lungs) and gives most of its health back right away. To avoid false alarms (a bump in the car, a fall), the mod watches the game's own "using an item" signal: a health drop while you use the cigarette counts as a puff right away, even a single one, and any other drop is ignored. Only if your game build gives no such signal do small drops wait until three come within 2 minutes on foot. The cigarette counts as finished when the game raises your Focus at the end. Other damage is not refunded (a hit of exactly 2–4 health can be taken for a puff). The health cost shown in the inventory is still the game's own number.

## Joints

In the base game a joint takes a little health and overcharges Focus, like a stronger cigarette. With the mod it has its own body chemistry (THC), separate from nicotine:

- **High (about 9 min the first times, 3 min once you are used to it):** Focus drains at 0.75 speed (0.6 with two joints stacked), health comes back 1.5x faster (you are relaxed) and stamina runs out 1.25x faster (you are a bit lazy). When the high is strong the camera sways very slightly. The game's own Focus gain is left as it is.
- **Greening out:** three joints in a row when you are not used to it (four with some tolerance): wobbly walk, slower stamina, Focus stops refilling, until it wears off.
- **Low addiction:** each joint adds 1.5 dependence (a cigarette adds 2) and cravings only start from 30 (about 20 joints without a long break; cigarettes start at 15). After 2 hours without smoking, dependence fades 1 point per hour.
- **Mild withdrawal:** no shaking hands. You are irritable: Focus drains 1.2x faster and health and stamina come back a little slower.
- **Tolerance** builds fast (+6 per joint) and fades slowly (3 points per hour).
- **Lungs:** a joint does 0.8 of a cigarette's damage. If you are not used to weed, a puff can make you cough.
- **Green bar:** the joint high has its own bar, under the nicotine one, with the same behaviour (fills while you smoke, drains during the high, flashes red when you crave).

**How the mod tells a joint from a cigarette.** Both are smoked the same way (puffs that cost 3 health), so the mod looks at the id of the item you are using, which `vise.log` shows on every puff (`item ... (1234ABCD)`). The first time you smoke a joint it counts as a cigarette: open the debug panel (`END`) and press `PAGEDOWN`. The mod takes that smoke back, counts it as a joint, and remembers the item id (saved), so from then on joints are recognised on their own. Press `PAGEDOWN` again if it was a cigarette after all. Ids can also be listed in `jointItems` in `CONFIG`.

## Cocaine

In the base game a bag of cocaine turns on the game's stamina boost. With the mod that boost stays, and cocaine gets its own body chemistry: a strong high, a comedown after it, and a habit that can grab you on any bag.

- **High (about 6 min the first times, 3 min once you are used to it):** stamina drains at half speed and recharges 1.5x faster. A second bag on top stacks: 0.3 drain, 1.8x recharge, and a longer high.
- **Comedown:** when the high ends, stamina recharges slower (down to 0.7) and drains faster (up to 1.3x), and health comes back a little slower. One bag gives a short, soft comedown (about 15 min); two or more in a row give the full one, and it lasts longer the bigger the binge.
- **Random dependence:** every bag rolls the dice. 30% of the time it adds nothing, 40% adds 5–10, 22% adds 10–15, and 8% adds 20–30 at once (your character feels that one: "I already want another one"). That is about 8 per bag on average, so 10–12 bags and you are hooked. Dependence fades slowly: 3 points per hour, after 2 hours clean.
- **Craving and withdrawal:** no shaking, you are wiped out. Craving: stamina recharges a bit slower. Withdrawal: stamina drains 1.5x faster and recharges at 0.6, Focus drains 1.3x faster and health comes back slower.
- **Overdose:** three bags close together (four or more with tolerance). Your heart races: shaking hands, a little dizziness, and health slowly goes down. It never takes you below 25 health (`cocaineOverdoseMinHealth`).
- **Tolerance** builds fast in a binge (+6 per bag), so each bag of the same night hits less, and fades in a few hours (6 points per hour).
- **Ice-blue bar:** the cocaine high has its own bar, under the joint one, with the same behaviour as the others.

- **Heart:** see below. Cocaine is the one that wears your heart down.

**How the mod recognises a bag.** Every inventory item you use is written to `vise.log` (`ITEM used: id ..., prop ..., health ..., stamina ..., max stamina ...`) with what it did. A use counts as a bag of cocaine when:

1. the prop in your hand is one of the game's cocaine bag models, or
2. its item id is known (learned before, or listed in `cocaineItems` in `CONFIG`), or
3. the first time: the game's stamina boost turns on as you finish using it and there were no puffs. The item id is then remembered (saved), so the next bags count even when the boost is already on.

If your game build never reports item use at all, a stamina boost with no smoking around it counts as a bag (`cocaineDetectByBoost`). Ids that must never count (an energy drink, say) go in `notCocaineItems`. `DELETE` + `INSERT` (with the debug panel closed) forgets the learned ids.

## Heart

Cocaine has a long-term cost, like the lungs have for smoking.

- **Damage builds up:** +1.5 per bag, and an overdose strains it much more (+10 per minute at full strength). About 20 bags bring you to 30, where the trouble starts.
- **Chest pains:** from heart damage 30, now and then a stab in the chest: the camera jolts, you lose 6 health (never below 25) and your character says so. At 60 damage it is about 2–3 an hour clean, and three times as often while you are high (five times in an overdose).
- **Earlier overdoses:** a damaged heart lowers the overdose limit, up to 30 points at 100. With a wrecked heart, two bags close together are already an overdose.
- **Slower healing:** from 50, health comes back slower (down to 0.6 at 100).
- **Healing:** after 2 hours without a bag, 1.5 points per hour (60 to 30 takes about 20 hours of play). Or the hospital.
- Dying does not reset it.

## Hospital

Walk up to a hospital on foot (Vice City Hospital or St. Vitus Medical). If there is something to treat, the game's own "press Y" prompt offers a **medical check-up** with its price. If your VISE build has no prompt, a box shows instead: hold **F** (pad **Y**) for 1.5 s.

| What | When it is offered | Price | What the doctor does |
|---|---|---|---|
| Lungs | Lung damage above 15 | $250 light (up to 40), $800 medium (up to 70), $2000 heavy | Lungs down to 15 |
| Heart | Heart damage above 15 | Same as the lungs | Heart down to 15 |
| Detox | You are hooked: dependence where cravings start (nicotine 15, THC 30, cocaine 20) | $25 per point of dependence (cocaine 60 = $1500) | Clean blood, dependence just under where cravings start, 70% of the tolerance gone |

Everything that applies goes into one visit and one price. The screen goes black, two hours pass (eight with a detox), and the doctor tells you how it went, one line per thing treated.

After a detox one slip puts you back in craving, and with most of your tolerance gone the old dose hits much harder. Take it easy.

Money comes out of your wallet when VISE can do it (game 1.0.2.1); otherwise the visit is free.

## Install

1. Install **VISE 0.5.2 or newer** on VODKA (0.5.2 fixes the menu on VODKA). VISE goes next to the runner's exe, for example `Larp\bin\`.
2. Copy `dist/scripts/substances_overhaul.luau` into VISE's `scripts/` folder.
3. If you had `substances_diag.luau` from an older version, delete it.
4. Start the game. `vise.log` (next to the exe) should show `[SubstancesOverhaul] v1.9.1 loaded`. The first time, your character says in one line that the mod is on.

## Keys

You don't need any key to play. These are for testing and tuning.

| Key | What it does |
|---|---|
| `END` | Open or close the debug panel |
| `DELETE` + `INSERT` | Forget the item ids learned as cocaine (debug panel closed) |

With the debug panel open:

| Key | What it does |
|---|---|
| `HOME` | "Test" smoke without a cigarette |
| `PAGEUP` | "Test" joint |
| `INSERT` | "Test" bag of cocaine |
| `DELETE` + `HOME` | Reset the current character (back to where they start) |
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
| `PAGEDOWN` | The last smoke was a joint (press again: it was a cigarette). Learns the item id |
| `DELETE` + `PAGEDOWN` | Joint stages, one per press: high, greening out, craving, withdrawal, clean |
| `DELETE` + `INSERT` | Cocaine stages, one per press: clean, high, comedown, craving, withdrawal, overdose, weak heart |
| `MULTIPLY` (numpad `*`) | Sound probe: plays the game's pain sounds 0–40 to find a cough; put the numbers in `coughSounds` (default 3 and 6) |
| `DIVIDE` (numpad `/`) | Start or stop the guided test session (see below) |

Presets change your real progress. `NUMPAD1` or `DELETE` + `HOME` brings you back to zero.

To have the test keys work with the panel closed (as before 1.9), set `testKeysNeedPanel = false` in `CONFIG`.

Keys, language and every tuning value are in `CONFIG` at the top of `substances_overhaul.luau`.

## Languages

The mod follows the game's language automatically: English, Spanish, Portuguese, French, German, Italian, Polish and Russian. Lines are written the way people talk, slang included. Other languages fall back to English. To add one, copy the `en` block in `src/substances_lang.luau`.

GTA VI reports its language as a hash, and only the English one is known so far. If the messages come out in the wrong language, open the debug panel and press numpad `.` until it is right; your choice is saved. The panel also shows the game's language id: open an issue with that number and your language so it can be detected automatically.

## Debug panel and automatic test

The panel shows the current **stage** at the top (Normal, Buzz, Craving, Withdrawal, Overdose), then your body numbers (nicotine, tolerance, dependence, lungs), a cocaine section (stage, level, tolerance, dependence and the last bag's roll, heart damage and chest pains per minute, the item in your hand and how many ids were learned), the effects that are active right now, and whether the health refund, Focus control and drunk walk work in your game build.

`NUMPAD9` runs every preset for 10 seconds each (the 8 nicotine ones, then the 7 cocaine ones), logs what the mod is doing at each step to `vise.log` (lines starting with `AUTOTEST`), and puts your real progress back at the end. Use Focus during the steps and the log also shows how fast it drained compared to the game (for example `x0.63` in the buzz step).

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

Progress (nicotine, THC, cocaine, tolerance, dependence, lungs, heart) is kept **inside each story save**, per character. Every time the game saves (autosaves too), Jason's and Lucia's bodies go into that save; load another save and you get the bodies from that one. A save where you never smoked has a clean body, and a save made before the mod (or before v1.9.1) starts clean too.

This uses VISE's story-save data (`vise.gameui.save_get` / `save_set`, VISE 0.5.0 or newer, Windows), about 100–300 bytes per save. Without it (Linux, an older VISE, or `perSaveProgress = false` in `CONFIG`), progress is kept in `scripts/.data/substances_overhaul.json` as before, one for every save; `vise.log` says which one is used (`progress: ...`).

What the mod learns about the game (which item ids are joints or cocaine, the language you picked, the first-run line) stays in `scripts/.data` for every save.

Loading a save is not taken as sleeping: the clock jump of a load does not move your body on.

## Development

- Source lives in `src/`. `python tools/build.py` bundles it into single files in `dist/scripts/`, so the game does not need `require()`.
- `python tools/simulate.py` shows how the numbers evolve for different play styles; `python tools/calibrate.py` checks them against the design targets.
- `python tools/test_fake_game.py` runs the mod against a fake game (cigarette, joint and cocaine detection, Focus control, stages, debug presets, autotest, guided test session, heart, check-up and detox).
- Both tools need `pip install lupa`.
- To add a new substance: add a substance and at least one product in `src/substances_data.luau`, its lines in `src/substances_lang.luau`, and an entry in `BAR_SPECS` in `src/main.luau` if it should have a bar.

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

Joints (THC) use the same model with their own numbers:

| Variable | Goes up with | Goes down with |
|---|---|---|
| Kick (the high) | +40 per joint | Halves every 4.5 min |
| Level | +40 per joint | Halves every 25 min |
| Tolerance | +6 per joint | 3 points per hour |
| Dependence | +1.5 per joint | 1 point per hour, after 2 h without smoking |

- **Greening out:** the level goes above `90 + tolerance × 0.6`.
- **Craving:** the level drops below `dependence × 0.3`, only from dependence 30.

| | Result |
|---|---|
| First joints | High ~8.5 min |
| Tolerance 50 | High ~5 min |
| Two in a row | High ~13.5 min, no greening out |
| Three in a row | Greening out (four with tolerance 50) |
| 20 joints, one every 20–45 min | First cravings ~1 h after the last one |

Cocaine uses the same model too, with a random dependence roll and a comedown:

| Variable | Goes up with | Goes down with |
|---|---|---|
| Kick (the high) | +40 per bag | Halves every 2.5 min |
| Level | +40 per bag | Halves every 10 min |
| Tolerance | +6 per bag | 6 points per hour |
| Dependence | Random per bag: 0 (30%), 5–10 (40%), 10–15 (22%), 20–30 (8%) | 3 points per hour, after 2 h clean |
| Comedown load | +40 per bag | Halves every 6 min, only once the high is over |

- **Comedown:** strength = load / 80, shown from 10%.
- **Craving:** the level drops below `dependence × 0.25`, only from dependence 20.
- **Overdose:** the level goes above `95 + tolerance × 0.4`.

| | Result |
|---|---|
| One bag | High ~6 min, comedown until ~21 min |
| Two bags 3 min apart | High ~10 min, comedown until ~31 min |
| Three bags 1–2 min apart | Overdose for about a minute and a half |
| Tolerance 100 | High ~3 min |
| Dependence 40 | Craving ~20 min after a bag, withdrawal ~30 min after |

The heart (cocaine only):

| | Goes up with | Goes down with |
|---|---|---|
| Heart (0–100) | +1.5 per bag, +10 per minute of full overdose | 1.5 points per hour, after 2 h clean |

- **Chest pains:** from 30. `0.1 × (heart − 30) / 70` per minute, ×(1 + 2 × high), where the high counts double in an overdose.
- **Overdose limit:** `95 + tolerance × 0.4 − 30 × heart / 100`.

| | Result |
|---|---|
| 20 bags, one every 30 min | Heart 30: chest pains start |
| 40 bags, one every 20 min | Heart 60: ~2.6 pains an hour clean, ~7.7 high |
| Heart 100 | Two bags 1 min apart: overdose |
| Clean | Heart 60 → 30 in about 20 h of play |

## License

MIT. See `LICENSE`.
