# Space to pass

A kart has a shared rounded footprint. The outer width is 1.65 race units. Front to back it is 2.38, as before. The radius is 0.625. This brings the side near the rear tire and rounds in toward the narrower wheels at the front. A square rear hit still transfers momentum. The shape stays the same at every speed and in both seats. The corners do not follow hats, wings or camping gear.

When a CPU driver changes lanes, they now consider how soon an approaching kart will reach them. They ease out of a merge if it would close that lane. This applies between CPUs too. Human steering and the everyday motor, drift, damage, difficulty, item and boost settings are unchanged.

## Reproduce

Use a freshly imported Godot project. The regression suite exercises both seats, reversed body order, yaw, low and high jumps, clean corner clearance, crossing intent and straight rear hits. The study uses the same 60 Hz controller with scripted input. Its steering policy is a diagnostic tool and never runs in a live game.

```sh
"$GODOT" --headless --script res://tests/passing.gd
"$GODOT" --headless --script res://tests/pass_study.gd -- doors
"$GODOT" --headless --script res://tests/pass_study.gd -- laps
```

* `D` rows contain course, seat, initial fore-aft gap, lateral offset, intended side, approach speed, cleared the whole kart, impacts, contact ticks, largest one-tick speed loss, first hit time, best gain and widest excursion. Two local drivers hold full gas. The lead kart starts at 28. A nonzero offset steers out to 2.37. A zero offset holds the centerline. Each trial runs for at most 124 ticks. A missed pass can also mean the road turned or the two drivers converged in speed.
* `L` rows contain course, first driver, difficulty, split screen, power enabled and per-seat measurements. A seated driver starts in the last row, holds gas and makes decisions 12 times per second. The second player uses a different kart. Both respond to actual traffic. Driving-only and normal games use the same steering policy. Four starting drivers, three difficulties, two seat counts, two modes and three parks produce 144 races, or 216 driver finishes per build.
* A closing opportunity starts 3.2–9.4 units behind, within 2.42 laterally and at least 0.75 faster. Passing means getting over 2.49 in front within 153 ticks. Clean means no observed paired contact during that attempt. Simultaneous nearby contacts with a third kart can count against a clean pass. Boxed time counts ticks 1.84–2.8 behind, within 1.8 laterally and within 1.26 in speed. Divide ticks by 60. These figures describe the scripted drivers. Human playtest results will differ.

## Three-park comparison

On Joshua Tree, Yosemite and Olympic, against the prior controller at `4dd2af1`, all scripted drivers finished on both builds. Different collisions change the rest of the race. Counts of opportunities can therefore change even for identical starts.

| Rally | Earlier | Rounded corners and merge check |
| --- | ---: | ---: |
| Observed opportunities across 72 finishes | 901 | 713 |
| Fully cleared | 388 | 485 |
| Clean | 183 | 358 |
| Boxed seconds per driver | 2.70 | 0.61 |
| Contact seconds per driver | 14.50 | 3.51 |
| Clean passes in split screen with items, 24 finishes | 87 of 351 | 111 of 236 |
| Boxed seconds per driver in split screen with items | 3.09 | 0.41 |

The two-body test includes 576 close approaches with starting offsets from 0.82 through 1.72, initial gaps up through 9 and speeds 40 or 45. The earlier box caught the neighboring kart in about 30% of those cases. The rounded shape did so in about 8%. Neither build let a centered, straight-on approach drive through the kart ahead in that speed and gap range.

At the controllers, try the two directions separately. Pull out from a draft, hold a narrow gap through the first bend, then take the same line on a boost. Try following directly into the rear bumper, squeezing the inside at a rail and arriving three-wide at a fork. Look for an unobstructed pass when there is wheel clearance and real impact when there is none.
