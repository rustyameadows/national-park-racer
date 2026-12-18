# PARKBOUND Race lab

A local, read-only viewer of single-player race balance. Open the generated
`balance.html` in a modern browser. All images, fonts, scripts and recorded
races are embedded. It makes no requests, reads no controller data and has no
connection to a live race. Changing the controls never changes the game.

- **Race balance** pairs current Rally with one experiment. Scrub the trace,
  jump to a rival boost, or open Race moments for item and drift events.
  Compare driving styles, settings and parks in the tables below the replay.
- **AI drivers** exposes the eleven rivals' actual throttle, boosts, drift
  kicks, decisions and sources of charge. Select one to see its profile.
  The final panel checks whether it could spend at a favorable opening.
- **Boosts & drift** computes the time to refill each cell and the two
  independent rewards from releasing a slide. Drift tests start with an
  empty bank, full gas and the shipped settings.
- **Item odds** shows the distribution at contact for a kart with an open
  slot. Aurora is rolled separately. The remaining weights are normalized.
- **Kart pace** compares acceleration, boost and a one-second lift on a flat
  road. Distance uses actual kart progress in the isolated engine test.

## Rebuild

Use Python 3, Godot 4.5.1, Git, the game sources and an existing web build's
`art` folder. Export `GODOT` if the binary is not on PATH. Run from the project
root. Keep the working directory outside the Godot project.

```sh
export GODOT=/path/to/godot
ART=/path/to/parkbound-web-build/art
LAB="$(mktemp -d)"
echo "$LAB"
for series in sample pair pace95 pace98 lift
do
  python3 "tests/balance/$series.py" "$LAB/trials" --jobs 4 --seeds 4 || break
done
python3 tests/balance/build.py "$LAB/trials" "$ART" "$LAB/balance.html" --seeds 4
```

Use the same seed count in every step. One gives a quicker development build.
Rerun a command to resume interrupted work. Use a fresh directory after a game,
track or test change. Each series checks the fingerprint before reusing data.
The viewer embeds the latest Git revision touching the simulation inputs.
Always use a clean revision when sharing a snapshot.

The series use isolated copies of the game scripts and read data from
the course files. No race scripts in the checkout are patched. The regular
`tests/race_runs.gd` driver sends inputs at 12 Hz. The simulation and observer
run at 60 Hz. Extra experiment files extend the same sampler. The lift series
changes the existing lift test driver to use the casual boost policy too.

## What the release comparison measures

Every race starts Maple fifth on dry roads and runs three laps, with eleven
AI drivers. The four input programs vary boost use, cornering and pedal
release. The clean-line program changes several inputs together, so its
advantage cannot be attributed solely to drifting. The brief-lift program
lets off for roughly 0.5 seconds per seven-second cycle on the input clock.
These deterministic experiments cannot predict human win rates.

The full build includes 13 courses × 4 input programs × 11 item-enabled
settings × 4 matched seeds, plus 52 boosts-only and 39 driving-only runs.
The seeds are 2026, 18, 733 and 4171. No-pickup modes need only one draw seed.
Holding all charges and trying to spend them send identical inputs when
charges and items are disabled. The viewer reuses this trace once per course.

The green line is current Rally. Each orange line comes from its own Godot
simulation. A 98% experiment changes the baseline for two seats, before
oscillation, corner caution, caps and traffic. It does not peg their pedals
at 98%. Pip and Dash are those seats when Maple is the player. Changing the
human character rotates the roster. Paired random streams do not guarantee
the same items since position and pickup history affect every draw.

Gap uses unwrapped race progress divided by the course HUD scale. Above zero
means Maple leads. All lead, proximity and boost measurements stop when the
first kart finishes. Official player placement comes from the completed
race. Proximity counts time within ten course meters along the same branch,
regardless of lane. A close lead requires Maple to be leading at the same
time. Each run has equal weight. Action timestamps are rounded to hundredths
of a second. The chart samples every 15 ticks and includes the flag. A gap
two seconds after an action includes everything else that happened then.
Switching the front rival does not track the previous driver.

The calculators model a clean surface under set conditions. The decision
example assumes an opening, constant curvature, a middle reaction time and
no jump, active effect or collision. It evaluates eligibility at a single
decision. Timing, course and traffic can delay a real spend further.

## Verify

Node is needed for calculator parity. The interaction suite also uses
`playwright-core` and Chromium. If needed set `NODE_PATH` and `CHROMIUM` to
your existing installations.

```sh
python3 tests/balance/verify.py
python3 tests/balance/sample.py "$LAB/trials" --verify --seeds 1 --jobs 2 \
  --parks JOTR YOSE OLYM BRCA --scenarios stock --styles casual line coast
node tests/balance/test.cjs "$LAB/balance.html" "$LAB/screens"
```

The first command compares the calculators to Godot. The second repeats
baseline trials without instrumentation and checks every original output
field. The third decodes every replay, checks the boost ledger for every
seat, exercises all controls and checks nine viewport sizes. Point it at
a loopback URL instead of the file to test a served copy.
