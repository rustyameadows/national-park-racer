# Cades Cove · the valley from the road

[Smokies study](../smokies/README.md#cades-cove--untimed-valley-study) · [Local viewer](http://127.0.0.1:4178/world/courses/grsm/#valley) · [Geographic map](road.geojson) · [Ground](ground.csv) · [Skyline](skyline.csv) · [Source order](assembly.json)

**Give the meadow to the player for a photograph.** At the east meadow, look south across the grass. Keep the driver in control along the westward road. A side view works better than staging an automatic forward reveal here. A stronger forward-facing opportunity in the table is the bend near Native Plant Overlook. The near shoulder there includes woodland. Check canopy before committing to that shot.

This is a separate Explore proposal in Great Smoky Mountains National Park. The [NPS visitor description](https://www.nps.gov/grsm/planyourvisit/cadescove.htm) provides context. The maps and measurements here are for a fictional game. Do not infer open roads, access, parking or vehicle routing from this work.

## Where to look

Each comparison uses ground plus 1.2 m at the road point. A positive margin means the highest distant terrain rises above both nearer ranges at that grid bearing. No tree, structure, haze or lighting model is included. The samples in the [vegetation study](../smokies/overstory.csv) describe both sides 35 m away from the road at the stated or nearest whole metre.

| Position on the named road | Along travel | Other view | Interpretation |
| --- | --- | --- | --- |
| s1000 · east meadow | At 273° the nearer rise at 370 m just covers the skyline by 0.10°. At 3.5 m eye height the margin changes to +0.23°. | At 180° the 4.38 km ridge stands 6.99° above the foreground. At 185° the margin is 7.44°. | Both shoulders are mapped as cultivated grassland. Prefer the broad side view. The forward result is too close to call. |
| s1943.97 · John Oliver access | +0.80° at 251° | +7.25° south | Use the pullout to separate a view across the valley from a walk toward the cabin to the north. Compare the parking pin with the [closer image](../orthos/cove-oliver.jpg). |
| s4693.07 · Hyatt Lane | −1.36° at 272° | +5.80° at 140° | Each shoulder is grassland. Turn to the southeast here. [Crossroad aerial](../orthos/cove-hyatt.jpg). |
| s6038.14 · Native Plant Overlook | +5.44° at 177° toward a point 9.05 km away | The score toward 142° stays above 6.5° across a 31° sample. | Check the turn from the road at speed. The crest can still be masked by nearby pines. |
| s9002.41 · Cable Mill approach | +4.41° at 145° | +1.19° at 180° | The three nearest land-cover samples at s9004 are developed. Study the [parking and foot approach](../orthos/cove-mill.jpg) separately from any ridge composition. |
| s12922.82 · Bunting Branch | +1.28° at 60° | −3.65° due south | One side is mixed oak and pine, the other grassland. Preserve that change in enclosure on the return. |

These are selected sightlines, rounded for comparison. The complete sweep includes the orientation shelter and Lone Grove. Tiny differences around zero are sensitive to surface error, camera placement, grid spacing and survey vintage.

## What was measured

- The [agency observations](../smokies/observations.json) provide 47 connected named segments. The 16,449.709 m open trace has a 326.98 m end gap. Four surveyed entrance links add 385.466 m, closing a 16,835.175 m geometric loop. The [ordered segments](assembly.json) preserve every source ID, reversal, length and separate entrance flag. Keep the five stored direction conflicts and the unresolved RD727 mill junction in the [local notes](../smokies/README.md). Never interpolate a straight line through the end gap.
- The [2016 USGS window](../data/rasters.json) used 56 inclusive byte ranges of tile x24y395, NAD83 UTM zone 17N, NAVD88 metres. All 44,000,000 cells were valid. [Portable ground](../terrain/cove.tif) and [shaded relief](../terrain/cove.webp) use the common [5 m method](../METHOD.md#ground-imagery-and-credit). [The 4 April 2021 air photo](../orthos/cove.jpg) has a 4 m overview grid. See [the footprint records](../data/footprints.json) for the individual source tiles. Data courtesy of USGS and USDA Farm Service Agency.
- The ground checker tested 16,837 positions at 1 m intervals including both ends. Terrain beneath the line ranges from 520.35 to 590.48 m. The 3,376 saved sections include 5 m steps, controls and the closing point. Left and right offsets of 2, 4, 8 and 35 m use the tangent between points 5 m either side. Ground grade is a centred 20 m difference. The largest absolute grade is 17.84% around s9990. Check the bench and edge alignment before using any of these as pavement. The unverified entrance joins affect the tangent and grade near the seam.
- For eight controls, two proposed eye heights and every whole grid degree, [the sampler](../cove.py) compares 2–500 m in 1 m steps, 510–1,995 m in 15 m steps and 2,010–12,000 m in 15 m steps. The first range uses the local survey. The others bilinearly sample the [one arc-second n36w084 product](../data/rasters.json), assuming a common vertical reference for the comparison. The 15 m spacing oversamples the coarser source. Each reported range retains the highest angle with distance. Subtract distance squared over 12,742,000 m from the raw height difference before taking the angle. This includes Earth curvature and omits refraction. The [viewer](http://127.0.0.1:4178/world/courses/grsm/#valley) shows 90° at a time.
- Before modelling a vehicle surface, check road markings, actual edge width, every drainage crossing, tree cover, barriers, turns, restrictions and current viewpoints. The elevation and view estimates are independent of gameplay contact. Keep historic buildings outside the driving line.

## Repeat

From the root, use the [survey environment](../METHOD.md#rebuild-or-extend) and a fresh work directory. The standard-library verifier checks the committed tables without downloads.

```sh
D=geography/fieldwork/blue-ridge
python3 -B "$D/verify.py"
"$P" -B "$D/restore.py" "$WORK" --group near --only x24y395
"$P" -B "$D/restore.py" "$WORK" --group horizon --only USGS_1_n36w084
"$P" -B "$D/cove.py" "$WORK" "$WORK/valley"
for f in ground.csv skyline.csv road.geojson assembly.json
do
  cmp "$D/cove/$f" "$WORK/valley/$f" || exit 1
done
```
