# Peaks of Otter · Abbott Lake

Blue Ridge Run 2 · Virginia · [BLRI evidence and station conventions](README.md) · [local line choices](../options.json)

**Choose the lake.** The western field gives space to read the lodge across the water. A lap then puts the island against Sharp Top, turns back on itself at the plaza and narrows into woods on the far shore. The second visit to the same turn should reward a better exit. The Parkway alternative offers real road width and a longer downhill finish. Choose that line if a widened lake route would erase the island view, swallow either footbridge or put the edge of the course in the water.

## Two local races

These are design tests on real traces. The lap is based on a pedestrian trail. All kart width, race surfaces, barriers and timing are fictional.

| Decision | Abbott Lake · `lake` | Fallingwater descent · `descent` |
| --- | --- | --- |
| Source span | LAK clockwise from s1250, 1,503.80 m around before edits | PKY southbound s5560–9600, 4,040 m before edits |
| Grid and first input | s1210–1250 in the west field, facing about 043°. Carry speed toward the boardwalk, ease right at the farm junction, leave the spur alone. | s5520–5560, about 150°, clear of the Fallingwater exit at s5473. Set up for the right sweep toward Flat Top parking at s5922–5965. |
| Skill test | Brake before s160. Heading changes from about 131° to 259° by s192, then turns back through s232–264. Finish rotating before the arched crossing. | Read the climb from the Flat Top lot toward the high shoulder near s7600–8300. Carry speed over the crest, then manage the prolonged drop past s8447 to the lodge. |
| Passing and recovery | Try the open west side and the approach before the dam. Close passing before either bridge. Reset to dry pavement before a crossing, never onto the opposite shore. | Test passing on the uphill where the road opens. Protect every turnout and the lodge entrance. Use the previous visible road segment for recovery. |
| Finish and view | Reopen the view after the western stream. Finish back at s1250 with about 140 m before the boardwalk study window. | Finish alongside the lake, about 303 m before the first visitor area access. Reserve the road ahead for slowing. |
| Cost and reuse | Distinct silhouette and surface changes at short intervals. Requires two bridge inserts, a believable boardwalk and an authored kart ribbon. Shares most of the Explore shoreline. | Lower contact risk and more passing space. Longer wooded stretches repeat Skyline’s road setting. Reuses the approach to the lodge. |

[The NPS trail map](https://www.nps.gov/blri/planyourvisit/images/color-PEAKS-OF-OTTER-2014_1.gif) shows Fallingwater and Flat Top on different sides of the Parkway. The cascade itself is a side trip. The waterfall should never appear at the roadside just because it names the stage. USGS 32/36529323–24 and 32/3498658 are unnamed roads. Their parking interpretations follow the map and the neighboring trailheads, 37/2668786 and 37/2668754. See [access ties](access.csv). The road sample drops from about 775 m to 766 m, climbs onto a shoulder around 829 m, then returns to roughly 765 m. Keep the uphill in the alternate.

### Why the raw climb is unreliable

The [31 alignment checks](pky-checks.csv) compare the mapped line to flatter ground and a separate pavement-color clue in the PKY-mid and PKY-high aerials. At s6925 the 20 m ground grade on the line is +30.8%. A gentler strip 10 m to the right gives +5.1%. The aerial clue falls 10.5 m right. Near s7880 the map samples a dip about 3.4 m below a similar strip. At s8113 both tests point 9 m right and roughly 829 m high. Keep the raw 832.19 m sample as a warning. At s6780 the tests disagree by 7 m. A uniform translation would be unreliable.

To repeat the diagnostic, sample ground every metre along PKY and every 0.5 m across ±35 m, with right defined by the tangent between s−5 and s+5. Minimize mean absolute lateral slope over 13 lateral and 9 longitudinal samples, adding 0.001 per metre of offset as a proximity preference. Measure grade at that fixed offset over s±10. On the two autumn aerials, sample RGB bilinearly and seek the maximum mean of blue + green − 2 × red over 11 lateral and 15 longitudinal samples within ±19 m. This separates some cool road tones from leaves. Nonpositive scores are weak. The table marks positive candidates within 2 m of the terrain estimate as coincident. Canopy and terrain shadow can still mimic pavement. The three earliest sections have terrain data only. Measure actual edges before changing the line.

## Resolve the loop before shaping it

The [NPS trail description](https://www.nps.gov/blri/planyourvisit/peaks-otter-trails.htm) rounds the walk to a mile. The National Map uses `Abott Lake Trail`. Four pieces of that exact spelling total 1,503.513 m. Their apparent 0.288 m opening is a real edge labeled **Johnson Farm Loop Trail**. Append 37/2668277 in reverse to return exactly to the starting node. The neighboring farm feature 2668278 parallels the first 7.14 m of Abbott between the same nodes. Counting it as another leg would double back. [The assembly](../data/assembly.json) records the order.

The [2014 NPS landscape inventory](https://irma.nps.gov/DataStore/FileSource/Get/2290028?filename=BLRI_Peaks-of-Otter-Lodge_CLIParkReport_main.pdf#page=6) (P5, printed pp 4, 41–46) supplies the following material sequence. Locations combine that historic plan, the AP aerial window and the near DEM. [Dimensions](dimensions.csv) retain the original feet and inches for both bridges, the path and the culvert. The windows below are for inspection.

| LAK source station | Evidence | What must survive |
| --- | --- | --- |
| s0–160 | Northeast asphalt about 1.83 m wide. Restaurant roof projects to s86, about 21 m outside the path. | Keep the cross-gable separate from the long sleeping wings. The underpass is a side path. |
| s181–404 | Three linked lodging buildings outside the water edge. Plaza near s232. P5 bridge 1 has bowed rails, length 6.25 m and width 2.06 m. | The plan puts the bridge near s273.5. Ground dips around s285 from 760.4 m toward 759.6 m. Survey s264–310 for a separate arched deck. Do not drive down into the spring. |
| s540–665 | Flat Top spur comes within 0.09 m at s539.74. Pale gravel continues across the earthen dam. The cabin stands uphill beyond the spur. | Preserve lake on the right, outflow side on the left, and a continuous crest. Keep the cabin, stairs and spillway outside the drive. |
| s680–1120 | Campground branch at s679.67. Gravel gives way to packed earth, occasional mulch and edging in woods. | Keep low shoreline contact separate from the water plane. Ground at s720 approaches the 759.5 m water sample. A raw centerline drape risks a submerged wheel. At s1051–1074 the ground grade reaches about 18 percent. Check the bank separately before descent to the bridge. |
| s1120–1194 | P5 bridge 2 is a level plank crossing about 7.19 m long, 1.52 m wide, with 0.99 m rails. The plan estimate is s1148. The DEM has two distinct lows near s1137 and s1176. | Retain the entire search window until the creek, path and deck can be separated. Do not place two bridges from two low samples. |
| s1194–1504 | West pea gravel about 1.52 m wide, then a 1.83 m boardwalk with a projecting lookout, sections of 1.07 m rail and a return to asphalt. | Keep the viewing bay as a side pause. Preserve the marsh edge and rail rhythm. Widen toward land in a game test. |

## A repeatable view check

Use the [photo register](photos.csv), [sightlines](sightlines.csv) and [plan fit](plan-fit.csv). These are proposed eye tests. The HAER bearings describe the original views, without a surveyed lens or camera position.

- **West opening.** From s1250 look 071° across the lake. [H42](https://tile.loc.gov/storage-services/service/pnp/habshaer/nc/nc0400/nc0478/photos/345742pr.jpg) places the restaurant on the left and the long, low roofline on the right. A nearer shoulder at about 1.4 km screens the geographic Flat Top high cell. Preserve the rounded skyline.
- **Summit reveal.** From s15 face 178°. [H43](https://tile.loc.gov/storage-services/service/pnp/habshaer/nc/nc0400/nc0478/photos/345743pr.jpg) has the island left of the summit and a broken reflection. The measured bearings are 171.2° and 178.1°. At s75 the island has moved right of the summit. If the order is wrong, check the camera station before moving the island.
- **Reverse.** [PA, Gary Johnson via FHWA and NARA](https://commons.wikimedia.org/wiki/File:Blue_Ridge_Parkway_-_Peaks_of_Otter_-_NARA_-_7717423.jpg) looks back from Sharp Top. Compare the lake, island and tree breaks with a northward virtual view near 37/2668060. For the Parkway alternate, compare that same arrangement from the lodge entry. At PKY s9392 the road points 194° on the grid. The water bears 172°, about 22° left of travel, and Sharp Top 177.6°. By s9600 the water bears 126.7°, about 84° left of travel. Test the reveal before the finish. Trees remain untested.

**Registration limits.** Extract P5 figure 195 at its native 657 × 1000 pixels (PDF p 6, north left). Fit the six rows marked `fit` to AP pixel centers by least squares with `u = a·col − b·row + c` and `v = b·col + a·row + d`. AP converts to `E = 623100 + 0.6(u + 0.5)` and `N = 4145600 − 0.6(v + 0.5)`. The six fitted landmarks have 4.78 m RMS residual. Four held out have 11.56 m RMS, worst 14.47 m at the island. Use the aerial for its outline. The historic plan is suitable for relationships and search areas. Detail placement needs closer evidence.

## Explore as a separate visit

**First visit.** Enter from PKY s9394 toward the restaurant on 32/36530551, initially east. Stop in the lodge arrival area and remember that arrival. Switch to a walk or photo view at the north shore. Find the island alignment, then the plaza and first bridge. Follow the water back to the restaurant. Keep the near-shore loop audible through the change from gravel to tread, quiet water and a short hollow plank sound. These sound and discovery cues are proposals.

**Wider visit.** From the lake junction, the farm path 37/2668384 crosses PKY at s9438.13 in plan. P5 describes a stone-faced culvert below the road. Preserve two levels. Compare [H46](https://tile.loc.gov/storage-services/service/pnp/habshaer/nc/nc0400/nc0478/photos/345746pr.jpg) with the farmhouse clearing. Return through the same culvert. A separate southern branch can reach the picnic and campground setting on foot. [Sharp Top](https://www.nps.gov/places/sharp-top.htm) offers the reverse panorama by a steep trail. The shuttle road is reserved for the shuttle. Omit it from driving and walking options.

[The park](https://www.nps.gov/blri/planyourvisit/peaks-of-otter-mp-85-6.htm) interprets the relocated cabin as Polly Wood’s Ordinary. P5 and H45 record a more complicated identification. Retain the interpretive phrasing. [Big Spring and the creek valley](https://www.nps.gov/places/peaks-of-otter-picnic-area.htm) have a much longer history of human use. Keep discoveries on public paths, avoid artifact hunting or invented dialogue and seek guidance for community stories. Seasonal services and weather closures change. These references do not document present opening.
