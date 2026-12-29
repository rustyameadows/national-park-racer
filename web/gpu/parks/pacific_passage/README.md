# Pacific Passage · Washington

The game uses three regional files and the original Olympic circuit. [The field archive](../../../../geography/fieldwork/pacific-passage/README.md) contains the signed road records, survey controls, imagery, camera positions and terms for each photograph. The [trip study](../../../../docs/road-trips/research/trip/pacific-passage/brief.md) explains the order and the crossing.

| Code | Area | Race | Main reference |
|---|---|---|---|
| DIAB | Ross Lake National Recreation Area | Diablo Lake · 7.14 km stage | [Thunder Arm and Diablo Dam](structures.py) |
| DECP | Deception Pass State Park | Deception Pass · 6.37 km stage | [Canoe Pass and the cantilever](structures.py) |
| EBEY | Ebey’s Landing National Historical Reserve | Ebey’s Landing · three 6.89 km laps | [Farm sites, Fort Casey and Admiralty Head](buildings.py) |
| OLYM | Olympic National Park | Hall of Mosses · three laps | [Existing circuit](../../../../geography/tour/routes/OLYM.json) and [Explore](../../../../geography/explore/olym.md) |

## From ground to wheel

[Country](country.py) assembles one surface for each road, its junctions and the paths beside it. On the stage to West Beach, the timed line sweeps from the highway onto the lake road. Only the two real roads are drawn. The [banked grade](../../../../geography/fieldwork/pacific-passage/levels.py) at the mouth follows the highway before matching the steeper side road. Keep the lap grid 320 m around the prairie loop when comparing a kart with a profile sample.

[Relief](pacific.py) replaces the local 16 m mesh with 2 m inserts at the road. The height step is 1/16 m nearby and 1/8 m on the far skyline. The local Diablo datum is 640 m. This keeps the mountain tops within range. Match the datum in placement, the timing trace and the 32 m backdrop. The [packed verifier](verify.py) compares both grids at every shared edge. [Waters](waters.py) and [the beach](beach.py) use the same coastline for surface and contact. Water level, tide and the under-deck channel are game choices.

[Evergreen](evergreen.py), [scatter](scatter.py) and [shade](shade.py) handle the forest, roadside cover and contacts. Check the gaps between tree groups in a moving camera. In [the concrete batteries](buildings.py), a foundation must end below its cap, and the circular slab must clear it. The last EBEY camera looks across these surfaces toward the light station. The matching panning check will catch two roofs or caps sharing a plane.

## Across Admiralty Inlet

[The crossing](crossing.py) adds the two terminals and a double-ended ferry to EBEY. It extends the two registered water records to the slips. The last and first 146 m have a clearance check with a rectangle around the vessel. Keep the [navigation](../../../../apple/World/Passage.swift), [shader](../../../../apple/Renderer/Passage.h), [dashboard](../../../../apple/Parkbound/MenuVerification.swift) and [camera checks](../../../../apple/Parkbound/RaceVerification.swift) together. Olympic remains a separate race. The crossing never counts towards a time or a record.

[Visits](journeys.py) supply 13 arrivals and four guided drives per new district. Fifteen arrivals also have a separate position for walking. The first 17 [camera records](cameras.json) match the arrivals, the next is the course card and the final one is a detail view. Each row gives eye and target X/Z, height above the local ground, pitch and vertical field of view in degrees. Check all 19 on each chart.

## Rebuild from the repository root

Use a clean checkout, the [Python environment](requirements.txt), Node and the WebP and librsvg tools. No network access is needed once the tools and repository assets are present.

```sh
park=web/gpu/parks/pacific_passage
work=$(mktemp -d)
python3 -B geography/fieldwork/pacific-passage/verify.py --replay
python3 -B "$park/bake.py" "$work/raw" --surveys "$work/PassageSurveys.bin"
cmp "$work/PassageSurveys.bin" apple/Assets/PassageSurveys.bin
python3 -B web/gpu/parks/blue_ridge/export.py "$work/raw" "$work/game"
python3 -B web/gpu/assetio.py stage "$work/game" "$work/staged"
python3 -B "$park/verify.py" --bundles "$work/staged/bundles"
python3 -B web/gpu/assetio.py verify --tracked --game "$work/game"
```

The build only replaces the three Washington catalogues. After a deliberate change review the page list and atlas, then follow [the asset procedure](../../../../AGENTS.md). Use `verify.py --write` to update the [measured game profiles](../../../../game-guide/measurements/passage-lines.json) after checking the line. Rebuild the Mac app after recording the lock so its stamp agrees with the assets. [Run the native 4K review](../../../../apple/README.md#checking-pacific-passage-at-4k).
