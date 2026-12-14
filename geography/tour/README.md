# Rebuilding the regional courses

The routes folder stores each selected trail and the sources of its segments. The charts folder contains the smoothed race lines. In a CSV, d is distance from the start in game units, E and N are local UTM metres, h is elevation in metres and gps_m is the station on the assembled source trace. The start may move to a suitable straight. The scale is 1.65 game units per metre.

The terrain folder supplies a local 2 m elevation grid and a coarser regional elevation grid for each park, aerial RGB and near-infrared samples, coordinate metadata, and projection.py. DEM interpolation, smoothing, corner widening, foliage sampling from aerial vegetation contrast and hand-placed scenery make this an interpretation. Vegetation species, weather, controls, rails, trailside buildings and individual objects are art directed.

Use Python 3 with NumPy, SciPy, pycairo and system libPROJ. Run commands here in a copy of the editable project. Godot ignores this folder. It uses the baked resources under atlas instead.

* `python3 routesheet.py` overlays the assembled trails on the aerial imagery.
* `python3 make.py YOSE` replaces the Yosemite grid, line, roadside and woodland data, chart, metadata and schedule. Additional park codes can follow. Check hand-placed landmarks, shortcuts, route lengths in trip.gd and camera timing after changing geometry.
* `python3 fit.py` reports the 95th percentile and largest distance from each race line to the source, followed by the maximum reverse distance. The traces are sampled every 0.1 m horizontally. Values describe fitting changes only. They do not measure survey error.

| Code | Race to source p95, m | Race to source max, m | Source to race max, m |
| --- | ---: | ---: | ---: |
| ACAD | 1.46 | 4.54 | 6.9 |
| GRSM | 2.77 | 5.01 | 6.15 |
| LAVO | 1.36 | 5.79 | 12.53 |
| MORA | 2.61 | 7.65 | 13.41 |
| OLYM | 2.8 | 5.06 | 17.26 |
| REDW | 0.97 | 5.03 | 5.29 |
| ROMO | 0.95 | 3.7 | 5.06 |
| SUCR | 3.08 | 5.41 | 18.2 |
| WHSA | 1.41 | 4.12 | 4.55 |
| YELL | 1.07 | 4.77 | 6.05 |
| YOSE | 0.58 | 3.82 | 5.61 |
