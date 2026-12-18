# Racing playtest

## Try it in the game

Select **Joshua Tree** and **Rally**. Open **Trip settings → Starting position → 12th** in the browser. On Linux, press F3 or tap ZL at the desk. The normal start is fifth. Pick Maple for a baseline, June for quick starts, Dash for top speed or Riff for drift charge.

* Start with **Trip settings → Race format → Driving only**. On desktop use **I** or **X** at the course desk to cycle formats. Watch the five gear segments as you launch. Tuck in behind another kart, wait for the DRAFT line to fill and move into open space. Try the same pass by pulling out early. Repeat with **Boosts only**, then **Full race**.
* Hold A through the lights. Use the left stick to drive and the right stick to orbit. Tap ZL or ZR without letting up on A. Try a second race with **Auto gas** on. You still steer, brake, drift and use items.
* In **Boosts only**, start at the front and spend your last cell. Hold A on the road after the burst. At speed the first cell takes 5.5 seconds, even with no one ahead. Keep holding the trigger to check that the boost stays banked. Release it and pull again to fire. Repeat with Auto gas.
* Hold R while steering into a bend. Look for the three drift stages. Release R for an immediate kick and banked charge. Fill all three cells and try again. The same kick should still fire. Driving Only should never give a kick. Draft or make a clean close pass for more charge. At Wind Window, try the left line with boost when the teal gates show a gust.
* Go through one of the four identical question-mark pins. Check that the pin flips to match the item on the HUD. Press L to use the item while holding A. When you pick up a Sunburst, fill the meter and keep the item. The item should read **Saved for later**. Press L, pass another item row, spend two boosts, then press L again. The first press preserves the refill and the last restores both charges. For a Stone, wait for a name by the badge. The hit cue identifies the driver who actually took the hit. A gust works best just behind a cluster. It also clears tumbleweeds.
* To try a comeback, wait four seconds at the start. Any lane can yield Aurora Run if you're seventh or further back. The draw gets more favorable as you fall behind sixth. The run duration depends on the gap and the number of racers ahead. The assist takes a line through traffic, then hands back steering as the gap closes. Steer to bias that line or brake to take over at once.

For Explore, hold A and tap ZL, ZR or Y. Look for the gold BOOST indicator beside the speedometer. Each button gives the same 1.38-second burst. Hold it with A to sustain boost. Press B to end it. A parked kart must stay still when either trigger is pulled alone. Open the pause menu, hold a trigger, then resume. Release it and pull again for a fresh boost.

On a standard pad, L and R mean LB and RB. The two triggers are LT and RT. On a keyboard, W is gas, A and D steer, S brakes, Space drifts, Shift boosts, E fires and T toggles Auto gas.

## Two-player playtest

Choose **2P race** in the local web build. See [how to join](../web/README.md#two-players-on-one-screen). Try the following with two controllers, including two of the same model.

* Leave P1 on the grid and race P2. Swap after a restart. On the back row, the waiting kart should stay put. Other racers can bump a stationary kart on the middle row.
* Orbit one view while steering the other. Try opposite turns, a simultaneous hop and boost, and side-by-side pickup lanes. Each charge, item and hit belongs to one driver. The gold and mint markers on the map track the two cars.
* Turn on Auto gas for only one driver. Disconnect the other controller, rejoin and resume. Both clocks pause together. Try **Use keyboard** in the vacant seat.
* Send the drivers a long way apart, then finish in each order. The first finisher's time and place lock. The second driver keeps a clear road. Compare the best laps and the gap, then rematch from either side.

The headless suite covers all 132 ordered driver pairings in both starting rows, collisions and item ownership, both finishing orders and a sub-frame finish. The scene test checks two views of the same course, separate engine sounds, camera controls, automatic routes and restarting with the gas held. The route matrix runs one three-lap race per course in each of the three formats, with steering and button inputs supplied to both drivers. Run these after importing the project.

```sh
"$GODOT" --headless --script res://tests/split.gd
"$GODOT" --headless --script res://tests/split_view.gd
for mode in full boosts driving; do
  "$GODOT" --headless --script res://tests/split_courses.gd -- "$mode" || exit 1
done
```

The [browser checks](../web/README.md#verification) use simulated Gamepad API devices on different browser indices. They read the rendered instruments and test assignment, controller loss, rejoining, pause and restart. A physical Bluetooth playtest is still useful for latency, wireless sleep and button mapping.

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
python3 tests/race_matrix.py --drivers "0 1 5 9" --styles "coast lift casual" --start "12 5" --seeds auto > throttle.jsonl
python3 tests/race_matrix.py --drivers "0 1 5 9" --styles "coast lift" --rules driving --start "12" --seeds auto > engine.jsonl
python3 tests/race_matrix.py --parks "BRCA JOTR OLYM" --drivers "0 1 5 9" --styles "coast slide casual line" --rules "standard boosts" --start 12 --seeds auto > corners.jsonl
python3 tests/race_matrix.py --parks "JOTR YOSE OLYM BRCA" --drivers "0 1 5" --styles "casual line" --surface "wet snow grit" --delay 4 --start 12 --seeds auto > weather.jsonl
python3 tests/race_matrix.py --parks "JOTR OLYM YOSE" --drivers "0 1 2 3 4 5 6 7 8 9 10 11" --levels "1 0 2" --styles line --seeds auto > levels-by-driver.jsonl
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
| lift | Same as coast, with the gas released for the last half second of every seven seconds |
| slide | Same steering and item logic as coast. Hold drift through bends and release on exit, never spend a stored boost |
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

## Boost refill on the road

Pulling clear of the pack could leave a driver waiting over two minutes for another charge. Full gas on firm ground now earns charge at speed. After a burst ends, each cell takes 5.5, 8 and 12 seconds respectively. A continuous draft at full speed brings the first down to about 2.25 seconds. Every kart uses the same rule. The existing bonuses for drifting, passing and pursuit still apply.

The table compares 32 matched Full Race runs per build on Rally. The casual script held the gas, steered, used items and spent boosts without drifting. It started fifth or twelfth on four courses with four drivers. The runs used the same seeds and the same wait counter on all three builds.

| Version | Median wait | 90th percentile | Longest | Player boosts/min | Per rival/min | Wins |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Earlier five-speed build `981852e` | 8.8 s | 19.5 s | 42.2 s | 5.8 | 7.6 | 1 |
| Previous Rally build `033fd6b` | 12.2 s | 47.3 s | 140.6 s | 3.7 | 4.7 | 14 |
| Road refill | 5.4 s | 5.5 s | 9.5 s | 10.3 | 4.7 | 27 |

The longest wait with road refill came on a loose stretch at Joshua Tree. Maple's longest wait from fifth there fell from 41.15 to 5.48 seconds. Rally now rewards frequent use more strongly. In a separate eight-course comparison starting last without using manual boosts, the script still won 11 of 32 Full Races and 7 of 32 Boosts Only races on both builds. Across all 13 courses, three difficulties and both boost formats, Maple's longest wait in 78 runs was 6.5 seconds.

The harness records `refill_s` after a driver has spent a boost. It counts time with less than a whole charge, excluding the running burst, spin, recovery and Aurora. It stops at the first ready frame. The table pools positive waits, including elapsed time in an unfinished wait at the finish (`unfinished_refill_s`), and uses nearest-rank percentiles.

```sh
python3 tests/race_matrix.py --parks "JOTR OLYM YOSE BRCA" --drivers "0 1 5 9" --levels 1 --styles "casual line" --rules "standard boosts" --start "5 12" --seeds auto > refill.jsonl
python3 tests/race_matrix.py --parks "JOTR OLYM YOSE BRCA WHSA GRSM SUCR MORA" --drivers "0 1 5 9" --levels 1 --styles "casual coast" --rules "standard boosts" --start 12 --seeds auto > refill-control.jsonl
python3 tests/race_matrix.py --drivers 0 --styles casual --rules "standard boosts" --levels "0 1 2" --start 5 --seeds auto > refill-parks.jsonl
```

## Earlier handling results (`033fd6b`)

Maple's flat-road run in Joshua Tree reached second, third, fourth and fifth at 1.07, 2.28, 3.82 and 5.68 seconds. It took 7.75 seconds to reach 98% of cruising speed, up from 4.30 seconds at `981852e`. A second off the gas took the kart from 105.1 to 72.9 km/h. A second back on the gas recovered to 82.4. All 12 karts took between 6.92 and 8.73 seconds to reach 98% of their own cruising speeds. A light brush left Maple at 105.1 km/h and a hard hit left it at 85.9 after 26 ticks.

| Same test corner | Hold until | Kick duration | Extra distance in kart lengths |
| --- | ---: | ---: | ---: |
| First stage | 0.50 s | 0.36 s | 1.7 |
| Second stage | 0.83 s | 0.68 s | 3.1 |
| Third stage | 1.23 s | 1.06 s | 5.4 |

Charge time depends on corner, kart and speed. Each comparison uses the same entry speed and steering. The distance gain is measured 1.6 seconds after release against a kart taking the same corner with the same drift input and the kick disabled. A full bank still allows all three stages.

### What changed in a full race

The `throttle.jsonl` test covers 13 courses, four drivers and both grid positions. Each row below uses Rally with pickups enabled. All three strategies use items, which can give a speed advantage. None of these drivers drift. The previous build used fixed pickups, so the before and after comparison measures the whole update. The paired throttle comparison within this build uses the same draw seeds.

| Inputs | Average finish in 104 races | Wins in 104 | Wins from 12th in 52 |
| --- | ---: | ---: | ---: |
| Previous, steady gas without manual boost | 10.24 | 0 | 0 |
| Steady gas without manual boost | 2.78 | 42 | 23 |
| Lift half a second every seven seconds, no manual boost | 4.99 | 8 | 3 |
| Steady gas and manual boost | 1.97 | 63 | 31 |

At the top of fifth, the steady driver without manual boost was faster in 1,908 of 2,006 nearby comparisons on ordinary power (95%). Including opponents using boosts, slipstreams or other advantages, it was faster in 6,723 of 11,000 comparisons (61%). These are time samples. A single overtake can contribute several samples. In Driving Only, starting last with all boosts and items disabled, steady gas won 50 of 52 and lifting won 35. The steady run averaged 7.7 seconds less per race.

The casual script missed 15 out of 3,138 eligible pickup rows (0.5%). Previously it missed 973 out of 3,082 (31.6%). A held item, including a saved refill, blocks another draw.

The open-road throttle test averaged 76.4% Friendly, 85.3% Rally and 98.5% Expert. All three settings use the same engine limits. The skilled `line` script won 36 of 36 on Friendly and 36 of 36 on Rally across Joshua Tree, Olympic and Yosemite. It won two on Expert, with an average finish of 5.78. A driver who knows every turn can build a large lead on Rally. Human testing will tell us whether that happens too easily.

### Where drifts matter

In `corners.jsonl`, `slide` adds the drift button to `coast`. Both scripts drive from 12th with Rally opponents and leave stored boosts untouched. They use the same steering and item rules. Different speeds lead to different encounters and item draws. Each cell below represents four full races, one for each test kart.

| Course | Average time without drift | Average time with drift | Finishes without drift | Finishes with drift |
| --- | ---: | ---: | --- | --- |
| Bryce Canyon | 309.69 s | 287.47 s | 6, 7, 11, 3 | 1, 1, 2, 1 |
| Joshua Tree | 165.54 s | 156.45 s | 3, 1, 7, 1 | 1, 1, 1, 1 |
| Olympic | 134.73 s | 124.14 s | 2, 2, 2, 1 | 1, 1, 1, 1 |

Bryce Canyon was the toughest for a driver who skips drifts. In Boosts Only, the same four Bryce runs finished 12, 8, 12 and 10 without drift, and all four won with drift. The gap survives removing pickups. Watch whether the switchbacks ask for too much repeated input on a real controller.

The separate `weather.jsonl` set starts all 72 races four seconds late in 12th place. It covers wet, snow and grit grip presets across four courses. The casual script won 14 of 36 and reached the podium in 25. The skilled line script won 34 of 36. These runs stress driving physics under different grip levels. They do not simulate local climate.

## Earlier five-speed results (981852e)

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

* `close_s` counts time within roughly a third of a second of at least one rival, using the player's current speed and unwrapped course progress. Divide by `racing_s` for the fraction of eligible time. The `unpowered_` pair excludes active boost, drift kicks, Aurora, Gust, Firefly Trail and its wake.
* `fifth_s` counts time in fifth. `top_s` requires fifth and at least 98% of this kart’s normal top speed, without a draft or active surge and outside the 1.3-second hit and surge window. `faster / near_pairs` is the share of nearby rival observations in that window where the player was traveling faster. This includes attacking rivals on the same branch within 20 simulation units. `plain_wins / plain_pairs` applies the same draft and recent hit or surge exclusions to the rival. Samples describe relative speed, not completed passes.
* `kicks` counts releases at each of the three stages. `rival_pace` classifies rival samples in the order ordinary, boost, drift kick, other item, draft. A simultaneous boost takes precedence. `attacks` uses the same order when a rival matches or beats the player's speed during a top-speed comparison.
* `alongside_s` counts seconds with a rival within one kart length along the course and 4.5 units across it. Two opponents together count once. `duels` counts each individual pairing that lasts at least 0.45 seconds. `quiet_max_s` is the longest spell without a rival in the close window.
* `passes` and `lost` require going from a full kart length behind to a full length ahead or vice versa. `repeat_passes` counts further exchanges against the same rival in either direction. `clean_passes` excludes active surges, spins, gust hits and heavy impacts on either driver in the previous 1.3 seconds. This observer has a different job from the in-game close-pass bonus.
* The matrix repeats a fixed input strategy on different courses and karts. Its win rates are comparisons between builds. A human player may have a different experience.

See [web tests](../web/README.md) for controller checks against the actual WebGL build. The browser tests simulate the controller and check the visible speedometer, charge cells and boost bar.
