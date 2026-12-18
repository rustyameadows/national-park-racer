# Racing playtest

## Try it in the game

Select **Joshua Tree** and **Rally**. Open **Trip settings → Starting position → 12th** in the browser. On Linux, press F3 or tap ZL at the desk. The normal start is fifth. Pick Maple for a baseline, June for quick starts, Dash for top speed or Riff for drift charge.

* Start with **Trip settings → Race format → Driving only**. On desktop use **I** or **X** at the course desk to cycle formats. Watch the five gear segments as you launch. Tuck in behind another kart, wait for the DRAFT line to fill and move into open space. Try the same pass by pulling out early. Repeat with **Boosts only**, then **Full race**.
* Hold A through the lights. Use the left stick to drive and the right stick to orbit. Tap ZL or ZR without letting up on A. Try a second race with **Auto gas** on. You still steer, brake, drift and use items.
* Hold R into a bend and release to bank a drift. Draft or make a clean close pass for more charge. At Wind Window, try the left line with boost when the teal gates show a gust.
* Go through one of the four identical question-mark pins. Check that the pin flips to match the item on the HUD. Press L to use the item while holding A. When you pick up a Sunburst, fill the meter and keep the item. The item should read **Saved for later**. Press L, pass another item row, spend two boosts, then press L again. The first press preserves the refill and the last restores both charges. For a Stone, wait for a name by the badge. The hit cue identifies the driver who actually took the hit. A gust works best just behind a cluster. It also clears tumbleweeds.
* To try a comeback, wait four seconds at the start. Any lane can yield Aurora Run if you're seventh or further back. The draw gets more favorable as you fall behind sixth. The run duration depends on the gap and the number of racers ahead. The assist takes a line through traffic, then hands back steering as the gap closes. Steer to bias that line or brake to take over at once.

For Explore, hold A and tap ZL, ZR or Y. Look for the gold BOOST indicator beside the speedometer. Each button gives the same 1.38-second burst. Hold it with A to sustain boost. Press B to end it. A parked kart must stay still when either trigger is pulled alone. Open the pause menu, hold a trigger, then resume. Release it and pull again for a fresh boost.

On a standard pad, L and R mean LB and RB. The two triggers are LT and RT. On a keyboard, W is gas, A and D steer, S brakes, Space drifts, Shift boosts, E fires and T toggles Auto gas.

## Reproduce the tests

Use Godot 4.5.1 and Python 3. Run from the project root. Set `GODOT` to the binary path if it is outside PATH.

```sh
export GODOT=godot
"$GODOT" --headless --import
"$GODOT" --headless --script res://tests/momentum.gd
"$GODOT" --headless --script res://tests/mystery.gd
"$GODOT" --headless --script res://tests/supplies.gd
"$GODOT" --headless --script res://tests/effects.gd
"$GODOT" --headless --script res://tests/racing.gd
"$GODOT" --headless --script res://tests/controls.gd
"$GODOT" --headless --script res://tests/free_roam.gd
"$GODOT" --headless --script res://tests/contact.gd
"$GODOT" --headless --script res://tests/race_runs.gd -- JOTR 0 1 attack 12 0 dry
```

The last command plays one whole race. The arguments are park code, driver index, difficulty, strategy, grid position, launch delay in seconds, grip preset, format (`standard`, `boosts` or `driving`) and optional integer draw seed. The test driver defaults to seed 2026. In the matrix, `--seeds auto` gives each course, kart, difficulty and start combination its own repeatable seed, shared across input strategies. A normal race gets fresh randomness. A failed race exits with an error. The matrix script runs every combination supplied. It prints progress to standard error and a JSON object per race to standard output.

```sh
python3 tests/race_matrix.py --drivers "0 1 5 9" --styles "coast casual save_lap line hold" --start "12 5" --seeds auto > draws.jsonl
python3 tests/race_matrix.py --drivers "0 1 5 9" --styles "casual line" --start "12 5" --rules "driving standard" > field.jsonl
python3 tests/race_matrix.py --drivers "0 1 5 9" --styles "hold reserve" --start "12" > charge.jsonl
python3 tests/race_matrix.py --drivers "0 1 2 3 4 5 6 7 8 9 10 11" --styles "casual line attack" > roster.jsonl
python3 tests/race_matrix.py --parks "JOTR YOSE OLYM BRCA" --drivers "0 5 8 11" --levels "1 0 2" --styles "casual line attack plain" > levels.jsonl
python3 tests/race_matrix.py --parks "JOTR YOSE OLYM" --drivers "0 2 6 8" --styles line --delay "2.5 4.5 7.5" > delays.jsonl
python3 tests/race_matrix.py --parks "JOTR YOSE OLYM" --drivers "0 8" --start 5 --styles "attack late" --surface "dry wet grit snow" > grip.jsonl
```

The defaults are all 13 courses, Rally, grid position 12, no delay and dry grip. Each race uses the complete fixed-step race simulation with 11 rivals. A scripted driver makes decisions at 12 Hz. The simulation runs at 60 Hz. The driver reads bend, position, traffic and supply state. It cannot move karts directly or change opponents' decisions. All place changes during the race happen through driving. Treat the results as repeatable comparisons of strategies. They cannot predict how often people will win.

| Strategy | Inputs |
| --- | --- |
| cruise | Full gas and simple steering back toward the middle |
| casual | Modest steering with a varying line, gas, items and boosts, no drift |
| coast | Same steering, gas and item use as casual. Never drift or spend a boost |
| save_lap | Same as casual. Start spending boosts on lap two |
| line | Steer toward apexes, drift and spend boosts on exits, use pickups promptly |
| hold | Same line and item use, never spend a charge. A stored Sunburst can fill the item slot |
| reserve | Use the same line and items. Keep one charge until the last tenth of the final lap |
| attack | Aim for the inside, attempt cuts, save charge for ramps and wait for targets |
| plain | Drive the line with all pickups disabled for the entire field |
| drift | Drive the line and spend boosts while declining pickups. Rivals still use items |
| items | Drive the line and use items without drifting or spending boost |
| late | Drive the line and brake for 2.5 seconds after the first lap |

`finish` uses the timing line, `laps` shows positions at each lap, and `first` is seconds to first taking the lead or −1. A `runs` entry records a completed Aurora, including the gap to sixth, actual duration and positions. A run cut off by the finish appears only among activations in `power`. The latter uses the badge indices from `items.gd`. The `effects`, `tags`, `gusts`, `wakes` and `blocks` counts cover the whole field. Use `stone_hits`, `trap_hits`, `shoved`, `spins` and `boosts` for the test driver's own results. Distances and speed in these logs use simulation units. The speedometer also applies each course's map scale.

### Reading the item tests

The observer in `tests/supply_log.gd` runs only in headless test races. For each driver `attempts` counts successful draws plus misses with an empty slot on the main road. `misses` excludes drivers carrying an item, airborne above pickup height, on another branch, under rescue or using Aurora. `consecutive` gives the longest run of misses on eligible crossings. `occupied_rows` tracks rows passed while carrying an item. Player `draws` entries give row number, place, distance behind sixth in simulation units, item index (−1 for a miss) and time.

## Five-speed playtest results

The flat test uses a level straight and Joshua Tree's speedometer scale. In the old build (3e72990), Maple reached 98% of cruising speed in 2.43 seconds. With the five-speed gearbox it takes 4.30 seconds. A one-second lift at full speed now leaves 89 km/h. After another second on the gas, Maple reaches 97.6 km/h.

| Maple, km/h | 1 s | 2 s | 3 s | 4 s | Cruise | One boost |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Previous | 46.5 | 87.5 | 95.6 | 95.8 | 95.8 | 134.0 |
| Five gears | 43.1 | 74.5 | 91.4 | 101.0 | 105.1 | 128.1 |

The same simulated corner, entered at 97.8 km/h with the same steering input, gave 73.7 km/h at the inside exit and 65.2 km/h on the wide line. In a separate two-kart test, 65 ticks in the slipstream let Maple pass without contact. Moving out immediately left Maple behind.

Across 416 matched dry Rally races per build, each row below covers 13 courses, four karts and two grid positions. Both builds used the same 12 Hz input scripts and 20 Hz observer. For the previous Driving Only comparison the test harness turned off starting charges, earning, spending and pickups for all karts. The old menu had no such setting. Near-rival time is the pooled fraction of eligible driving time. Alongside time is the mean number of seconds per race.

| Format and strategy | Near rival, previous | Near rival, new | Alongside, previous | Alongside, new | New wins out of 104 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Driving only, casual | 85.4% | 93.4% | 43.2 | 80.4 | 22 |
| Driving only, line | 12.6% | 77.5% | 4.8 | 42.9 | 82 |
| Full race, casual | 87.5% | 90.1% | 71.8 | 62.0 | 4 |
| Full race, line | 48.4% | 49.1% | 28.9 | 25.2 | 56 |

In the casual full races, rivals spent an average of 21.0 charges each, down from 32.3. Repeated position exchanges fell from 90.3 to 61.4 per race. The driver made 4.9 clean passes on average, up from 2.9. Skilled drivers can still open a large gap. Across the full races with the line strategy, the longest stretch without a nearby rival averaged 53 seconds.

In a separate full-race comparison the player started twelfth in every run. Each strategy covered the same 52 course and kart combinations. The driver saving every boost improved from an average finish of 10.56 to 6.29. Holding one in reserve won 38 of 52 races. Spending promptly on exits won 26 of 52. These are fixed test cases, so the win counts should be read as results for these particular inputs.

## How to read the race comparisons

The observer in `tests/duels.gd` samples at 20 Hz after the first four seconds of racing. It ignores rescues, finished drivers, very slow karts and other routes through a fork. Only the test harness collects these measurements. There is no player tracking in the game.

* `close_s` counts time within roughly a third of a second of at least one rival, using the player's current speed and unwrapped course progress. Divide by `racing_s` for the fraction of eligible time. The `unpowered_` pair excludes active boost, Aurora, Gust, Firefly Trail and its wake.
* `alongside_s` counts seconds with a rival within one kart length along the course and 4.5 units across it. Two opponents together count once. `duels` counts each individual pairing that lasts at least 0.45 seconds. `quiet_max_s` is the longest spell without a rival in the close window.
* `passes` and `lost` require going from a full kart length behind to a full length ahead or vice versa. `repeat_passes` counts further exchanges against the same rival in either direction. `clean_passes` excludes active surges, spins, gust hits and heavy impacts on either driver in the previous 1.3 seconds. This observer has a different job from the in-game close-pass bonus.
* The matrix repeats a fixed input strategy on different courses and karts. Its win rates are comparisons between builds. A human player may have a different experience.

See [web tests](../web/README.md) for controller checks against the actual WebGL build. The browser tests simulate the controller and check the visible speedometer, charge cells and boost bar.
