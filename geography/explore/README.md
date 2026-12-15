# How Explore follows the mapped trails

Open [Hidden Valley](jotr.md), [Hall of Mosses](olym.md) or [Cook’s Meadow](yose.md) for the individual viewpoints, their sources, and what has been reconstructed.

Explore uses the closed portions of the archived hiking routes and preserves the published bends. The westerly and northerly coordinates in the guide represent the simulated position on that line. No device location is read. Distances use horizontal UTM metres from the first vertex. They exclude the approaches listed below and can differ from the park’s full hike and the game’s graded racing line.

| Park | Source line | Loop | Local ground | Outside the modelled walk |
| --- | --- | ---: | --- | --- |
| Joshua Tree | [NPS 32593](../hidden-valley.geojson) | 1,366.84 m | [1 m USGS 3DEP](../dem/hidden.json) | Picnic area approach |
| Olympic | [USGS trails 2795730](../tour/routes/OLYM.json) | 1,105.99 m | [2 m 3DEP](../tour/terrain/OLYM/info.json) | Visitor center approach and Taft Creek bridge. Maple Grove is a side view. |
| Yosemite | [25 NPS features](../tour/routes/YOSE.json) | 1,233.94 m | [2 m 3DEP](../tour/terrain/YOSE/info.json) | Village approach and Sentinel Bridge spur |

## Data pipeline

Run `python3 -B geography/explore/footpaths.py` from the project root with NumPy, SciPy and system libPROJ. It reads the existing terrain and federal linework. Rebuild after any change to the race terrain mesh or block order.

* Project the archived longitude and latitude pairs into each local UTM frame. Sample the polyline about every 12.5 cm without smoothing the plan. This sampling interval is for continuous movement. Survey accuracy varies by source. Interpolate ground from USGS bare-earth elevations.
* Store the projected path, source coordinates and a distance field in the park’s `_path.dat`. A narrow surface follows this field. Surface type for Yosemite comes from the TRLSURFACE attribute of the [source query](../tour/routes/YOSE.json). [surfaces.json](surfaces.json) retains IDs, surface classes and endpoints. The two runs of wood use cross planks. Other spans use asphalt. Widths, construction details and soil textures are illustrative.
* Restore the trail corridor to the elevation grid, blending between 3.5 and 5.5 m from the centreline into shared terrain. Original terrain outside this corridor includes grading for the race. The terrain grid smooths small steps and cannot resolve overhangs. Exclude race gates, boost ramps, safety strips, fictitious shortcuts and directional signs. Crop old planting clusters where they cross the restored path.
* Compute north-up shaded relief and contours from the same height grids. The map and live path use the same transform. Contours are 10 m apart in Joshua Tree, 2 m at Olympic, and 1 m in Yosemite. Heights and coordinates are approximate. These are game maps.
* Reconstruct plant cover using aerial imagery and the park-specific methods linked above. Plants, canopy gaps, weather, individual rock faces, water flow and sounds are artistic approximations. Buildings and other visitor infrastructure are incomplete. The Explore chooser uses Godot captures of the three levels. [breeze.py](breeze.py) synthesizes all Explore sound offline.

For a regression pass after Godot import, run `godot --headless --script res://tests/explore.gd`. It opens the real desk and visits all three trails, follows entire loops at three time steps, exercises navigation and returns to a race.
