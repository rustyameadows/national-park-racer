# Pacific Passage · Washington

[Trip 05](../../../docs/road-trips/research/trip/pacific-passage/brief.md) · [Survey register](study.json) · [Photo credits](plates/README.md) · [Game exporter](../../../web/gpu/parks/pacific_passage/README.md)

The race lines stay local. The first two are one-way stages. The third runs three laps through the reserve. The ferry follows its own line across Admiralty Inlet. Olympic keeps the existing Hall of Mosses course and Explore area. Each row opens a map with an elevation profile, two alternatives, and a close comparison with an aerial photograph.

| Park and stop | Map | Detail from the air | Ground reference |
| --- | --- | --- | --- |
| Ross Lake National Recreation Area · [Diablo Lake](../../../docs/road-trips/research/diablo-lake/brief.md) | [7.14 km stage](maps/diablo-lake.webp) | [Dam](imagery/dia-dam.webp) · [Arm](imagery/dia-arm.webp) · [turnout](imagery/dia-rim.webp) | [Overlook](plates/evd10.webp) · [crest plan](plates/loc332plan.webp) |
| Deception Pass State Park · [Deception Pass](../../../docs/road-trips/research/deception-pass/brief.md) | [6.37 km stage](maps/deception-pass.webp) | [Both bridges](imagery/pas-bridges.webp) · [lake](imagery/pas-lake.webp) | [Approach](plates/arch460-1.webp) · [North Beach](plates/evp8.webp) |
| Ebey’s Landing National Historical Reserve · [Ebey’s Landing](../../../docs/road-trips/research/ebeys-landing/brief.md) | [6.89 km circuit](maps/ebeys-landing.webp) | [Farm buildings](imagery/pra-barns.webp) · [landing](imagery/pra-landing.webp) | [Bluff](plates/eve3.webp) · [light station](plates/evt8.webp) |
| Coupeville to Port Townsend · [interlude](../../../web/gpu/parks/pacific_passage/crossing.py) | [Two ferry records](data/assembly.json) | [Keystone Harbor](imagery/pra-ferry.webp) · [west slip](imagery/sea-dock.webp) | [Landing](plates/evt14.webp) |
| Olympic National Park · [Hoh Rain Forest](../../../docs/road-trips/research/olympic/brief.md) | [983 m circuit](maps/olympic.webp) | [Taft Creek](imagery/hoh-mosses.webp) | [Nurse log](plates/evh3.webp) · [moss canopy](plates/evh4.webp) |

## From a source ID to a camera

1. Find the stop and route in [the profiles](profiles/options.json). Distances are metres along the line. For an Ebey lap, distance zero in the road study precedes the race grid by 320 m. Use [plan.py](plan.py) for direction, timing limits and grid. A choice under alternatives is a study, never an extra menu launch.
2. Follow its signed IDs in [the assembly](data/assembly.json). A negative ID walks a segment in reverse. Resolve the absolute number in [features.geojson](data/features.geojson) and the source field in [vectors.json](data/vectors.json). The 61 chains use 157 road, path and crossing records. The 0.794 m maximum join gap is recorded. Rosario’s source path doubles back on itself. Only its fitted path has the local overlap removed. [Water and named places](data/context.geojson) are a separate layer with their own IDs.
3. Compare the inventory, fitted and alternate lines in each stop’s GeoJSON or inspect [the whole network](maps/network.geojson). [Cross sections](data/sides.json) sample 53 positions across 18 roads every two metres. Red, green, blue, near infrared and cross-slope help distinguish pavement, shadow, road cuts and canopy. Every fifth section is held out. [Fit](data/fit.json) records both directions of displacement, plus each junction adjustment. Coordinate storage in millimetres does not confer millimetre accuracy.
4. Test the result against [WSDOT road records](data/controls.json) reserved for comparison. At the 90th percentile the distance to the comparison line changes from 3.56 to 2.50 m at Diablo, 3.79 to 3.42 m at Deception Pass and 3.54 to 2.61 m at Ebey. The worst differences after fitting are still 6.05, 8.16 and 8.70 m. The two sources can share errors. State geometry is excluded from distribution.
5. Look at [the 21 camera stations](profiles/sightlines.json) and [seven moving sightlines](profiles/reveal.json). Coordinates describe the proposed views. A linked photo is a reference for the subject. Its photographer may have stood somewhere else. Positive bare-earth clearance can still put a camera in a tree. At Deception Pass 75 of 90 samples clear the ground, while the conservative near-field canopy test blocks all 90. Check beneath the canopy and from the water in the game before choosing a view.

## Coordinates and relief

NAD83 / UTM zone 10N (EPSG:26910). Input elevations are metres on NAVD88. In the renderer X increases east, Z increases south, and Y is height above the local datum. [Origins](paths.py) give the survey frames. The Diablo export subtracts **640 m** instead of the survey’s **400 m** so high peaks fit the signed local height storage. The other Washington exports share their survey datum. Olympic’s [existing game geometry](../../tour/routes/OLYM.json) uses its own frame.

The [USGS source list](data/elevation.json) fixes the editions for the 16 m landscape, the 32 m skyline and the 2 m corridor posts. A 2 m sample interval does not sharpen a coarser original. The older Puget Sound rasters and newer metre tiles overlap. The per-area registers record priority, unobserved cells and overlap statistics. Original voids remain distinct from measured water. Only use a fallback after checking the site. Scope belongs to the [Diablo](terrain/dia.json), [Deception](terrain/pas.json), [Ebey](terrain/pra.json), [Hoh](terrain/hoh.json) and [crossing](terrain/sea.json) windows.

The [2023 USDA NAIP register](imagery/register.json) records the original item, date, band order, pixel window and checksum for every exposure. Of 33 sheets, 32 have complete coverage. The wider Deception Pass reconnaissance sheet contains 494,496 unobserved cells. Treat these as unknown. Use [the native sheet over the spans](imagery/pas-bridges.webp) for the crossing. The archive retains the four-band landscape windows, true-colour reference sheets and original band samples at each cross section.

## Where a height field fails

[Six lidar cuts](data/laser.json) supply labelled ground and bridge returns where available. [Four additional Puget Sound cuts](data/legacy.json) use the [PSLC survey](https://www.fisheries.noaa.gov/inport/item/50139/full-list). Its older files lack a coordinate header. Keep those mixed returns separate from classified bridge points. For each span [the fit](data/spans.json) records its source, limits, samples and reserved check points. The 95th-percentile height errors on the reserved points are 6.9 cm at Thunder Arm, 11.2 cm at Canoe Pass, 8.3 cm at Deception Pass, 5.8 cm at Horsetail Creek and 12.8 cm at Diablo Dam. Near the end of the long span the game uses a continuation of the measured curve. Rail shape, widths, rock clearance, road banking and the water finish are authored.

See the Library of Congress records for [Diablo Dam](https://www.loc.gov/item/wa0332/), [Canoe Pass Bridge](https://www.loc.gov/item/wa0460/) and [Deception Pass Bridge](https://www.loc.gov/item/wa0458/). Keep the plan and photographs beside the measurements. The bridge arches, dam, lighthouse, buildings and ferry were built for the game. The photos are individually credited study references. Their terms travel with them. USGS and USDA inputs retain agency, survey, year and source IDs. No agency endorsement is implied.

## Reproduction

Use Python 3.14 with [these packages](requirements.txt), WebP tools and librsvg. Run from the repository root. The first check reads the committed material offline. The second also measures every path and regenerates the profiles, views and map geometry in a temporary folder.

```sh
p=geography/fieldwork/pacific-passage
python3 -B "$p/verify.py"
python3 -B "$p/verify.py" --replay
```

To examine an original, use a separate directory. A changed remote file stops restoration so that it cannot silently replace the study.

```sh
cache=$(mktemp -d)
python3 -B "$p/restore.py" "$cache" --only dia31 dia21 arch332-5
```

For a full rebuild, omit the selection. Use a clean checkout because capture writes study files. The full raw cache is disposable once the checks pass. Keep the registers and measured extracts with the game.

```sh
python3 -B "$p/restore.py" "$cache"
python3 -B "$p/restore.py" "$cache" --check
for step in inventory capture aerials orthos laser history plates transects
do
  python3 -B "$p/$step.py" "$cache" || exit 1
done
python3 -B "$p/bridges.py"
python3 -B "$p/alignment.py"
python3 -B "$p/controls.py" "$cache"
for step in sightlines assess charts
do
  python3 -B "$p/$step.py" || exit 1
done
python3 -B "$p/verify.py" --replay
```
