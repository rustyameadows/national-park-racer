# Blue Ridge Run

[Park archive](../README.md) · [Research method](../../../docs/road-trips/field-guide.md) · [Local illustrated edition](http://127.0.0.1:4178/world/trips/blue-ridge-run/) · [Study manifest](study.json) · [Methods and replay](METHOD.md)

**Three park units, four local races.** The player races at each stop. Travel in between is an untimed change of place. All four stops open to Race and Explore. The [playable edition](../../../web/gpu/parks/blue_ridge/README.md) lists the actual in-game distances, circuits, point-to-point stages and independent visits. The table below records the original study lengths and alternative lines. Widened paths, joins, structures and activities are for the game. Use official park guidance for real-world access.

| Park and local study | Recommended line | Alternative | Explore separately |
| --- | --- | --- | --- |
| SHEN · [Skyline Drive](skyline/README.md) | [Marys Rock Tunnel](profiles/tunnel.csv) · 6.79 km uphill. The portal frames the bright exit. Stop at Pinnacles to look south. | [Thorofare and Skyland](profiles/crest.csv) · 6.60 km. Cross the high shoulder and brake downhill. | Tunnel Overlook, Buck Hollow and Hazel Mountain. Extend to Pinnacles or revisit the high ridge. |
| BLRI · [Peaks of Otter](parkway/peaks-of-otter.md) | [Abbott Lake](profiles/lake.csv) · 1.504 km clockwise. The island crosses the summit in view before the lodge turn. | [Fallingwater](profiles/descent.csv) · 4.04 km. Climb first, then descend toward the lodge. | Lodge arrival, shoreline, culvert and Johnson Farm. Look back from Sharp Top. |
| BLRI · [Linn Cove](parkway/linn-cove-viaduct.md) | [Viaduct](profiles/viaduct.csv) · 3.76 km. Enter the bank changes above the boulders. | [Pilot Ridge and Wilson Creek](profiles/wilson.csv) · 3.47 km, ending before the long bridge. | Rough Ridge, a separate view from below, and Beacon Heights. |
| GRSM · [Great Smoky Mountains](smokies/README.md) | [Fighting Creek](profiles/fighting.csv) · existing 1.404 km lap, three times. | [Roaring Fork](profiles/fork.csv) · 7.77 km over eight bridges. Its three joins need editing. | Sugarlands and a spur to the falls sign. Roaring Fork and Cades Cove are separate visits. |

Distances are horizontal study lengths except for the timed Fighting Creek lap. No assumed game speeds, race durations or continuous travel between these windows. The two BLRI stops share evidence and ownership. Each has a separate local origin. The four treatments deliberately change how a corner is read, from a bright portal to a shoreline, then a high rail and finally the edge of a creek.

**Geographic maps** · [Skyline](maps/skyline-drive.geojson) · [Peaks](maps/peaks-of-otter.geojson) · [Linn](maps/linn-cove-viaduct.geojson) · [Smokies](maps/great-smoky-mountains.geojson) · [Explore](maps/explore.geojson)

Open a GeoJSON in GitHub or a map editor. Orange marks the preferred line, blue its alternate. Select a point to read the source and the local distance. Explore has its own points without connecting lines. A parking reference, road tie or observer is not a confirmed wheel position.

## Open the evidence

| Subject | Record | What survives here |
| --- | --- | --- |
| Local choices | [Options](options.json) · [reading notes and views](fieldbook.json) | Direction, axis, start and end, inspection ranges, anchors, choices that would change the recommendation and ideas for returning on foot or by kart. |
| Original geometry | [188 National Map features](data/lines.geojson) · [assembly](data/assembly.json) · [39 additional approaches](data/approaches.geojson) · [queries](data/queries.json) | Selected features in longitude, latitude, unchanged vertex order. IDs are layer/object ID. Preserve permanent identifiers too. The existing [Fighting Creek trail](../../tour/routes/GRSM.geojson) remains beside its [chart](../../tour/charts/GRSM-line.csv). |
| Heights | [Eight profiles](profiles/) · [results](profiles/results.json) · [terrain grids](terrain/grids.json) · [original windows](data/rasters.json) | Six regional grids and two detailed areas. Ground samples, left and right sections, inspection flags and separate game heights. [Roaring Fork repair](profiles/fork-repair.json) is a comparison only. |
| Grotto Falls extension | [USGS source](smokies/grotto.json) · [one-metre ground](terrain/grotto.tif) · [replay](smokies/grotto.py) | The outer section of Trillium Gap Trail leaves the road grid. This cut keeps the original terrain checks intact. The falling water and ledge are interpreted. |
| Linn Cove deck | [Laser study](deck/README.md) · [80 sections](deck/sections.csv) | Original bridge returns, two changes of bank, fitted heights and independent ground. |
| Views | [Air photos](orthos/) · [candidate footprints](data/footprints.json) · [photographs and rights](data/photos.json) · [plates](plates/) | Exact aerial crops and six credited views at original pixel dimensions. Other photographs and drawings remain references with source IDs. |
| Untimed Cades Cove | [Valley survey](cove/README.md) · [road and entrance links](cove/road.geojson) · [ground](cove/ground.csv) · [view directions](cove/skyline.csv) | Eight places to compare at low and chase heights, including a side view at the east meadow. |
| Detailed surveys | [Skyline evidence](skyline/methods.md) · [Parkway evidence](parkway/README.md) · [Smokies evidence](smokies/README.md) | Camera checks, survey dates, structures, historical records, access, ecology and conditions. Keep each uncertainty attached to the observation. |

First look up the park, a local name or a source from the project root.

```sh
python3 -B docs/road-trips/scout.py "Blue Ridge"
python3 -B docs/road-trips/scout.py "Abbott Lake"
python3 -B geography/fieldwork/index/lookup.py --source 5140182P0000000
```

The measurements are a record of the 26 December 2026 study. Check the date and author in each register before reusing a photograph or interpreting seasonal conditions. USGS and NPS names identify sources. No endorsement is implied.
