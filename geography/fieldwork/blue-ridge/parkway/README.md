# Blue Ridge Parkway · two local studies

One NPS unit, two stops in [Blue Ridge Run](../study.json). Reviewed 26 December 2026 by `parkway`. The [catalog](../../../../docs/road-trips/catalog.json) and [Mac trip map](../../../../apple/Platform/RoadTrips.swift) carry these names. Neither has a race code or an Explore bundle. The surveyed lines and all play ideas here are proposals. Travel between stops is a cut.

| Stop | First choice | Strong alternative | Explore focus |
| --- | --- | --- | --- |
| 2 · [Peaks of Otter, Virginia](peaks-of-otter.md) | Abbott Lake, a short clockwise lap with two different crossings | A ridge climb and descent from Fallingwater to the lake | Water, the island, the lodge and the summit looking back |
| 3 · [Linn Cove Viaduct, North Carolina](linn-cove-viaduct.md) | A southbound stage from beyond Rough Ridge across the viaduct | A wider opening from Pilot Ridge and a finish beyond the two Wilson Creek crossings | See the same bend from road level, Rough Ridge and a separate trail below |

The lake supplies a repeated turn and recovery problem. Linn supplies the change of banking and depth. Taken together they leave room for Skyline’s high road and the Smokies’ wooded setting. No connection between race windows or continuous playable park is assumed.

## Find the evidence

| Record | What to recover |
| --- | --- |
| [Regional choices](../options.json) · [line parts](../data/lines.geojson) · [assembly](../data/assembly.json) | Source direction, exact part order, proposed grid and finish, and broad areas where ground alone cannot represent contact |
| [Regional vector queries](../data/queries.json) · [terrain and imagery](../data/rasters.json) | Primary axes, 1 m USGS 3DEP windows, regional horizon sources and aerial requests. The AP and AL rows below identify the two precise local image windows by hash. |
| [Sources](sources.csv) | NPS visitor records, access restrictions, trail maps, landscape plan, engineering history, plan sheets and supplemental survey requests. Dates describe the source record where known. Bytes and SHA-256 refer to retrieved responses. L7 has indexed text only. |
| [Photos](photos.csv) | Two credited color views, 13 inspected David Haas archive views and seven page references. PA and LA have explicit public domain records. H numbers refer to the HAER NC-42 negative and its matching G6 caption. Links do not confer redistribution rights. |
| [Road and trail ties](access.csv) | Per-feature permanent ID, source vintage and label, interpretation, endpoint coordinates and nearest stations. An intersection in plan can be grade separated. |
| [Mileposts and bridge inventory](inventory.csv) | Legacy NPS mileposts and FHWA structure records, original pins, independent projections and offsets. Only use the labels as lookup keys. |
| [Fallingwater offsets](pky-checks.csv) | Terrain and color tests across the Parkway climb. Diagnostics only. The original line stays in the race comparison. |
| [Landscape fit](plan-fit.csv) · [dimensions](dimensions.csv) · [viaduct spans](linn-spans.csv) | Reproducible plan-to-aerial check at the lake and relative bearing-to-bearing distances at the viaduct. Both have explicit limits in the local studies. |
| [Sightlines](sightlines.csv) · [offline check](check.py) | Candidate camera positions and 51 terrain tests, including obstructions. No full camera pose, image location, lens or driver view was recovered from an archive caption. |

## Station convention

`s` is distance in horizontal metres along the assembled source before cropping, smoothing, width changes or game scale. It never denotes a road milepost. Use [the shared measurement code](../measure.py) for the exact curves. Sources are longitude then latitude, EPSG:4326. Project into NAD83 / UTM 17N, EPSG:26917, easting then northing. Bearings run clockwise from grid north. Elevations use metres NAVD88 for the 3DEP windows only.

| Axis | Increasing direction | Station zero E, N (m) | Source extent (m) |
| --- | --- | --- | ---: |
| LAK | Clockwise from the Johnson Farm junction | 623357.38, 4145529.02 | 1503.801 |
| PKY | Southbound from the northeast of Peaks | 629175.15, 4150859.20 | 19370.057 |
| LNV | Southbound from the northeast of the Grandfather Mountain window | 433552.52, 3999424.01 | 22102.017 |

The proposed origins (E, N, height) are (623400, 4145300, 760) at Peaks and (427000, 3995000, 1250) at Linn. Subtract the origin for X east and Y up. For Z south subtract northing from origin northing. Keep coordinates unscaled until game export. A display decimal is useful for reproduction and does not certify field accuracy.

## Read a view test

Each row names the observer axis and its local station. `37/2764221` uses its own USGS trail feature in source order beginning above Rough Ridge. Observer offsets of 1.15 m and 1.60 m are trial heights above sampled ground. The target is a cell, water sample, island footprint or plan position. Bridge rows target ground under the road to measure how high a visible deck would have to be.

Sample bilinear ground at both endpoints and every 1 m between them. The greatest intermediate rise divided by distance determines the bare-earth horizon. Extend that ray to target distance. The resulting tangent height is the minimum target top needed to clear the intervening ground. A value below ground at the target passes this terrain-only check. Ignore tiny differences at flat water. The test omits trees, structures, atmospheric effects and Earth curvature. It cannot establish wheel contact, water level, trail access or an unobstructed photographic match.

Run `python3 -B geography/fieldwork/blue-ridge/parkway/check.py` from the repository using the regional survey environment. Add `--cache PATH` pointing at the [restored windows](../restore.py) to repeat the terrain rays. Check current [park notices](https://www.nps.gov/blri/planyourvisit/roadclosures.htm) and [site restrictions](https://www.nps.gov/blri/learn/management/compendium-cfr-1-5.htm) for any real visit. The game routes are fictional vehicle use.
