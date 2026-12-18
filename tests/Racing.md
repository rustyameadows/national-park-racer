# Racing playtest

## Try it in the game

Select **Joshua Tree** and **Rally**. Open **Trip settings → Starting position → 12th** in the browser. On Linux, press F3 or tap ZL at the desk. The normal start is fifth. Pick Maple for a baseline, June for quick starts, Dash for top speed or Riff for drift charge.

* Hold A through the lights. Use the left stick to drive and the right stick to orbit. Tap ZL or ZR without letting up on A. Try a second race with **Auto gas** on. You still steer, brake, drift and use items.
* Hold R into a bend and release to bank a drift. Draft or make a clean close pass for more charge. At Wind Window, try the left line with boost when the teal gates show a gust.
* Press L to use an item. For a Stone, wait for a name by the badge. The hit cue identifies the driver who actually took the hit. A gust works best just behind a cluster. It also clears tumbleweeds.
* To try a comeback, wait four seconds at the start. Look for an Aurora in a middle lane. Its duration depends on the gap and the number of racers ahead. The assist takes a line through traffic, then hands back steering as the gap closes. Steer to bias that line or brake to take over at once.

For Explore, hold A and tap ZL, ZR or Y. Look for the gold BOOST indicator beside the speedometer. Each button gives the same 1.38-second burst. Hold it with A to sustain boost. Press B to end it. A parked kart must stay still when either trigger is pulled alone. Open the pause menu, hold a trigger, then resume. Release it and pull again for a fresh boost.

On a standard pad, L and R mean LB and RB. The two triggers are LT and RT. On a keyboard, W is gas, A and D steer, S brakes, Space drifts, Shift boosts, E fires and T toggles Auto gas.

## Reproduce the tests

Use Godot 4.5.1 and Python 3. Run from the project root. Set `GODOT` to the binary path if it is outside PATH.

```sh
export GODOT=godot
"$GODOT" --headless --import
"$GODOT" --headless --script res://tests/racing.gd
"$GODOT" --headless --script res://tests/controls.gd
"$GODOT" --headless --script res://tests/free_roam.gd
"$GODOT" --headless --script res://tests/contact.gd
"$GODOT" --headless --script res://tests/race_runs.gd -- JOTR 0 1 attack 12 0 dry
```

The last command plays one whole race. The arguments are park code, driver index, difficulty, strategy, grid position, launch delay in seconds and grip preset. A failed race exits with an error. The matrix script runs every combination supplied. It prints progress to standard error and a JSON object per race to standard output.

```sh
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
| line | Steer toward apexes, drift and spend boosts on exits, use pickups promptly |
| attack | Aim for the inside, attempt cuts, save charge for ramps and wait for targets |
| plain | Drive the line with all pickups disabled for the entire field |
| drift | Drive the line and spend boosts while declining pickups. Rivals still use items |
| items | Drive the line and use items without drifting or spending boost |
| late | Drive the line and brake for 2.5 seconds after the first lap |

`finish` uses the timing line, `laps` shows positions at each lap, and `first` is seconds to first taking the lead or −1. A `runs` entry records a completed Aurora, including the gap to sixth, actual duration and positions. A run cut off by the finish appears only among activations in `power`. The latter uses the badge indices from `items.gd`. The `effects`, `tags`, `gusts`, `wakes` and `blocks` counts cover the whole field. Use `stone_hits`, `trap_hits`, `shoved`, `spins` and `boosts` for the test driver's own results. Distances and speed in these logs use simulation units. The speedometer also applies each course's map scale.

See [web tests](../web/README.md) for controller checks against the actual WebGL build. The browser tests simulate the controller and check the visible speedometer, charge cells and boost bar.
