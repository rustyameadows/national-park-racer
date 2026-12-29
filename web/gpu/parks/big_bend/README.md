# Far West Texas · Big Bend National Park

[Study, surveys and photographs](../../../../geography/fieldwork/big-bend/README.md) · [Local itinerary](http://127.0.0.1:4178/world/trips/far-west-texas/) · [Mac controls](../../../../apple/README.md)

Press **M** at the desk or **Select** on a Zero 2. Open **10 · Far West Texas**. Use **X** for a race, **Y** for Explore or **Return** for the terrain map. Each stop has its own timing gates. **Next** at the results keeps the seats and trip clocks. You can enter a single stage from Quick Race. Time spent moving between stops never counts.

| Stop | Code | Race distance | Sectors | Where to look in Explore |
| --- | --- | ---: | ---: | --- |
| [Boquillas Canyon](../../../../geography/fieldwork/big-bend/maps/boquillas-canyon.webp) | BOQU | 3.42 mi | 7 | Head for the canyon floor. Take **Tunnel to the village** through the limestone and into the cottonwoods. |
| [Chisos Basin](../../../../geography/fieldwork/big-bend/maps/chisos-basin.webp) | CHIS | 3.90 mi | 7 | Climb Green Gulch to Panther Pass. Look south to Casa Grande, then down through **Window View**. |
| [Ross Maxwell Scenic Drive](../../../../geography/fieldwork/big-bend/maps/ross-maxwell.webp) | ROSS | 4.86 mi | 6 | At **Sotol Vista** look for the notch along the western rim. Farther down the drive, turn southeast at the Mule Ears loop. |
| [Santa Elena Canyon](../../../../geography/fieldwork/big-bend/maps/santa-elena-canyon.webp) | ELEN | 4.94 mi | 7 | Cross the short bridge west of Castolon. Step down to the gravel bar at Terlingua Creek. Old Maverick Road closes the **West side loop**. |

## One landscape

All four entrances share the same ground, roads, horizon, objects, rivers and map. Choose a start with **[** or **]**, switch to Guided visit with **↑** or **↓**, then steer to take over. **Canyon to canyon** from Boquillas and **Back to Boquillas** from Santa Elena travel the same 106.83 km in opposite directions. Both are untimed. The loop from Ross Maxwell via the river and Old Maverick is 81.90 km. Tab releases the camera. M opens the map. Use ← or → to preview the full line of a guide, G to drive it and Home to return to the park scale. The 4K check saves each park view as `NN-Atlas.png` and the selected drive as `NN-Guide.png` for starts 11–14 (zero-based).

There are 43 roads and paths totalling 180.51 km. Each entrance has 11 local starts and four guides, with its own five Lost & Found cases, four photo assignments and 15 Freestyle stamps. [Journeys](journeys.py) defines the starts, paths, desks and search points. [Freestyle goals](../../../../apple/World/FreestyleChallenges.swift) and [the Fieldbook](../../../../apple/Platform/FieldbookPhoto.swift) use those coordinates. A postcard stays with the district that took it even when the guide crosses the park.

## From survey to game

* [The archive](../../../../geography/fieldwork/big-bend/study.json) keeps the inventory, unmodified observations, aerials, fitted paths and two alternative designs per stop. [Bend](bend.py) and [travel](travel.py) turn these into roads. The first design in each study is the playable one. The kart gets a smoothed surface, authored shoulders, banking and run-out.
* Positions are NAD83 / UTM zone 13N relative to easting 668,000 m, northing 3,236,000 m and elevation 800 m. In Explore, X increases east and Z south. Race positions are multiplied by 1.62. Timing distances in metres follow the horizontal centreline. Remove the apron and run-out before comparing lengths.
* [Mesa](mesa.py) stores a 73.728 × 32.768 km sheet at 16 m intervals. Its 4,023 close-up tiles have 2 m posts and 1/64 m height residuals over the same triangles used by the camera and wheel contacts. The [32 m outer terrain](../../../../geography/fieldwork/big-bend/data/elevation.json) supplies the distant skyline and shaded context outside the playable border. A fine grid can include interpolated heights. The archive records coverage and source resolution.
* The Santa Elena deck crosses a bed roughly 4.3 m lower. At the east tunnel, the estimated road grade and the rock above it have separate camera limits. [Laser sections](../../../../geography/fieldwork/big-bend/data/laser.json) constrain both. The tunnel is on an Explore drive. The timed Boquillas line starts farther east.
* [Riparian water and vegetation](riparian.py), [desert cover](desert.py), [trees](flora.py), [ground plants](foothills.py), [rock](outcrops.py) and [buildings](settlements.py) mix observations with interpretation. Water levels, rock faces, openings, structures, sign positions, lights and individual plants are game art. The river sound follows the wet channel and the tunnel attenuates outdoor sounds. These are visual and driving adaptations of selected places. Access, trails and road conditions in the game are unsuitable for real navigation.
* [The atlas](atlas.py) derives its relief and paths from the shared world. Color comes from the [regional red and infrared index](../../../../geography/fieldwork/big-bend/maps/greenness.tif). One continuous 16 m grid avoids picking up the edges of individual roadside surveys. The color fades to an elevation tint at the edge of the US aerial coverage. The four rotating previews in [BigBendSurveys.bin](../../../../apple/Assets/BigBendSurveys.bin) are separate presentation grids. The [camera file](cameras.json) contains one view per start plus a destination view, in stop order. Each row stores eye X and Z, target X and Z, height above the local surface, pitch and vertical field of view in degrees.

## Rebuild offline

Use a new scratch directory outside the checkout. The committed field observations are sufficient. The native preview and verification commands use Xcode and the WebP utilities.

```sh
tx=web/gpu/parks/big_bend
work="$(mktemp -d)"
python3 -m venv "$work/env"
. "$work/env/bin/activate"
python -m pip install -r "$tx/requirements.txt"
python -B geography/fieldwork/big-bend/verify.py --replay
python -B "$tx/bake.py" "$work/raw" --surveys "$work/BigBendSurveys.bin"
cmp "$work/BigBendSurveys.bin" apple/Assets/BigBendSurveys.bin
python -B web/gpu/parks/blue_ridge/export.py "$work/raw" "$work/game"
python -B web/gpu/assetio.py stage "$work/game" "$work/staged"
python -B "$tx/verify.py" --bundles "$work/staged/bundles"
python -B web/gpu/assetio.py verify --tracked --game "$work/game"
```

[The transfer check](verify.py) decodes all four releases, checks every shared terrain edge, walks the guides against Explore contact lines and compares every timing sample with the dense fitted centreline. The largest horizontal transfer difference is 0.086 m at Chisos. Wheel-height differences at the 20 m survey stations are at most 0.31 m. Those figures describe the build pipeline. See the field study for source uncertainty, gaps and edits.

For a change, compare the staged catalogues with the current set and keep shared pages. Review any new elevations before refreshing the [Game Guide comparison](../../../../game-guide/measurements/bend-lines.json) with `python -B "$tx/verify.py" --write`. Update the survey file and its digest in [RoadTerrain](../../../../apple/Platform/RoadTerrain.swift) together. Record and check the [asset lock](../../asset-lock.json) per [project conventions](../../../../AGENTS.md).

```sh
apple/Tools/build.sh --generate
app=apple/.build/DerivedData/Build/Products/Release/Parkbound.app
apple/Tests/BlueRidge.sh "$app/Contents/Resources"
apple/Tests/BigBend4K.sh "$app" "$work/checks"
python -B apple/Tools/ridge_cards.py "$work/checks/Angles" --app "$app" --big-bend --encode-only --compare
python -B apple/Tools/check_coverage.py "$app" --require-clean --require-big-bend
```

The last image check uses all 64 native 3840 × 2160 views from the camera-only pass in `Angles`. These begin with a fresh simulation clock. The route and weather folders beside it contain animated water and plants after driving, so their frames represent a different time. To compare a second independent render with the same limits, run `python -B apple/Tools/ridge_cards.py "$work/fresh" --app "$app" --big-bend --compare` in an empty directory. To update the cards, inspect the full-size PNGs, rerun the card command without `--compare` and rebuild the app. Keep the review folder local.
