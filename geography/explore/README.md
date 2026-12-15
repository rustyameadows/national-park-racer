# How Explore follows the mapped trails

Open [Hidden Valley](jotr.md), [Hall of Mosses](olym.md) or [Cook’s Meadow](yose.md) for the individual viewpoints, their sources, and what has been reconstructed.

The visitor moves in two dimensions over a local terrain grid. Only the guided visits follow one-dimensional routes. Map position comes from the visitor’s east and south displacement from the park origin. A small projected coordinate grid converts this to approximate geographic coordinates. These are in-game positions. No device location is read or transmitted.

| Park | Guided loop | Local elevation source | Playable bounds in metres (east, south) | Additional archived traces |
| --- | --- | --- | --- | --- |
| Joshua Tree | [NPS 32593](../hidden-valley.geojson) · 1,366.84 m | [1 m USGS 3DEP](../dem/hidden.json) | (−480, −480) to (480, 480) | [Hidden Valley approach and a short section of Minerva-Hoyt](JOTR-connections.json) |
| Olympic | [USGS 2795730](../tour/routes/OLYM.json) · 1,105.99 m | [2 m 3DEP](../tour/terrain/OLYM/info.json) | (−480, −480) to (736, 736) | [Hoh approaches, Spruce Nature Trail and part of the Hoh River Trail](OLYM-connections.json) |
| Yosemite | [25 NPS features](../tour/routes/YOSE.json) · 1,233.94 m | [2 m 3DEP](../tour/terrain/YOSE/info.json) | (−640, −800) to (640, 480) | [Lower Yosemite Fall Trail, Valley Loop, bike paths and connectors](YOSE-connections.json) |

The loop lengths are horizontal UTM distances along the closed portions of the archived hiking lines. They can differ from a full hike and the graded race layouts. The three rectangles total about 4.04 km² before subtracting obstacles, steep banks and water. The skyline beyond each rectangle is scenery. The map shows a selection of trails. Side paths can end at the edge of the survey.

The path archives retain source feature identifiers, source service queries, surface attributes where available and longitude/latitude vertices from [NPS Public Trails](https://mapservices.nps.gov/arcgis/rest/services/NationalDatasets/NPS_Public_Trails/FeatureServer/0) and [USGS National Map Trails](https://carto.nationalmap.gov/arcgis/rest/services/transportation/MapServer/37). The named map pins are sampled positions on those traces. The placement of each label is a game choice. They do not identify official viewpoints or trailheads.

## Data pipeline

Run `python3 -B geography/explore/footpaths.py` from the project root with NumPy, SciPy and system libPROJ. It reads the existing terrain and federal linework. Rebuild after any change to the race terrain mesh or block order.

* Project the archived longitude and latitude pairs into each local UTM frame. Sample the polyline about every 12.5 cm without smoothing the plan. This sampling interval is for continuous movement. Survey accuracy varies by source. Interpolate ground from USGS bare-earth elevations.
* Store the projected path, source coordinates and a distance field in the park’s `_path.dat`. A narrow surface follows this field. Surface type for Yosemite comes from the TRLSURFACE attribute of the [source query](../tour/routes/YOSE.json). [surfaces.json](surfaces.json) retains IDs, surface classes and endpoints. The two runs of wood use cross planks. Other spans use asphalt. Widths, construction details and soil textures are illustrative.
* Reconstruct graded terrain and match the heights along joins in the different terrain resolutions. Use the 2 m source for the coarser valley and forest tiles inside each playable area. The surface under each tire interpolates the same two triangles that Godot displays. Keep solid footings, trees and boulders indexed by horizontal position for collision and camera checks. Small features below the DEM resolution, overhangs and precise stairs are unresolved.
* Run `python3 -B geography/explore/field.py /path/to/ortho` with the Hidden Valley aerial cache described in [the Joshua Tree notes](jotr.md). This bakes the offline `_field.dat` files. The renderer, wheel surface and map share a projected mask of the side routes. Relief maps include contours at 10 m in Hidden Valley and 2 m in the Hoh. Around Cook’s Meadow they are 1 m apart. High slopes outside the foreground use coarser contours.
* The airborne near-infrared and red channels estimate relative plant density. Low elevation and infrared-dark patches in the Merced and Hoh channels give a conservative water mask. Shallow edges and deep water thresholds are gameplay interpretations of the imagery, never a measured depth or live water level. No real-world vehicle routes, navigation or access permissions should be inferred.
* Reconstruct plant cover using aerial imagery and the park-specific methods linked above. Plants, canopy gaps, weather, individual rock faces, water flow and sounds are artistic approximations. Buildings and other visitor infrastructure are incomplete. The Explore chooser uses Godot captures of the three levels. [breeze.py](breeze.py) synthesizes all Explore sound offline.

## Checks

After project import, run `godot --headless --script res://tests/free_roam.gd` for open movement, steering, camera, terrain, side paths, map, button events and recovery in all three parks. Run `godot --headless --script res://tests/explore.gd` for guided loops at three tick rates, all 15 lookouts, desk transitions and return to racing.
