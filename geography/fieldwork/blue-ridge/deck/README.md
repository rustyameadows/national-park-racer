# Linn Cove · measured road and ground

[Local decisions](../parkway/linn-cove-viaduct.md) · [Section table](sections.csv) · [Summary](results.json) · [Selected returns](returns.csv.gz) · [Two original files](../data/rasters.json) · [Recovery method](../METHOD.md)

**Keep two surfaces.** At LNV s12325 the fitted center is 1.20 m right of the mapped line and at H 1,337.59 m. The 1 m DEM there is 1,318.41 m. Draping the road onto that ground would drop the deck over 19 m. The raised road is a proposal derived from laser returns. It has no collision, rails, piers or playable mesh.

| Finding | Use |
| --- | --- |
| 80 consecutive sections in 5 m steps from s12125 through s12520 | Includes the transition into both approaches. The 395 m sample span does **not** establish abutment positions. Retain the [drawing and span evidence](../parkway/linn-spans.csv). |
| Fitted midpoint from −1.48 to +2.86 m relative to LNV | A single horizontal correction fails. The bright pixels in the air photo and the federal inventory pin also disagree with this alignment. |
| Rightward rise of +10.67% near s12190, −10.23% at s12325 and +10.12% at s12510 | The bank reverses near s12265–12270 and s12420–12430. Use the full signed profile through the turns. Positive means the right side is higher looking southbound. |
| Estimated midpoint height above sampled ground up to 23.21 m at s12270 | This compares pavement with bare earth. The box has depth. This number cannot locate a pier, a trail clearance or a navigable void. |
| Median 11.06 m between raised return bands | The bands are candidate rail tops. Keep them separate from the 10.668 m original curb width, 11.43 m precast width and 11.7 m inventory width. See the [engineering section](../parkway/dimensions.csv). |

## Method

The [Avery County metadata](https://prd-tnm.s3.amazonaws.com/StagedProducts/Elevation/metadata/NC_Phase5_2018_A18/NC_Phase5_Avery_2017/reports/vendor_provided_xml/NCEM_Phase5_ClassifiedPointCloud_Metadata.xml) documents the February–April **2017** acquisition by North Carolina Emergency Management. The USGS collection label contains 2018. Each LAZ file carries NAD83(2011) NC State Plane in US survey feet (EPSG:6543), and NAVD88 Geoid12B height in US survey feet (EPSG:6360). The source register gives both dates, URLs, point counts and byte fingerprints. Credit NC Emergency Management and USGS The National Map. Historical research for a fictional game only.

[deck.py](../deck.py) reads 88,433,195 points and retains 60,579 classified as bridges (14) within 35 m of quarter-metre samples along LNV s12040–12590. No classification is inferred. The compressed CSV stores the file index in sorted filename order (0 ends in 6612, 1 ends in 6616), zero-based point ordinal, and original X, Y, Z integers. Multiply by 0.01 for survey feet. Transform XY to EPSG:26917. Multiply vertical feet by 1200/3937. Avoid a second arbitrary offset to match an image. Horizontal datum realizations, relative accuracy, intervening resurfacing and acquisition date still limit placement.

1. At each station take a tangent from the chord ±6 m along LNV. Collect returns within 2.5 m longitudinally and 20 m laterally. Neighbouring bins can overlap on curves. Hold out every fifth original file ordinal before fitting or finding rails.
2. Check the 1st–99th percentile span and midpoint of that envelope. Fit a local plane over the central ±4.35 m with along-road and transverse terms. Refit three times in total, excluding residuals above 0.14 m after each fit.
3. Find a raised band on each side, at least 4.4 m off center and 0.65–1.30 m above the plane. Use the two median lateral offsets to estimate the center. Require at least 200 local returns, 80 retained plane points and 10 raised returns per side. The tested roadway surface is deliberately narrower than the complete deck.
4. Test the plane against held-out returns in the central ±4.25 m. Over the 80 windows, 6,263 held-out section observations (6,179 distinct returns) give a median section p95 of 2.77 cm, largest section p95 3.94 cm and worst individual residual 7.17 cm. These are in-survey fit errors. They do not establish absolute survey accuracy. The changes through zero and magnitudes are consistent with the [engineers’ account](https://doi.org/10.15554/pcij.09011985.38.53).
5. Sample bare ground at the fitted center, keeping the original line profile unchanged. The separate [main route profile](../profiles/viaduct.csv) remains on LNV. Two ground readings a metre apart can differ substantially here.

## Replay

Use the [survey environment](../METHOD.md#rebuild-or-extend). No network is needed for the first three commands. Offline replay recomputes the plane and rail bands from the retained observations and reads the previously recorded center-ground samples. The optional last two commands reselect the points, remeasure bare ground and rebuild all records from the cache, including the two 1 m terrain windows in the shared method.

```sh
"$P" -B "$D/deck.py" "$WORK/deck-fit"
diff "$D/deck/sections.csv" "$WORK/deck-fit/sections.csv"
diff "$D/deck/results.json" "$WORK/deck-fit/results.json"
"$P" -B "$D/restore.py" "$WORK" --group cloud
"$P" -B "$D/deck.py" "$WORK/deck-from-source" --cache "$WORK"
```

The summary hashes the decoded five-column table as little-endian 64-bit integers. Compression across platforms may differ. Before play, fit a smooth line to the measured centers, inspect rail gaps and approach joints and drive through the transitions with real suspension and camera motion. Do not infer the actual span length from the classified points.
