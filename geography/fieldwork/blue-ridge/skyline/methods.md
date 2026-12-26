# Skyline Drive measurements

[Stop decision](README.md) · [Sources](sources.json) · [Photos](photos.json) · [Series recovery code](../restore.py)

**Observed** records include the source line, agency labels, JPEGs, terrain grids and photographs. Distances, heights, angles and visibility tests are **derived**. Historic datum selection, visual road edges and bay locations are **estimates**. Both stages, all eye heights, the tunnel wheel profile and every player action are **proposals**.

## Frame and station

Use [assembly.json](../data/assembly.json) key SKY with [lines.geojson](../data/lines.geojson) through [measure.py](../measure.py). Positive s follows the 32,374.954 m source line south from E 732135.810 N 4288131.725. A equals option tunnel, local distance s − 8150. B equals option crest, s − 20600. Blank local fields are outside both cuts. No horizontal edits or connecting links. Regenerating this chain gave identical coordinates to the independent connected line used here.

All E,N coordinates are NAD83 / UTM 17N, EPSG:26917. Heights are NAVD88 metres except photo metadata and published elevations with unspecified vertical references. Follow the [option origin](../options.json) before any game scaling. X = E − 733000, Y = H − 800, Z = 4280000 − N. For A start (733243.2, 4282410.1, 708.1) this gives (243.2, −91.9, −2410.1). The raw geodetic round trip of all controls differs by less than 1 mm. Decimal places support rechecking a calculation, not location accuracy.

Here the tangent is a chord from s − 7 to s + 7. Angles are clockwise from grid north, positive offsets to the right of travel. For each driving cue, compare headings of 30 m chords centered 45 m before and after. The series chart uses shorter chords and 40 m turn windows. Both find the strongest sustained A left just after Meadow Spring. For the chart, ground grade spans 20 m, shortened at endpoints. Ignoring portal overlap, sampled grades range from −3.51% to +8.16% on A and −8.26% to +7.36% on B. A wall or misplaced center can change the apparent bank and grade.

The 2014 1 m USGS VA Shenandoah series covers both axes and cross sections. The more recent windows had valid values along only 1.05% of A and 14.04% of B at 1 m stations. On that overlap, 95th percentile absolute height differences were 0.088 and 0.140 m. Keep one vintage. In the shared [raster register](../data/rasters.json), ridge is the box E 727000–735000, N 4271650–4283500. Sample cell centers with bilinear interpolation. The chosen tile seam convention and the shared reader agree at all 13,392 one-metre axis samples. The entire 32 km source does **not** have demonstrated 1 m coverage.

## Where a place actually sits

[controls.csv](controls.csv) has 17 approximate National Register UTM references from nr §10 pp. 141–142, nine image readings and two independent points. Use nearest projection onto the full axis and the dot product with the right normal. Mileposts and Central District CLI feature IDs are cross-references, not measurements.

The old sheets give zone 17 but omit datum on those pages. Reading the numbers directly as modern UTM misses the visible Tunnel, Buck and Hazel bay samples by 221, 224 and 213 m. Treating the source as NAD27 moves them roughly +17.5 m east and +221 m north, leaving 1.8, 4.5 and 16.3 m respectively. Reproduce with inverse UTM 17 Clarke 1866, PROJ hgridshift using the conus record, then UTM 17 GRS80. The reverse transform returns the transcribed inputs within 1 mm. The historical Thornton Gap entrance reference still lands about 95 m from the axis. Never use it for the start. Buck's historical 2,545 ft elevation is inconsistent with the [NPS overlook](https://www.nps.gov/places/000/buck-hollow-overlook.htm) at 826 m and the sampled bay near 825 m.

For tube-b read outer pixel corners from the northwest. E = 732700 + 1.25 × column, N = 4283300 − 1.25 × row. The tie marks identify approximate visible entrances and exits or widening limits. Allow at least 10 m for review. A parking sample cannot fix an exact walk path, apron, stop or turn radius. Check the [Thornton Gap](https://www.nps.gov/shen/planyourvisit/upload/thorntongap_roadtrail.pdf) and [Skyland](https://www.nps.gov/shen/planyourvisit/upload/2025_Skyland_RoadTrail_508.pdf) maps for crossing order.

## Independent pavement check

The six primary USDA FSA footprints intersecting the study windows all report **23 October 2023**, 0.6 m source pixels. See aerial-sky-q in the register. The service mosaics and resamples them. The five requested RGB windows are 0.8–1.5 m per output pixel. No seam selection or subpixel edge precision is implied.

[alignment.csv](alignment.csv) preserves 90 attempts, including 60 without a usable pair of edges. Inspect each station as a 40 m by 18 m rotated patch, facing down along the tangent. Read the left and right apparent boundaries on the cross-axis line with metre ticks and a shifted horizontal origin, without displaying the TNM trace. Record their signed offsets after restoring the shift. Midpoint forward residual is the signed offset from the station. Reverse residual is the shortest distance from that image midpoint to any part of the full trace. Pixel columns and rows use the same northwest corner convention for each window.

| Subset | Pairs read | Median absolute offset | Worst station to midpoint | Worst midpoint to trace |
| --- | ---: | ---: | ---: | ---: |
| A | 14 | 1.25 m | 5.00 m left at s9350 | 5.00 m |
| B | 15 | 2.50 m | 4.25 m left at s22320 and s22340 | 4.25 m |
| A grid | 1 | 3.50 m | 3.50 m left at s8140 | 3.50 m |

These are isolated samples selected around turns and openings, not whole-line errors. At s9350 one apparent edge merges with the approach to parking. At s22320 shifting the line to the image center would put its proposed left edge at 1083.32 m, 1.85 m below the image center. At s24900 the trace lies by the apparent left edge and the image center is 3.25 m right. Check both against lidar and additional dated ground views. Do not globally translate the road. Shade, tree cover, the tunnel roof, bays, junctions and an implausibly wide sample were left blank. Record actual curbs before setting road width.

## Marys Rock Tunnel

| Evidence | Interpretation |
| --- | --- |
| TNM feature 34/36553843 | Survey line s9086.629–9272.693, 186.064 m. This is the mapped tunnel feature. |
| [FHWA inventory](https://services.arcgis.com/xOi1kZaI0eWDREZv/arcgis/rest/services/NTAD_National_Tunnel_Inventory/FeatureServer/0), 4840004P0000000, 2025 | G.1 centerline length 583 ft (177.7 m), two lanes, curb width 23 ft (7.01 m), each walk 2.5 ft (0.76 m). G.2 is 12.7 ft. The [NPS visitor page](https://www.nps.gov/places/000/marys-rock-tunnel.htm) gives 12 ft 8 in. These constrain a blockout, not the full arch profile. I.13/I.14 project near s9073, 3.2 m right. A portal point is not a centerline endpoint. |
| nr §7 p. 65, nhl narrative and inventory, cli p. 69, [NPS construction history](https://www.nps.gov/articles/000/skyline_drive.htm) | Narrative 610 ft agrees approximately with TNM. Other records say 670 or 690 ft. Preserve the discrepancy. The original bore dates to 1932. The later concrete lining spans 1958–59. Do not read the inventory's 1959 date as original excavation. |
| [Portal section samples](portal.csv) | Ground at s9084 is 762.43 m, at s9278 769.67 m. Both are continuous across ±3 m. A straight height interpolation over 194 m gives about +3.73%. At s9145 the bare surface is 819.23 m, **54.53 m above** this estimate. |

The chord is a placeholder for wheel contact. Keep original ground, visible roof and road as separate surfaces. The contact transition extends beyond the tunnel vector to clear contaminated edge pixels. Preserve rough rock around the opening, a lined interior and the retaining slope over the north side. [The HAER plan](https://tile.loc.gov/storage-services/service/pnp/habshaer/va/va1700/va1798/sheet/00014v.jpg) by Michael P. Lanning (1996, VA-119 sheet 14) gives 610 ft for the original bore and diagrams the pullout island. Its perspectives show portal shapes but cannot resolve a modern arch section or longitudinal grade.

The [1996 photo index](https://tile.loc.gov/storage-services/master/pnp/habshaer/va/va1700/va1798/data/va1798cap.pdf) identifies William A. Faust II’s [north approach](https://tile.loc.gov/storage-services/service/pnp/habshaer/va/va1700/va1798/photos/192442pv.jpg), [liner edge](https://tile.loc.gov/storage-services/service/pnp/habshaer/va/va1700/va1798/photos/192443pv.jpg), [south approach](https://tile.loc.gov/storage-services/service/pnp/habshaer/va/va1700/va1798/photos/192444pv.jpg) and [interior facing south](https://tile.loc.gov/storage-services/service/pnp/habshaer/va/va1700/va1798/photos/192445pv.jpg). The liner stops short of a jagged rock lip. The north view has a diagonal slab over the right side and a grate at the left curb. The reverse shows a grate to the right and a wet wall on the left. Compare [Katy Cain's fall image](https://commons.wikimedia.org/wiki/File:Mary%27s_Rock_Tunnel_(22700899852).jpg) and CLI fig. 21 for independent changes in foliage and pavement. Confirm present curbs, drainage and seepage before modeling them. A historical wet face cannot establish permanent flow.

## Camera replay

Run **python3 check.py** in this directory to verify the station links, register fields, measured offsets and target angles offline with Shapely and pyproj. With the series Python dependencies and a dedicated external cache, recover just these inputs. The final comparison uses a temporary result.

~~~sh
CACHE=$(mktemp -d)
python3 ../restore.py "$CACHE" --only old_x73y429 old_x73y428 old_x72y428
python3 ../restore.py "$CACHE" --group horizon --only USGS_1_n39w079
python3 ../restore.py "$CACHE" --group aerial --only tube-b buck pinna thorofare-c meadow
python3 sightlines.py "$CACHE/heights/old_x73y429.tif" "$CACHE/heights/old_x73y428.tif" "$CACHE/heights/old_x72y428.tif" "$CACHE/horizon/USGS_1_n39w079.tif" > "$CACHE/skyline-rays.csv"
diff -u sightlines.csv "$CACHE/skyline-rays.csv"
~~~

[observers.csv](observers.csv) sets each origin and test azimuth. Treat 2.05 m as a chase-height hypothesis, 1 m as a low sensitivity test and 1.60 m as a standing eye. Use ±38° around the tangent for a first 16:9 screen. No boom offset, pitch, roll or player steering is simulated. The 96° opening is a trial direction, not a solar calculation. A camera facing along an overlook can turn freely after stopping.

[sightlines.py](sightlines.py) finds the highest angular point in three ranges. The 1 m grid serves 2–500 m by 1 m. The n39w079 1 arc-second grid serves 510–1995 m and 2010–24000 m by 15 m. This oversamples the coarse grid. Subtract d²/12742000 m for earth curvature and omit refraction. Clearance is the far maximum minus the higher of the two closer maxima. Near-zero values are inconclusive. A maximum at the outer edge means the view may continue. A positive value never guarantees visibility through canopy.

[landmarks.csv](landmarks.csv) uses the same eyes and elevation formula. Aim at each GNIS landform label, evaluate ground there, and compare to the highest intervening angle before distance d minus min(200 m, d/5). This excludes the last part of the target's own slope. It tests a label, not a whole mountain. GNIS gives Thorofare Mountain and Pinnacle Peak the same coordinates. Skinner Ridge and Pinnacle Ridge labels likewise cannot define their full visible crests. The Gazetteer service carries a future refresh label. See the dated hashes in the register.

The Thorofare camera point has about 4.7 m reported horizontal uncertainty. EXIF yaw 145.22° true minus 1.65° grid convergence gives 143.57°. Old Rag lies near 134.6°, Thorofare near 80.7°. This is a side view **from** the overlook. Do not infer camera height from EXIF altitude. The other photographs lack surveyed camera poses.

## Nearby obstructions

The two strongest apparent openings deserve a check against actual lidar. At Pinnacles the approach rays can clear the land surface while meeting high returns above it. Compare s13675 and s13775 against the opening at s13884. At Thorofare compare s22450 and s22500 with the independent photo position B08. The latter is about 40 m off the trace and 4 m lower. It is a side view near the overlook, unavailable as a straight-ahead camera pose on the road.

A future 4K drive should repeat each view forward, backward and in split screen under dry daylight, dawn haze and boost. Check rapid exposure changes, wall and roof clipping, wheel contact across both portal joins, far-ridge jitter in motion, fog contrast through braking zones and a camera return that puts the player on valid pavement. None of those play tests has occurred.
