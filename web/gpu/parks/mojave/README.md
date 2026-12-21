# Amboy Crater, Kelso Dunes and Artists Drive

One open race and one free-roam area per destination. The WebGPU game streams a shared landscape for both modes and for both seats in a split race. The [reference book](../../../../geography/fieldwork/mojave/README.md) records the original research. The [playable line](desert_lines.py) and [stage pack](desert_stage.py) define the shipped distances.

| Map | Explore envelope | Starts · drives | Meter sheets | Race |
| --- | ---: | ---: | ---: | --- |
| [Amboy](../../../../geography/fieldwork/mojave/amboy/README.md) | 107.31 km² | 12 · 4 | 508 | The Crater · 4,323 m |
| [Kelso](../../../../geography/fieldwork/mojave/kelso/README.md) | 252.01 km² | 11 · 3 | 1,083 | The Dunes · 3,249 m |
| [Artists](../../../../geography/fieldwork/mojave/artists/README.md) | 66.97 km² | 10 · 8 | 325 | Artists Drive · 14,083 m |

The envelope includes the land between sights and the surroundings of each course. It measures the area on the map, with slopes and obstacles. It does not imply that every surface is traversable, every boulder is individually modeled, or the game boundary corresponds to public access. Terrain beyond the envelope provides distant views.

## What changed from the field studies

* **The Crater** starts on Route 66, crosses Bristol Ditch and turns down Crater Road. A lane through the trailhead leads into the walking trace. A game line goes up the west breach, follows the measured crown and finishes at the south rim. The full Amboy parcel, the lava field, both pale patches in the bowl and the town are part of Explore. Try the eastern crossing, the motel and the shade pavilions as separate checks. The bridge decks use road returns over the bare-earth wash.
* **The Dunes** keeps the long approach available in Explore. The starting grid moves forward onto the fan so the first bend arrives quickly. A section of walking trail leads onto a fictional slalom over the real sand, through the saddle to the high crest. All four mapped dune areas are in the survey. The sand surface reflects the survey period. Ridges move. Timber, signs, fences and vault details are placed at the trailhead, with sparse cover on the fan and open sand at the top.
* **Artists Drive** follows the one-way south-to-north scenic road, reserving room for the grid and runoff inside the two junctions. The timed line bypasses the turnout. In Explore, take Palette Spur to see the colored folds. Desolation Canyon has a separate approach, a wash trace and two unflattened dryfalls. Try a charged hop from below each one. The salt floor and its sight line to the mountains are part of the scene.

The preliminary lines in the field book include approaches, mapping tolerances and provisional ends. Timing is gate to gate on the final fitted horizontal alignment. The engine steps along the three-dimensional path. The station array translates that travel to displayed ground metres. Race widths, easing through bends, loose-surface control, vegetation silhouettes, spring bloom and temporary race objects are authored. The real hiking routes and closures still apply outside the game.

## Read what ships

Use the checked-in [bundles](../../bundles/README.md), [support packs](../../support/README.md) and [world reader](../../inspection.md#the-desert-districts) from the same commit. The game has no dependency on a remote terrain service.

| Code | Origin E, N, H in metres | Race | Explore | Terrain, roads | Materials and models | Placement |
| --- | --- | --- | --- | --- | --- | --- |
| AMBO | 611000, 3823000, 200 | [stage](../../bundles/AMBO.json) | [walk](../../bundles/AMBO-walk.json) | [region](../../bundles/AMBO-region.json) | [kit](../../bundles/AMBO-kit.json) | [stands](../../bundles/AMBO-stands.json) |
| KELS | 617000, 3864000, 700 | [stage](../../bundles/KELS.json) | [walk](../../bundles/KELS-walk.json) | [region](../../bundles/KELS-region.json) | [kit](../../bundles/KELS-kit.json) | [stands](../../bundles/KELS-stands.json) |
| ARTD | 516000, 4024000, 0 | [stage](../../bundles/ARTD.json) | [walk](../../bundles/ARTD-walk.json) | [region](../../bundles/ARTD-region.json) | [kit](../../bundles/ARTD-kit.json) | [stands](../../bundles/ARTD-stands.json) |

All three use NAD83 / UTM 11N (EPSG 26911). Local metres are `[E − E0, H − H0, N0 − N]`. Multiply by 1.62 once for game-space positions. Preserve negative elevations at Death Valley.

* [Survey](desert_survey.py) fits ground and aligns the independently acquired aerial strips. [Pages](desert_pages.py) packages background layers and 601 by 601 height samples with 512 m strides and 89 common rows or columns. Overlaps are identical before grading. [Vista](desert_vista.py) follows the longer skyline.
* [Field controls](../../../../geography/fieldwork/mojave/measurements.md) inform [the village](desert_village.py), [shelters](desert_shelters.py), [bridges](desert_roads.py), [rail](desert_rail.py), [the Kelso trailhead](desert_trail.py) and [Artists Drive](desert_death.py). Compare setbacks and counts against the corresponding field folders. [Race furniture](desert_race.py) follows the [gate and bunting masters](../../../../art/key-art/README.md).
* [Scatter](desert_scatter.py) records candidate positions using registered infrared contrast and relief along the road network. Recompute after alignment changes. [Models](desert_models.py), [surface weights](desert_dye.py), [cloud fields](desert_sky.py) and [pavement stencils](desert_paint.py) go into [the packer](desert_kit.py).
* [Runtime assembly](../../runtime/mojave-forms.js) fits the decks, rail crossings and shade pads, filters planting sites, and emits props and contacts. [The shader](../../runtime/mojave.wgsl) distinguishes basalt, sand ripples, badlands, washes and salt. [The stage reader](../../../overlay/stage_route.gd) uses an open line with pre-grid samples and runoff. [The renderer](../../runtime/region.js) uses Explore grades or the racing deck in the same frame.
* [The lens list](lenses.json) keeps an establishing view followed by the cards in [departure order](../../runtime/itineraries.js). Values are local x, z, target x, target z, camera lift in game units, upward angle and vertical field of view in degrees. [cards.cjs](cards.cjs) records the renderer using these lenses. No source photo becomes a launch image.

## Rebuild the three districts

Use a separate scratch directory. The repository already contains the complete packed results. The commands below are for changing content and checking the provenance of a build. They do not overwrite the checkout. Use Python 3.11+, Node 22.12+, a C++17 compiler with OpenMP, NumPy, SciPy, Pillow with WebP, rasterio, pyproj, Shapely, scikit-image and fast-simplification. Use a filesystem with sparse file support.

```sh
repo=$(git rev-parse --show-toplevel)
src="$repo/web/gpu/parks/mojave"
work=$(mktemp -d)
cd "$work"
python3 -B "$src/assemble.py" --acquire --compare
```

The first run requests the pinned raster byte ranges and USGS horizons and checks their digests. To use an existing verified cache, set `PARKBOUND_GRIDS` to its absolute path and provide the registered horizon TIFFs under `data/1s` in the new work directory. Omit `--acquire`. A second comparison uses `--compare-only` in the completed work directory. The comparison checks the three Play archives, 15 catalogues and every referenced terrain or model page. Different native image or math libraries may change compressed bytes. Resolve any discrepancy before updating the lock.

The work directory contains the GPU files in `renderer/` and Play archives in `data/` with their descriptors in `packs.js`. For intentional changes, omit `--compare`. Carry only the referenced files and the three Play entries into a complete review game. Use the [asset procedure](../../../../docs/assets.md) to stage and review that game before updating the shared set.

## Check a build

Run these at the repository root. Set `game` to a complete WebGPU build. The Playwright checks expect a local build at `URL`, a browser selected by `CHROMIUM` if needed, and a real hardware adapter. On Linux set `PARKBOUND_TEST_GPU=1` for the Chromium test options. Use a clean output folder for the cards.

```sh
node web/gpu/tests/mojave.mjs "$game/gpu"
node web/gpu/tests/resume.mjs "$game/gpu"
node web/gpu/tests/shared-world.cjs VOGS AMBO KELS ARTD
TAG=AMBO node web/gpu/tests/visit.cjs pad
TAG=KELS node web/gpu/tests/visit.cjs touch
TAG=ARTD node web/gpu/tests/visit.cjs keyboard
TAG=AMBO node web/gpu/tests/relay.cjs
TAG=KELS PAIR=1 DELAY=22 node web/gpu/tests/relay.cjs
TAG=ARTD node web/gpu/tests/route.cjs paletteDrive
TAG=ARTD node web/gpu/tests/offline.cjs
OUT=qa/review-cards node web/gpu/parks/mojave/cards.cjs
```

The [district check](../../tests/mojave.mjs) compares every perimeter vertex with the fieldbook, checks the full interior for missing meter pages and compares shared heights. The [guide check](../../tests/resume.mjs) follows all 25 desert itineraries, including the ten in Utah. It checks that taking the wheel on a shared stretch and then resuming returns to the selected destination.

Use `route.cjs` without a final argument for every guided drive in a district. The tests use actual elapsed time. The relay substitutes standard gamepad input when `PAIR=1`, lets the second player depart late, then checks both streams, finish and restart. For headless simulation, [stages.gd](../../tests/stages.gd) needs the patched Godot web project with the Play archives unpacked into its atlas folder. The desktop project alone does not include them.
