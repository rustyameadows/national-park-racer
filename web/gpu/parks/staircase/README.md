# The Grand Staircase · Utah

[Trip 04](../../../../docs/road-trips/research/trip/grand-staircase/brief.md) · [Source archive](../../../../geography/fieldwork/grand-staircase/README.md) · [Local World chapter](http://127.0.0.1:4178/world/trips/grand-staircase/)

| Park | Timed route | Explore |
|---|---|---|
| Bryce Canyon National Park | BRCA · Navajo Loop · 1.801 km × 3 | AMPH · From Sunset Point, walk down Wall Street or follow the rim to the windows. The lodge road leads to the green roof behind the rim. |
| Grand Staircase–Escalante National Monument | HOGB · The Hogback · 9.990 km | From Scenic Byway 12, take the bridge across Calf Creek. Follow the walking trail to the pool. The other waterfall has its own approach beyond the ridge. |
| Grand Staircase–Escalante National Monument | LCYN · Long Canyon · 10.780 km | Leave Burr Trail Road at the turnout for Singing Canyon. Listen for the echo. Farther east, stop at Slickrock camp and choose **Wake for sunrise** in Explore activities. |
| Capitol Reef National Park | BURR · Burr Trail Switchbacks · 6.230 km | Take the upper road to Strike Valley or follow the gravel around the Fold. From the bottom, look back up through the cut. |

Distances follow the plan view before game scaling. Each race has its own grid, finish and time. Choose **X** to race or **Y** to explore. The three eastern stops share one terrain and road network. **Across the Staircase** and **Back across the Staircase** are untimed 54.3 mile drives through all three. Bryce is a separate map. The new district contains the original circuit in its survey frame, with the existing BRCA geometry and timing for the race itself.

## From the study to a playable road

- [Country](country.py) reads the [fitted lines](../../../../geography/fieldwork/grand-staircase/alignment.py), decks and banks. The regional game sheets use NAD83 UTM zone 12N, subtract a local origin and turn north into negative Z. The existing race uses 1.9 game units per metre. The three new races use 1.62. Store positions for the road, walk and camera in survey metres.
- The 50 lines in the research pack have four local additions. [Bryce](../../../../geography/fieldwork/grand-staircase/imagery/bry-sunset.webp) has the lodge court and front walk. [Boulder](../../../../geography/fieldwork/grand-staircase/imagery/ctr-boulder.webp) has a short continuation of the byway to the pond and an access lane. These approaches are interpretations within the extent of the source imagery. [Two wash trails](washes.py) follow the low ground to avoid the walls. The game moves the line by up to about 26 m in these narrow passages. Inspect the original paths separately.
- [Plateau](plateau.py) fits 7,218 two-metre inserts over the 16 m grid. The 32 m horizon and adjoining tiles must agree at their shared posts. The ground, line of sight and outpost use the same coordinate frame. Each new district on the eastern sheet references the same assets. Keep the original source grades in the study and remeasure the signed game profiles in [verify.py](verify.py).
- [Ledges](strata.py), [freestanding rock](stone.py), [water](cascades.py), [riparian cover](gardens.py), [woodwork](landings.py) and [bridges](structures.py) use the registered views as guides. The canopy and wall silhouettes use the airborne returns. The openings, depths of pools, building details, widths, tracked paths and [campsite](camp.py) are authored. The game cannot establish travel or camping access.
- [Journeys](journeys.py) defines each arrival, walk, guide and ranger site. A new stop must agree with the atlas, stamp position, walk heading, supported surface and [camera](cameras.json). Each row in the camera table is eye X and Z, target X and Z, height above ground, pitch and field of view in degrees. The final camera for each park supplies its destination card. Keep the first 17 in stop order.
- [Staircase.h](../../../../apple/Renderer/Staircase.h) supplies the two landscapes’ materials and lighting. [VisitCamera](../../../../apple/Platform/VisitCamera.swift) handles the morning move from the tent. The sunrise is staged for the game. [RidgeSound](../../../../apple/World/RidgeSound.swift) measures the enclosure heard in [DriveAudio](../../../../apple/Platform/DriveAudio.swift). Check both open ground and the walls with the motor running.

**UGRC SGID (data modified)** · Utah Geospatial Resource Center [Road Centerlines](https://gis.utah.gov/products/sgid/transportation/road-centerlines/) and [Trails and Pathways](https://gis.utah.gov/products/sgid/recreation/trails-pathways/), including BLM origin records, under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). See the [original license and full disclaimer](https://gis.utah.gov/documentation/policy/license/#disclaimer). Selected, clipped, reversed, transformed, fitted to imagery and relief, joined and given game widths and grades. Utah provides the data as supplied, without warranties or support. The user is responsible for suitability. No agency endorses the game.

## Rebuild and check

Use Python 3.14 and Node from the repository root. The inputs for the generator are committed. Use a fresh directory outside the checkout for each export.

```sh
st=web/gpu/parks/staircase
work="$(mktemp -d)"
python3 -m venv "$work/env"
. "$work/env/bin/activate"
python -m pip install -r "$st/requirements.txt"
python -B geography/fieldwork/grand-staircase/verify.py --replay
python -B "$st/bake.py" "$work/raw" --surveys "$work/StaircaseSurveys.bin"
cmp "$work/StaircaseSurveys.bin" apple/Assets/StaircaseSurveys.bin
python -B web/gpu/parks/blue_ridge/export.py "$work/raw" "$work/game"
python -B web/gpu/assetio.py stage "$work/game" "$work/staged"
python -B "$st/verify.py" --bundles "$work/staged/bundles"
python -B web/gpu/assetio.py verify --tracked --game "$work/game"
```

[Verify](verify.py) compares the actual packed surfaces, tile edges, alignments, grades, starts and guides to the study. To accept an intentional line change, inspect the revised fit, run `python -B "$st/verify.py" --write` and include [the measurements](../../../../game-guide/measurements/staircase-lines.json). Match the survey binary and [its checksum](../../../../apple/Platform/RoadTerrain.swift). Review and record the changed pages under [the asset conventions](../../../../AGENTS.md).

On the Mac, install the WebP command-line tools for the card comparison. Keep the 4K review in a fresh local folder.

```sh
apple/Tools/build.sh --generate
app=apple/.build/DerivedData/Build/Products/Release/Parkbound.app
apple/Tests/RoadTripTests.sh
apple/Tests/BlueRidge.sh "$app/Contents/Resources"
apple/Tests/GrandStaircase4K.sh "$app" "$work/review"
python -B apple/Tools/ridge_cards.py "$work/review/Angles" --app "$app" --grand-staircase --encode-only --compare
python -B apple/Tools/check_coverage.py "$app" --require-clean --require-grand-staircase
```


Inspect the cold camera captures in `Angles` before replacing the 72 desk cards. The weather and driving passes have already advanced the clock. To refresh cards, rerun the comparison command without `--compare` and rebuild the app. Follow [the local book workflow](../../../../game-guide/README.md) for the route graphics, timing traces and film.
