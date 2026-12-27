# Big Bend National Park · Far West Texas

[Park archive](../README.md) · [Itinerary](../../../docs/road-trips/research/trip/far-west-texas/brief.md) · [Explore](../../../docs/road-trips/research/area/big-bend/brief.md) · [Local book](http://127.0.0.1:4178/world/trips/far-west-texas/) · [Study index](study.json) · [Game build and measured transfer](../../../web/gpu/parks/big_bend/README.md)

One park, four local races and an untimed road network. Select a map for the race, surrounding paths, original inventory and elevation trace. All distances below are **horizontal metres along the fitted line**. Race length after bank, grade, resampling and game scale belongs to the game catalogue. The 27 December 2026 observations describe an adaptation for play. For an actual visit consult [Big Bend conditions](https://www.nps.gov/bibe/planyourvisit/conditions.htm).

| Stop | Recommendation | Original station limits | Fitted limits | Alternate decisions |
|---|---|---|---|---|
| [Boquillas Canyon](maps/boquillas-canyon.webp) · [brief](../../../docs/road-trips/research/boquillas-canyon/brief.md) | 5,500 m east to the trailhead | 191.92–5,701.52 | 200–5,700 | Overlook sprint or the longer tunnel approach |
| [Chisos Basin](maps/chisos-basin.webp) · [brief](../../../docs/road-trips/research/chisos-basin/brief.md) | 6,280 m over Panther Pass | 3,332.50–9,640.70 | 3,330–9,610 | Lower climb or lodge descent |
| [Ross Maxwell](maps/ross-maxwell.webp) · [brief](../../../docs/road-trips/research/ross-maxwell/brief.md) | 7,820 m across the crest and down to Burro Mesa | 11,427.42–19,256.17 | 11,420–19,240 | Mule Ears to Tuff Canyon or the mesa spur |
| [Santa Elena](maps/santa-elena-canyon.webp) · [brief](../../../docs/road-trips/research/santa-elena-canyon/brief.md) | 7,950 m across the wash to the western cut | 4,968.71–12,924.29 | 4,970–12,920 | Castolon bends or Maverick gravel |

[Regional aerial](maps/aerial.webp) · [Shaded relief](maps/relief.webp) · [Registration](maps/layers.json)

The book overlays the four timed lines and the untimed Canyon to canyon guide on these two north-up sheets. The [overview register](imagery/overview.json) adds 73 NAIP windows sampled at eight metres across the 73.728 × 32.768 km chart. The more detailed corridor observations take precedence. The regional sheet uses 16 m pixels. Gray shows the USGS surface where the imagery ends. The [builder](regional_maps.py) also exports four 8 m windows for studies extending beyond the main course photos. The detailed [Boquillas](maps/edge-boquillas.webp) and [Santa Elena](maps/edge-santa.webp) river sheets use the same relief only where photography ends. Their pixel grids match the uncropped observations. The archive keeps the unfilled images and coverage counts. The [16 m greenness grid](maps/greenness.tif) uses the measured red and near-infrared bands of the full survey to tint the game's paper atlas. It is a relative index, independent of the fine ground cover, collision and plant placement in the 3D scene. Each byte except 255 represents an index of (byte − 127) / 127. The missing cells have value 255.

## Measurements and interpretation

Use NAD83 / UTM zone 13N, EPSG 26913, in metres. X = E − 668000. Z = 3236000 − N. Y = ground metres − 800. Geographic features keep longitude first in EPSG 4326. Export uses 1.62 game units per metre once. [Paths](paths.py) records both ends and directions. Negative IDs reverse digitization only. The map and heading use grid north. A game road does not grant access.

* **Inventory.** [Eight public requests](data/vectors.json) retain 121 [selected features](data/features.geojson) with original identifiers and metadata. [Assembly](data/assembly.json) records angles and gaps in the original 42 paths. Most roads are NPS December 2021. Check the short Census tunnel 36288947 between NPS edges 36278087 and 36288946. For Old Maverick the 0.0677 m discrepancy at the northern stub shares direction and road. The next 88.68° turn is the paved junction. The footpaths use the March 2026 trail layer, with individual edit dates. Lost Mine and Mule Ears have self-intersections in their source traces. Retain the source and limit interpretation of the smoothed study. The inventory lacks a Santa Elena trail trace here. Avoid inventing an approach across the creek.
* **Ground.** [Elevation sources](data/elevation.json) contain 16 one-metre USGS 3DEP tiles and two seamless one-third arc-second tiles, with four GLO-30 tiles for the outer region. [Grid metadata](terrain/grids.json) includes bounds, height differences, hashes and masks. The pixel centre is the sample. Two-metre local pages derive from the TX_WestTexas_2018_D19 ground using bilinear interpolation. Decode the row-differenced corridor samples with signed 16-bit cumulative sum. −32768 is missing. Other values encode (H − 800) × 16. The regional sheet is 73.728 × 32.768 km at 16 m. The 131.072 × 90.112 km horizon uses 32 m posts. Seamless USGS ground is used wherever valid including the buffer beyond the river. Detailed US coverage ends near the river. The outermost views fill missing posts from a Copernicus surface. USGS NAVD88 and EGM2008 are distinct height references. The outer join tapers a correction of at most 5 m over 128 m, outside the travel survey. The edge comparison is in the skyline register. No conversion of the two vertical datums is asserted.
* **Aerials.** [October 13–14, 2024 NAIP](imagery/register.json) includes 43 UTM source items, 215 signed-off window checksums and 35 mosaics. Each window keeps four colour bands, its valid mask, projection, resampling and separate response and pixel hashes. Choose the first valid item in sorted ID order and the smallest requested pitch at overlap across mosaics. Black edge strips beyond the footprint are missing data. [17 true-colour sheets](imagery/) are uncropped WebP encodings of individual windows assembled at the listed pitch. The four-band cover sheet averages to eight metres. Near infrared helps separate vegetation and open ground, without identifying individual species. [USDA FSA](https://www.fpacbc.usda.gov/geospatial-services/customer-services) acquired the public aerial photography. The [cloud collection](https://planetarycomputer.microsoft.com/api/stac/v1/collections/naip) uses a generic proprietary label. Preserve USDA attribution and the exact source records. Redistribute the study derivatives only. The host's service and catalogue are separate from USDA photography.
* **Fit.** [82,940 sections](data/sections.json) span ±24 m at one-metre spacing and roughly two metres along 21 axes. Every sampled section has all four aerial bands and laser-derived ground. [The numeric samples](data/sections.npz) preserve route order, imagery index and heights. Decode the cumulative signed 16-bit height differences at 1/16 m above datum zero. The optical window IDs are one-based. The [fit](alignment.py) compares cross slope and roughness with colour and infrared contrast, penalizes lateral jumps and omits every fifth station from the observation cost. [Results](data/fit.json) report held-out samples separately. Adjacent samples remain correlated. [Centre lines](data/centres.npz) are millimetre coordinates for deterministic export, not millimetre accuracy. Some side roads have weak optical contrast. Check before editing. The largest main race displacement is 15.338 m at Boquillas. Read both directions in [the profiles](profiles/options.json). Comparisons sample one metre along each line against a 0.3 m target spacing, up to 0.15 m above the continuous nearest distance.
* **Structures.** [Laser controls](data/laser.json) include six acquisition boxes, point classes, exact EPT nodes, and measured sections. GPS timestamps in the 2018 project identify 3 April 2019 for these returns. The 5,666 class-17 returns at the western bridge locate a 41.5 m deck. Fit the centre 5.6 m to a quadratic and withhold every seventh original point index. Among 480 held-out returns the 95th absolute residual is 0.149 m. The tunnel's two low groups end near stations 29,822.9 and 29,914.8. The interior grade between them is an estimate. The overlying rock reaches approximately 646 m, nearly 28 m higher. [Plan](plan.py) preserves the separate ground and wheel estimates.
* **What the camera can see.** [26 bearings](profiles/sightlines.json) compare 1.15 m and 2.5 m eyes in a flat projected frame with no vegetation, curvature, structures or refraction. Positive angular margin means a clear ray to that named point only. At Sotol Vista the mouth is 23.509 km away on 255.86°. The floor falls below the foreground. The stepped skyline above it is the real cue. [Sotol fan](profiles/sotol.json) samples every 0.05° from 248° to 267°. Each row begins with bearing, followed by maximum elevation angle and distance for low then chase eye, repeated for near ground, intervening ridges, wall and background. See [assess.py](assess.py) for ranges. At the sampled riverbank direct light due west drops behind terrain near 28.4° elevation. Treat a warm upper rim and a shaded bank as the dusk reference. The panorama and telephoto have different bearings. [20 ground views and individual rights](data/photos.json) keep those comparisons honest.

## Repeat the checks

Python 3.14, [pinned packages](requirements.txt), cwebp, ImageMagick and librsvg were used on the Mac. The fast integrity check only needs the Python standard library and the repository. Bake the game from the checked-in grids and centres. The full working cache is optional and should stay outside Git.

```sh
study=geography/fieldwork/big-bend
python3 -B "$study/verify.py"
python3 -B docs/road-trips/scout.py "Panther Pass"
python3 -B geography/fieldwork/index/lookup.py --source 36278241
work="$(mktemp -d)"
python3 -m venv "$work/env"
. "$work/env/bin/activate"
python -m pip install -r "$study/requirements.txt"
python -B "$study/verify.py" --replay
python -B "$study/restore.py" "$work/sample" --only Tr34 kit boquilRim/0
```

For a raw replay select a new cache, then use a scratch copy of this directory. A changed remote response fails closed. The path, compact observations and measured placement remain available offline. The first cold sample reproduced a tunnel record, a photograph and a four-band aerial window. The original study cache passed all 405 input checks. The regional map adds 73 checked downloads for 478 inputs in total. Use `--group overview` and `--group catalogue` to restore just these windows with their source catalogue. The checked-in game and the book both work offline.

```sh
cache="$work/source"
python -B "$study/restore.py" "$cache"
python -B "$study/capture.py" "$cache"
python -B "$study/aerials.py" "$cache"
python -B "$study/orthos.py" "$cache"
python -B "$study/regional_maps.py" "$cache"
python -B "$study/transects.py" "$cache"
python -B "$study/alignment.py"
python -B "$study/returns.py" "$cache/clouds"
python -B "$study/structures.py" "$cache/clouds"
python -B "$study/assess.py"
python -B "$study/charts.py"
python -B "$study/plates.py" "$cache"
python -B "$study/verify.py" --cache "$cache" --replay
```

**Credits.** [The National Map](https://www.usgs.gov/programs/national-geospatial-program/national-map) • NPS, Census and USGS roads and trails, GNIS, NHD, 3DEP, public laser returns. [USDA NAIP](https://www.usgs.gov/centers/eros/science/usgs-eros-archive-aerial-photography-national-agriculture-imagery-program-naip) via Microsoft Planetary Computer. [GLO-30](https://registry.opendata.aws/copernicus-dem/) • produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved. These organizations do not endorse the game.

The [plate register](data/photos.json) preserves credit, source link, date, rights and modification per file. Only agency-credited photographs with no copyright notice on the published credit are included under the [NPS credit rule](https://www.nps.gov/media/photo/gallery-item.htm?gid=0C8FAE0E-155D-451F-67F87A066EDC7D46&id=0d25acf9-155d-451f-6764-dab704bb5232). A separate sunset image on the park's Sotol page credits an individual only and remains a link. [Kit Mountain](https://commons.wikimedia.org/wiki/File:Kit_Mountain.jpg) by lns1122 and [Big Bend NP Panoramic](https://commons.wikimedia.org/wiki/File:Big_Bend_NP_Panoramic.jpg) by Jonathan Cutrer use [CC BY 2.0](https://creativecommons.org/licenses/by/2.0/). WebP conversions retain framing, normalize camera orientation and cap width at 3840 px.
