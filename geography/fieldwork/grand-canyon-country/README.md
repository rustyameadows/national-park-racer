# Grand Canyon Country · Northern Arizona

[Four local decisions and the travel sequence](../../../docs/road-trips/research/trip/grand-canyon-country/brief.md) · [Playable courses and Explore](../../../web/gpu/parks/grand_canyon/README.md) · [Park and region index](study.json) · [All approaches in WGS84](maps/network.geojson) · [Local book](http://127.0.0.1:4178/world/trips/grand-canyon-country/)

| Park | Race study and aerial | Untimed geography | Evidence to read with it |
|---|---|---|---|
| Walnut Canyon National Monument | [Pines to the rim](maps/walnut-canyon.webp) · [GIS](maps/walnut-canyon.geojson) | Forest entrance, visitor turn, rim approaches | [2023 lot](imagery/walnut-2023.webp) · [patio](plates/wacavc1.webp) |
| Sunset Crater Volcano National Monument | [Lava Flow Trail](maps/sunset-crater.webp) · [GIS](maps/sunset-crater.geojson) | Southern Loop Road, Bonito and Cinder Hills | [Flow](imagery/bonito.webp) · [overlook](plates/np6.webp) |
| Wupatki National Monument | [Doney climb](maps/wupatki.webp) · [GIS](maps/wupatki.geojson) | The same road continues through forest land to open grassland | [Saddle](imagery/saddle-2023.webp) · [grasses](plates/np25.webp) |
| Grand Canyon National Park | [Grandview Point](maps/grand-canyon-south-rim.webp) · [GIS](maps/grand-canyon-south-rim.geojson) | South Rim, Desert View Drive and its public overlooks | [Grandview](imagery/grandview-2023.webp) · [view from the point](plates/np42.webp) · [Moran](imagery/moran-2023.webp) · [Desert View](imagery/tower-2023.webp) |

Study taken 27 December 2026. Race envelopes, circulation and camera suggestions are game design. A polygon, named point or visible tread gives no access permission. These records are for making a game. For visits use park information. No objectives, shortcuts or hidden item coordinates at ancestral places.

## Find the evidence

- [Transportation, GNIS and hydrography](data/vectors.json) holds the USGS requests and selections. [149 retained features](data/features.geojson) keep the original attributes and source key. [17 chains](data/assembly.json) keep the ordered agency IDs, gap and turn at every join. Negative IDs reverse a part. Inspect the [National Transportation Dataset](https://carto.nationalmap.gov/arcgis/rest/services/transportation/MapServer) for agency provenance. Identify a record by its response, layer and ID together. The two returning traces at Walnut Canyon and Wupatki cross themselves. The repaired stem and turning circle are distinct lines. The [Colorado polygons](data/features.geojson) supply the plan view of the water.
- [22 elevation sources](data/elevation.json) and [page register](terrain/grids.json) document USGS 3DEP. The four 1/3 arc-second rasters give regional relief at 16 m and the skyline at 32 m. Eighteen metre-resolution tiles give 3,374 corridor and landmark pages on a 2 m lattice. Adjacent 65 × 65 pages share a row or column. Elevations are metres NAVD88. See [USGS datums](https://www.usgs.gov/faqs/what-projection-horizontal-datum-vertical-datum-and-resolution-a-usgs-digital-elevation-model).
- [2025 aerials](imagery/register.json) include three registered four-band GeoTIFFs and 25 detail plates. [2021 and 2023 comparisons](imagery/comparisons.json) retain 13 windows at two earlier dates. USDA Farm Service Agency, National Agriculture Imagery Program via Microsoft Planetary Computer. [Source and use](https://www.fpacbc.usda.gov/geospatial-services/customer-services). The sheet pitch is the output spacing. Check the original flight date, ground sample distance and valid pixels before measuring. Treat a zero mask as unavailable. Use the photographs for canopy, rock and road interpretation. No aerial is a road texture.
- [24 ground references](data/photos.json) pair the NPS photograph with the credit, original, page, image hash, retained WebP and an intended use. Follow the [NPS rights notice](https://www.nps.gov/aboutus/disclaimer.htm). Only agency-credited selections are included. No NPS logo, partner art or endorsement. A photograph of the point can be several metres beyond a road camera.
- [Point-cloud samples](data/laser.json) preserve the USGS EPT identities and measured statistics in eight boxes. Counts include overlapping boxes. [Two-metre upper envelopes](data/obstruction.npz) measure returns above nearby ground. An upper return can be a rock, a vehicle or a roof. Treating all returns as solid deliberately overstates tree cover. Shared origins with the elevation survey make the class 2 comparison a registration test.
- [Duck on a Rock](data/outcrop.json) adds a ninth laser box with 681,820 returns near the pullout. [The section](data/outcrop.npz) keeps all 5,326 returns in a 16 m square. Add the millimetre offsets to the register origin. The bright clusters around 2,161.5 m and 2,164.25 m align with the two ledges visible in the [NPS reference](plates/np45.webp). The top echo group is about 92 m northeast of the turnout. The game interprets the recessed sides, the neck and the broken cap. These echoes include vegetation and weak returns.
- [Six profile readings](profiles/duck.json) record the left and right edges of the formation in the 1280 × 720 reference above. Measure from the top left. The cap and west shelf sit about 277 pixels apart. Scale this span using the two echo levels and compare [the two meshes](../../../web/gpu/parks/grand_canyon/limestone.py) from [South Rim camera 1](../../../web/gpu/parks/grand_canyon/cameras.json). Inspect the tilt of the juniper separately. This is a silhouette check from one bearing. The photo cannot determine the depth behind the beak or the shape on the far side.
- [13 alternatives](profiles/options.json) contain input intervals, both directions of separation, cross sections, distance and climb. The last two entries at the South Rim turn off the through road. [30 sightlines](profiles/sightlines.json) distinguish named targets from camera positions. Use [the three sweeps](profiles/reveal.json) for visibility through the final bends. Input angles are clockwise from grid north.

## The whole region on one grid

Open [Satellite](http://127.0.0.1:4178/world/trips/grand-canyon-country/?map=satellite#stops) or [Elevation](http://127.0.0.1:4178/world/trips/grand-canyon-country/?map=relief#stops). Both [layers](maps/trip.json) cover 120 km square at 30 m in NAD83 / UTM 12N. The southwest pixel corner is 372000 E, 3882000 N. Relative to the northwest corner, eastings increase to the right and northings decrease down the image. [trip_map.py](trip_map.py) keeps the two ground layers independent of the race and Explore geometry. Only those activities draw lines on these views.

The [Landsat 9 record](imagery/orbit.json) pairs path 37 rows 35 and 36 from June 27, 2025, 24 seconds apart. The southern row replaces fill at the edge of the northern scene. The plate uses red, green and blue with one tone curve per channel over the entire region. USGS relief stands in for 137 of the 16 million pixels. See the [reflectance scale and offset](https://www.usgs.gov/landsat-missions/landsat-collection-2-level-2-science-products) and [quality flags](https://www.usgs.gov/landsat-missions/landsat-collection-2-quality-assessment-bands). Landsat and 3DEP data courtesy of the U.S. Geological Survey. The image services are listed with the requests and checksums.

[The three four-band rasters](imagery/cover.json) add near infrared. They extend to every corner of the 16 m terrain grids, including the north wall beyond the itinerary image. [cover.py](cover.py) retains 3,384,332 observations and masks 129 for quality or saturation. The [game palette](../../../web/gpu/parks/grand_canyon/habitat.py) uses the closest valid observation at those cells. Compare NDVI and brightness to the overlapping 8 m USDA aerials near the roads. This is an interpretation of vegetation density, exposed soil and volcanic rock. The same road lighting, sampling and terrain heights apply across the transition.

To repeat only this step, use the field environment below, an empty external cache and the following commands in this directory.

```sh
python restore.py "$cache" --group satellite
python restore.py "$cache" --only n36w112 n36w113 n37w112 n37w113
python cover.py "$cache"
python trip_map.py "$cache"
```

## Rebuild a line

Use [paths.py](paths.py) for the signed chains, frame and bounds. `walnut`, `loop` and `rim` are metre frames in NAD83 / UTM 12N (EPSG:26912). Local x points east, z south. The stored heights use sixteenths of a metre above 2,100 m. [heights.py](heights.py) decodes the row deltas and falls back to the wider surface only outside fine coverage. [The fit](data/centres.npz) stores **absolute** eastings and northings in millimetres. [plan.py](plan.py) uses metres along those fitted lines. Game scale is applied later. The original SUCR chart has its own frame and remains the source of its race.

1. [Cut the corridor](data/sections.json) every two metres across the 13 driving traces. Read 65 samples from left to right, including red, green, blue, infrared, source sheet and height. Retain the public centre even where the tarmac is elsewhere.
2. [Match](alignment.py) flat ground and aerial pavement together. A continuous path through the cross sections discourages switching to the shoulder. Every fifth station contributes no local score. On those held-out stations, the 90th percentile of the slope score falls from 0.194 to 0.056 on the Walnut approach, 0.075 to 0.038 on Loop Road and 0.075 to 0.056 on Desert View Drive. These are internal checks on the same acquisitions. The largest offset on Loop Road reaches 23 m near a coarse forest-road chord.
3. [Inspect the turns](controls.py) against separate flight years, join the stem, keep closures simple and retain both sides of ambiguities. The [fit statistics](data/fit.json) describe the automated pass. Final geometry is measured again in the option records. For the Desert View parking area use a single access stem and return aisle in the game. Both inventory directions remain here. The Grandview timer rounds a sharp junction. Its line is virtual and must never generate a second road.
4. Compare 1.15 m and 3.4 m cameras over the same samples. For the final sweep each frame covers a 72° fan with rays every 2°. The near occluder is the highest angle within 1.5 km, the distant reference the highest between 6.5 and 25 km. The mean positive gap is capped per ray at 18°. At 7,916 m the 3.4 m eye has 7.40° of bare-earth opening and 0.55° using the solid envelope. Just 71% of the close samples have an envelope there. Do not claim this measures the finished view. Check foreground trees, guard and the last frame in Metal.

[The book layers](maps/layers.json) record the edges, resolution and input sheets of the three regional images, five route mosaics and three shaded USGS terrain layers. [layers.py](layers.py) places the Valley and Doney pictures over the coarser North photograph. The same method covers the northern grasslands, the descent, Moran and Lipan. The joining edges follow the survey grid. The full Loop Road page uses those pictures in both directions.

## Replay

Use Python 3.14 with [the pinned environment](requirements.txt), `cwebp` and `rsvg-convert`. From this directory the repository is sufficient for `python verify.py --replay`. For the full restore use a separate empty cache with at least 10 GB free. Sources can change upstream. Stop at a changed SHA-256 and review the new acquisition separately. To inspect just one record use e.g. `python restore.py "$cache" --group photos --only np42`.

```sh
set -e
cache="$(mktemp -d)"
python restore.py "$cache"
python inventory.py "$cache"
python capture.py "$cache"
python aerials.py "$cache" --workers 3
python orthos.py "$cache"
python history_views.py "$cache"
python transects.py "$cache"
python alignment.py
python returns.py "$cache/clouds"
python crowns.py "$cache/clouds"
python outcrop.py "$cache/clouds"
python plates.py "$cache"
python sightlines.py
python assess.py
python layers.py
python cover.py "$cache"
python trip_map.py "$cache"
python charts.py
python verify.py --replay --cache "$cache"
```

The checked-in photo register is the reviewed credit record. `plates.py --index` is for a new review with separate NPS metadata downloads, outside this restore. Charts depend on local font rendering. Verify grid and profile values independently of typography. [restore.py](restore.py) only accepts the registered hosts and hashes. The 806 raw inputs total 6,008,589,902 bytes. The cache and render proofs stay outside source control.
