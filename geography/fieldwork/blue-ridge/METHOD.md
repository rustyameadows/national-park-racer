# How to reuse the Blue Ridge survey

[Study](README.md) · [Source lines](data/lines.geojson) · [Flight footprints](data/footprints.json) · [Station profiles](profiles/) · [Ground grids](terrain/) · [Options](options.json)

## Read without a network

All eight proposed or current cuts have a geographic line, a section through the ground every five metres or closer, and two map backgrounds. The [reading notes](fieldbook.json) refer to the original station columns. Each named point has an evidence path. Open [the maps](maps/) directly or use the local Game Guide. The offline tests use the game files in this checkout.

```sh
D=geography/fieldwork/blue-ridge
python3 -B "$D/verify.py"
python3 -B geography/fieldwork/index/lookup.py --check --atlas
python3 -B docs/road-trips/test_scout.py
```

The [study manifest](study.json) connects aliases and source registers with the four stops. Use `lookup.py --source` with an agency ID, URL fragment, creator, tile or digest. Examples include 2668277, 5140182P0000000 and 39404411194. The check compares recorded URL strings offline. It does not test whether remote sites still respond.

## Coordinate frames and accuracy

National Map line features are in longitude, latitude with their original vertex order. The [query register](data/queries.json) identifies exact responses, including features outside the chosen lines. Each selected feature has a query name, layer and object ID. Read the permanent ID as well. Layer 37 and the road layers spell that field differently. Follow [assembly.json](data/assembly.json) in order, respecting the reversal flag on each record. Stations use metres in **NAD83 / UTM 17N, EPSG:26917**. Direction is clockwise from grid north. Right is positive looking along the line. Horizontal source accuracy varies.

Use the local `origin` in [options.json](options.json). With absolute metres E, N, H, use X = E − E₀, Z = N₀ − N and Y = H − H₀. Export scale is undecided for proposed races. For a check, the first lake sample is E 623243.537, N 4145319.103, H 760.478. Its offset at Peaks is X −156.463, Z −19.103, Y 0.478. Add X and Y, subtract Z to recover the original. [maps.py](maps.py) also checks each map point after a round trip to longitude and latitude. Its 2 mm tolerance tests numeric transformation only.

The original Fighting Creek plan uses WGS84 / UTM 17N (EPSG:32617). Decode the 4,633 little-endian records of seven floats in [line.dat](../../../atlas/GRSM/line.dat), undo scale 1.65, reverse local Z and restore E 269920, N 3952080, H 459. Check the [chart](../../tour/charts/GRSM-line.csv) within 0.1 mm before transforming E,N to the common frame through longitude and latitude. No vertical adjustment to the chart was assumed. Horizontal datum realization and the original elevation service limit comparison. The line measures 1,398.41 m in plan including the closing edge. Distance along the timed loop is 1,403.83 m. The open chart omits that last edge. Compare the NPS property of 1,480.26 m with 1,481.35 m for the projected trail. These are four different measurements. Game basis [65444e8d](https://github.com/rustyameadows/national-park-racer/tree/65444e8d), World `c69ce2511e2656cbd3c64a713dc7e273225a7c81761dab109b37edf37a0cff4e`.

## What a profile measures

| Column or record | Interpretation |
| --- | --- |
| `local_m`, `axis_m` | Distance from proposed grid and from the original study origin. The Abbott lap starts at LAK s1250 and wraps. GRSM uses the runtime distance, wrapping to zero. Retain the last row at full length. |
| `E`, `N`, `heading_deg` | Projected metres and a tangent over ±3 m, shortened at stage ends. Surface and camera position are independent. |
| `H_ground`, `ground_grade_pct` | NAVD88 bare earth in metres, bilinear between native 1 m pixel centres. Grade uses ±10 m along the line, clipped at open ends. A window can straddle a portal. |
| `H_L8` … `H_R8` | Six samples 2, 4 and 8 m left and right normal to the tangent. A bank or stream can occur inside this span. Width cannot be inferred from a low grade alone. |
| `turn40_deg` | Signed change between successive plan chords, each 20 m. Positive turns right. Omitted within 20 m of an open end. This measures how much direction changes, independent of speed. |
| `special`, `H_separate` | Inspection window and independent height. The game chart supplies Fighting Creek. Between Skyline s9084 and s9278 a straight portal chord illustrates the difference from the ridge. That is an estimate. Blank heights are intentional. |
| [results.json](profiles/results.json) | Counts, ground range, largest sampled turn and raw heading spread over the preceding 40 m and following 100 m. `inspect_axis` is a screening list of unflagged ground over 15% by first/last station, peak station and signed grade. This is a diagnostic choice, never a speed or contact limit. |

Recompute fit both ways using points every 0.1 m in plan and a nearest-neighbour search. The worst offsets from game to trail and from trail to game are 5.013 and 6.148 m. Sampling contributes up to about 5 cm. Roaring Fork has three short reversed joins, including a self-crossing that a regular 5 m sample skips. [The repair](profiles/fork-repair.json) keeps both end stations and the new midpoint for each pair. No other input was shifted. The diagnostic line and all its references retain the original station scale.

## Ground, imagery and credit

- The 12 original [3DEP files](data/rasters.json) have acquisition dates, service IDs, metadata fingerprints and exact inclusive byte intervals. The 1 m grids are NAD83 UTM 17N and NAVD88 metres. Use the older Shenandoah tiles. The newer ones supply valid ground at only 1.05% and 14.04% of samples along these two cuts. All selected routes pass checks at one-metre spacing plus the end. All recorded lateral positions are finite. The larger ridge rectangle has no-data outside the covered corridor. Seven coarser regional files give horizon context.
- [Eight GeoTIFFs](terrain/grids.json) preserve the 5 m block means and two smaller 1 m windows. A block with any missing sample stays missing. Mask −32768 and multiply the raw signed 16-bit value by 0.1 for metres. Apply the scale once. Hash the uncompressed samples as little-endian Int16 in row order to compare encoders. Shaded relief uses those values with northwest lighting. Grey margins indicate missing ground. Use the original windows for close work. The [Cades Cove measurement](cove/README.md) uses the additional x24y395 window for an untimed study.
- Air photos come from USDA Farm Service Agency NAIP through USGS The National Map. The [27 JPEG exports](orthos/) retain exact service bytes. Their requested steps are display spacings. Intersecting [primary records](data/footprints.json) report 0.6 m. All overlapping candidates agree on the date for each window. A service mosaic can change at its seams. The capture dates are 23 October 2023 at Skyline, 2 November 2023 at Peaks, 4 October 2022 at Linn, and 4 April 2021 in the Smokies. The [register](data/rasters.json) gives bounds west, south, east, north. At pixel centre E = west + (column + 0.5) × step and N = north − (row + 0.5) × step. For additional Explore windows, nearby queries in the [catalogue records](data/footprints.json) supplied intersecting primary polygons. Their union covers each crop. The service can change. The Peaks plan uses `abbott-plan`. The Game Guide uses the wider `peaks-c`.
- Data courtesy of the U.S. Geological Survey and USDA Farm Service Agency. [USGS National Map terms](https://www.usgs.gov/faqs/what-are-terms-uselicensing-map-services-and-data-national-map) cover these public-domain services. For each [published ground or aerial view](data/photos.json), preserve the creator, archive ID, record, capture date, rights and exact source digest. The WebP copies retain native dimensions. No automatic clearance extends to associated maps, drawings or photographs. The local registers give more detailed attribution. Do not distribute the full working cache.

## Rebuild or extend

Use Python 3.9 with [the tested package versions](requirements.txt) for exact reproduction. Package versions, compression and projection libraries can affect byte output. Start at the repository root with a dedicated temporary folder. No game asset is written.

```sh
D=geography/fieldwork/blue-ridge
WORK=$(mktemp -d)
python3 -m venv "$WORK/env"
P="$WORK/env/bin/python"
"$P" -m pip install -r "$D/requirements.txt"
"$P" -B "$D/skyline/check.py"
"$P" -B "$D/parkway/check.py"
"$P" -B "$D/smokies/check.py"
"$P" -B "$D/maps.py" "$WORK/maps"
diff -qr "$D/maps" "$WORK/maps"
```

To repeat measurements with the raw ground data, restore the sparse files outside the project. The downloads can be large. File size on disk may differ from the sum of the downloaded ranges. Read only the registered windows. A zero outside them is meaningless.

```sh
"$P" -B "$D/restore.py" "$WORK" --group metadata
"$P" -B "$D/restore.py" "$WORK" --group near
"$P" -B "$D/restore.py" "$WORK" --group near --check
"$P" -B "$D/measure.py" "$WORK" "$WORK/profiles"
diff -qr "$D/profiles" "$WORK/profiles"
"$P" -B "$D/terrain.py" "$WORK" "$WORK/terrain"
"$P" -B "$D/parkway/check.py" --cache "$WORK"
```

The `aerial`, `queries` and `horizon` groups are independent. Add `--only` and one or more keys for focused recovery. Use `--check` to verify local bytes without a network. Services can change or withdraw responses. A mismatch stops restoration and leaves the published evidence intact. Keep a changed response in a separate study. The [Skyline method](skyline/methods.md) explains replaying the horizon rays.

**From survey to playable route.** At the time of the original study the proposed stages had no driving tests. See [the playable edition](../../../web/gpu/parks/blue_ridge/README.md) for the fitted routes, camera register, game distances and checks introduced in the Mac build. Validate offsets from both road edges, crossfall, every span, contact, starts, recovery, runoff, visibility and performance in a game build. The registered lines are evidence for that work. The [park terrain guide](../../../docs/park-terrain.md) describes the transition to a playable asset.
