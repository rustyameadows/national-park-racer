# Canyon Country · San Juan County, Utah

[Trip 03 fieldwork](../../../../geography/fieldwork/canyon-country/README.md) · [Race and Explore camera table](cameras.json) · [Game Guide](../../../../game-guide/README.md)

Four point-to-point races share one Explore landscape. Travel between events has no clock. All four entrances read the same terrain, detail pages, river, trees, bridge contacts and roads. Each has a separate outpost, four drives, photo assignments, five letters and 17 arrivals with freestyle stamps. The earlier Southern Utah atlas (VOGS) remains available with its original bookmarks.

| Code | Local clock | Survey | End | What to check |
| --- | --- | --- | --- | --- |
| GOOS | San Juan Rim | Utah 316 and the gravel rim, 4.255 km | Eastern point | Two turns in the river below the rail. Walk from the gravel to either tent. |
| VALL | Valley of the Gods | Western section of Valley of the Gods Road, 14.785 km | Utah 261 | Start by Castle Butte. Sight the shelf on Cedar Mesa from The next climb. |
| MOKI | Moki Dugway | Utah 261, 5.140 km | Top of the grade | The return view from The shelf. Check the near and far road across the same two bends. |
| NABR | Bridge View Drive | Three bridge turnouts, 9.100 km | Beyond Owachomo | Check both sides of each opening. Walk under Owachomo. Return to a dawn photograph at the campground. |

## Working in this landscape

- [Country](country.py) uses east and south metres relative to NAD83 UTM 12N (594000, 4126000). Height zero is 1,500 m. The race multiplies by 1.62. Keep the [alignment](../../../../geography/fieldwork/canyon-country/alignment.py), the [wheel elevations](../../../../geography/fieldwork/canyon-country/levels.py) and the [race timing](../blue_ridge/itinerary.py) separate. Verify all three after moving a turn.
- [Plateau](plateau.py) joins 6,723 two-metre detail pages to a 16 m field and a 32 m horizon. [Exposure](exposure.py) supplies normals and two light directions near the rims and in the distance. Keep its eight window sizes in step with [Metal](../../../../apple/Renderer/CanyonCountry.h). Keep the terrain morph in [BlueRidge.h](../../../../apple/Renderer/BlueRidge.h) in step with [RidgeDraws](../../../../apple/Renderer/RidgeDraws.swift).
- [San Juan](sanjuan.py) follows measured cross sections through the bends. Position the water, banks, riverside plants and audio from the same line. [Stone](stone.py) fits the visible crowns to the registered laser returns. The undersides and occluded streambeds are interpretations constrained by the [site studies](../../../../geography/fieldwork/canyon-country/arches.py). The camera uses those same three openings. [Strata](strata.py) reuses the earlier Cedar Mesa study for twelve buttes.
- [Journeys](journeys.py) separates a kart's departure along a lane from the bearing of a walker. Check a new stop against the atlas, free camera, [stamp](../../../../apple/World/FreestyleChallenges.swift), [photographs](../../../../apple/Platform/FieldbookPhoto.swift) and [ranger cases](../../../../apple/Parkbound/ExploreSession.swift). [Camp](camp.py) supplies the tents and lights. Check any new placement against [VisitCamera](../../../../apple/Platform/VisitCamera.swift) and the nearest lantern in the shader.
- The three [Watch moves](../../../../apple/Parkbound/RaceSession.swift) on each stage use metres from the surveyed start. [RaceRoute](../../../../apple/World/RaceRoute.swift) includes samples behind the grid. Use `surveyMetres(at:)` for the distance display and camera and `chain(_:)` to position a shot. The [terrain test](../../../../apple/Tests/BlueRidgeTests.swift) checks the camera change at both ends of every move and traces the sightlines across the whole shot.
- Each [camera row](cameras.json) holds eye X and Z, target X and Z, eye height above the ground, pitch and vertical field of view in degrees. The first 17 are in stop order. Row 17 (counting from zero) is the destination card. The remaining views are additional study angles. On the natural bridges, inspect the beam and the valley through it with the camera on both sides.

### Road and plant detail

[Travel](travel.py) stores the fraction across an unpaved shoulder at half scale in the spare alpha channel of material 6. After packing, the ribbon, bend and outer skirt read 0, 60 and 128. The asphalt shoulder stays at 255. [BlueRidge.h](../../../../apple/Renderer/BlueRidge.h) uses the distance to carry gravel across the joint even at a wide pullout. Keep this coordinate separate from the half-width of a striped road.

[Gardens](gardens.py) closes the top polygon of both loose-stone resolutions before packing. [The export check](verify.py) reads back the triangles to check the join and winding. Instance order, placements and the common bounds still match across all levels. In the Mac renderer those bounds let a whole patch draw together until a detail threshold crosses it. Then the decision uses the actual anchor for each plant or stone. Compare the [route sweep](../../../../apple/Tests/RidgeDetailTests.swift) with the moving camera before changing an atlas spacing or distance.

## Reproduce and verify

Use the committed study for a game export. The separate [source replay](../../../../geography/fieldwork/canyon-country/README.md) is for checking the original data. Work from the repository root with a recent Python, Node and the WebP command-line tools.

```sh
cc=web/gpu/parks/canyon_country
work="$(mktemp -d)"
python3 -m venv "$work/env"
. "$work/env/bin/activate"
python -m pip install -r "$cc/requirements.txt"
python -B geography/fieldwork/canyon-country/verify.py --replay
python -B "$cc/bake.py" "$work/raw" --surveys "$work/CountrySurveys.bin"
cmp "$work/CountrySurveys.bin" apple/Assets/CountrySurveys.bin
python -B web/gpu/parks/blue_ridge/export.py "$work/raw" "$work/game"
python -B web/gpu/assetio.py stage "$work/game" "$work/staged"
python -B "$cc/verify.py" --bundles "$work/staged/bundles"
python -B web/gpu/assetio.py verify --tracked --game "$work/game"
```

[Verify](verify.py) compares the actual packed surfaces, tile edges, alignments, grades, starts and guides to the study. To accept an intentional line change, inspect the revised fit, run `python -B "$cc/verify.py" --write` and include [the measurements](../../../../game-guide/measurements/country-lines.json). Match the survey binary and [its checksum](../../../../apple/Platform/RoadTerrain.swift). Review and record the changed pages under [the asset conventions](../../../../AGENTS.md).

On the Mac, install the WebP command-line tools for the card comparison. Keep the 4K review in a fresh local folder.

```sh
apple/Tools/build.sh --generate
app=apple/.build/DerivedData/Build/Products/Release/Parkbound.app
apple/Tests/RoadTripTests.sh
apple/Tests/BlueRidge.sh "$app/Contents/Resources"
apple/Tests/CanyonCountry4K.sh "$app" "$work/review"
python -B apple/Tools/ridge_cards.py "$work/review/Angles" --app "$app" --canyon-country --encode-only --compare
python -B apple/Tools/check_coverage.py "$app" --require-clean --require-canyon-country
```


Inspect the cold camera captures in `Angles` before replacing the 72 desk cards. The weather and driving passes have already advanced the clock. To refresh cards, rerun the comparison command without `--compare` and rebuild the app. Follow [the local book workflow](../../../../game-guide/README.md) for the route graphics, timing traces and film.
