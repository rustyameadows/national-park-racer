# California Dreamin’ · Pacific coast

[Trip 02](../../../../docs/road-trips/research/trip/california-dreamin/brief.md) · [Source archive](../../../../geography/fieldwork/california-dreamin/README.md) · [World](http://127.0.0.1:4178/world/trips/california-dreamin/)

| Park in California | Timed route | Explore |
|---|---|---|
| Redwood National and State Parks | REDW · Lady Bird Johnson Grove · 1.387 km × 3 | BALD · Leave the road for the approach bridge, the lower trail and Redwood Creek. Take the ridge drive to Gans Prairie. |
| Mendocino Headlands State Park and Mendocino village | MEND · Heeser Drive · 2.818 km × 3 | Walk to the opening below the bluff. Follow Main Street above Mendocino Bay and cross the mouth of Big River. |
| Highway 1 through Big Sur and Point Sur State Historic Park | PSUR · 10.400 km southbound | See both concrete arches, the high bend and the sand spit from the highway. Follow the station road and walk up to the lantern. |
| Leo Carrillo State Park and its Mulholland approach | LEOC · 8.242 km to North Beach | Visit the sycamore campground, walk to both beaches or fly through the two sandstone windows. |

Distances follow the plan view. The deck, grade and game scale enter the driving simulation separately. Each stop has its own finish and survey frame. Select **X** to race or **Y** to explore. The road trip orders the races, with no timed roads across the gaps.

## How the game uses the study

- [Country](country.py) and [journeys](journeys.py) assemble the selected [lines](../../../../geography/fieldwork/california-dreamin/plan.py). Redwood retains the original [Grove chart](../../../../geography/tour/charts/REDW-line.csv). Heeser Drive closes at the survey station 315 m into the physical road. Keep the streamed scenery flag on the pin and the circuit flag in the timing profile. They serve different purposes.
- [The relief](pacific.py) includes 3,182 inserts with a two-metre pitch, regional posts every 16 m and a 32 m backdrop. The 50 road and trail lines total 79.4 km. Each [fieldbook](atlas.py) is in its own survey zone. Point Sur has a longer north–south extent. The terrain, habitat and cartography readers all use both dimensions.
- [Bridges](structures.py) follow the measured approach and span controls. At Leo Carrillo the race crosses Arroyo Sequit, passes the entrance and comes back below the same highway deck. The [drive](../../../../apple/Parkbound/ExploreSession.swift) chooses its level by height and travel direction. Try the **Out to the beach** guide and hand control back while underneath.
- [Water](tidewater.py) joins connected stream records before cutting the banks. [Little Sur](lagoon.py) uses the [outline](../../../../geography/fieldwork/california-dreamin/data/lagoon.json) of the sand spit and water on one aerial date. Flow, tide, spray and the width of smaller streams are interpretations.
- [Rock windows](windows.py) use the ground survey for the crest and the field photographs for the openings. A height field alone closes the arches. Two layers from the final geometry let the [camera](../../../../apple/World/RidgeBanks.swift) distinguish surf, ceiling and upper surface. The number of passages at each location is checked after export.
- [Structures](settlements.py) use classified returns in Mendocino, aerial outlines at Point Sur and authored details. The tents are seasonal scenery. [Trees](flora.py) and [ground cover](scatter.py) use the surface and plant-height studies. The [Metal renderer](../../../../apple/Renderer/California.h) handles the coast, inland haze, grove light and surf.
- [Sound](../../../../apple/World/RidgeSound.swift) follows the listener. [The bank geometry](../../../../apple/World/RidgeBanks.swift) supplies one exposed water vertex per occupied 4 m cell along each channel. The falloff reaches 184 m at Redwood and 96 m on the coastal creeks. Fixed 16 m terrain posts give the distance to the sea. Each seat uses its own wheel height under Pacific Coast Highway. [Tests](../../../../apple/Tests/BlueRidgeTests.swift) check the dry grove, both creeks, a high camera, the surf and two drivers at the same crossing.
- Each park supplies four drives, four photo briefs and five ranger searches. The 66 starts include those drives. A further 24 on-foot placements are paired with road entries. [Cameras](cameras.json) contain X, Z, target X, target Z, height above the surface, pitch and field of view. The final shot for each code is its destination card.

For access, field conditions and credits use the [individual briefs](../../../../docs/road-trips/research/trip/california-dreamin/brief.md). The game uses closed-course staging and allows views from the air. In particular, the lightstation sequence depicts a guided site.

## Rebuild and check

Use Python 3.14 and Node from the repository root. The inputs for the generator are committed. Use a fresh directory outside the checkout for each export.

```sh
ca=web/gpu/parks/california
work="$(mktemp -d)"
python3 -m venv "$work/env"
. "$work/env/bin/activate"
python -m pip install -r "$ca/requirements.txt"
python -B geography/fieldwork/california-dreamin/verify.py --replay
python -B "$ca/bake.py" "$work/raw" --surveys "$work/CaliforniaSurveys.bin"
cmp "$work/CaliforniaSurveys.bin" apple/Assets/CaliforniaSurveys.bin
python -B web/gpu/parks/blue_ridge/export.py "$work/raw" "$work/game"
python -B web/gpu/assetio.py stage "$work/game" "$work/staged"
python -B "$ca/verify.py" --bundles "$work/staged/bundles"
python -B web/gpu/assetio.py verify --tracked --game "$work/game"
```

[Verify](verify.py) compares the actual packed surfaces, river edges, laps, grade, starts and guides to the study. To accept an intentional line change, inspect the revised fit, run `python -B "$ca/verify.py" --write` and include [the measurements](../../../../game-guide/measurements/california-lines.json). Match the survey binary and [its checksum](../../../../apple/Platform/RoadTerrain.swift). Review and record the changed pages under [the asset conventions](../../../../AGENTS.md).

On the Mac, install the WebP command-line tools for the card comparison. Keep the 4K review in a fresh local folder.

```sh
apple/Tools/build.sh --generate
app=apple/.build/DerivedData/Build/Products/Release/Parkbound.app
apple/Tests/RoadTripTests.sh
apple/Tests/BlueRidge.sh "$app/Contents/Resources"
apple/Tests/California4K.sh "$app" "$work/review"
python -B apple/Tools/ridge_cards.py "$work/review/Angles" --app "$app" --california --encode-only --compare
python -B apple/Tools/check_coverage.py "$app" --require-clean --require-california
```


Inspect the cold camera captures in `Angles` before replacing the 70 desk cards. The weather and driving passes have already advanced the clock. To refresh cards, rerun the comparison command without `--compare` and rebuild the app. Follow [the local book workflow](../../../../game-guide/README.md) for the route graphics, timing traces and film.
