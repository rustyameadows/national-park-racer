# The Grand Staircase · Utah

[Park archive](../README.md) · [Trip brief](../../../docs/road-trips/research/trip/grand-staircase/brief.md) · [Source register](study.json) · [Photographs and rights](plates/README.md)

Four local races across three protected areas. Bryce Canyon has its own survey. The next three visits share the same roads, so a player who wants to keep going after the finish can take the long way in Explore. No travel time counts towards the next race.

| Place | Race and alternatives | Explore | Field evidence |
|---|---|---|---|
| [Bryce Canyon National Park](../../../docs/road-trips/research/bryce-canyon/brief.md) · National Park Service | [Navajo Loop](maps/bryce-canyon.webp) · [two rim roads](maps/bryce-canyon-options.webp) | AMPH · Rim Trail, Queen’s Garden, Peekaboo and Fairyland Point | [Sunset](imagery/bry-sunset.webp) · [Thor’s Hammer](plates/bry285.webp) |
| [Grand Staircase–Escalante National Monument](../../../docs/road-trips/research/hogback/brief.md) · US Bureau of Land Management, with a Utah highway approach | [The Hogback](maps/hogback.webp) · [descent and Boulder bends](maps/hogback-options.webp) | HOGB · Escalante River, Calf Creek, both waterfalls and Boulder | [Crest](imagery/ctr-hogback.webp) · [highway scale](plates/hog197.webp) |
| [Grand Staircase–Escalante National Monument](../../../docs/road-trips/research/long-canyon/brief.md) · BLM and the Burr Trail road corridor | [Long Canyon](maps/long-canyon.webp) · [three other lines](maps/long-canyon-options.webp) | LCYN · Deer Creek, Singing Canyon, the high bench and a fictional tent | [Bend](imagery/ctr-bend.webp) · [Wingate wall](plates/lng360.webp) |
| [Capitol Reef National Park](../../../docs/road-trips/research/burr-trail-switchbacks/brief.md) · NPS, Waterpocket District | [Burr Trail Switchbacks](maps/burr-trail-switchbacks.webp) · [climb and Strike Valley](maps/burr-trail-switchbacks-options.webp) | BURR · Upper Muley Twist, Strike Valley, two side canyons and The Post | [Fold](imagery/ctr-fold.webp) · [from above](plates/bur289.webp) |

Research date 28 December 2026. The surveys record public evidence from different years. Road widths, crossings, vegetation, the split in a stone fin and the location of the tent are game interpretations. These maps cannot establish vehicle access, the legality of a campsite or safe travel conditions. See the [NPS trail guide](https://www.nps.gov/thingstodo/navajo-loop-trail.htm), [BLM’s Burr Trail guide](https://www.blm.gov/sites/default/files/docs/2024-07/Exploring%20the%20Burr%20Trail.pdf), [camping guidance](https://www.blm.gov/sites/default/files/docs/2023-08/BLM%20Utah%20Dispersed%20Camping_0.pdf) and [Waterpocket District information](https://www.nps.gov/care/planyourvisit/waterpocketdistrict.htm).

## From an observed road to a race

**Use metres.** The [coordinate frames](paths.py) use NAD83 / UTM zone 12N (EPSG:26912), heights in NAVD88. Bryce is centred at 397100 E, 4164500 N, 2300 m. The corridor is centred at 480000 E, 4192000 N, 1850 m. Subtract the datum, then flip northing for positive south in game Z. [Source features](data/features.geojson) and [map overlays](maps/network.geojson) are longitude, latitude. Each design and source pair in the four individual GeoJSON maps stays in the same frame. Retain the originals when adjusting gameplay.

**Compare independent lines before smoothing.** [240 roads, paths and named features](data/vectors.json) include USGS National Transportation Dataset and GNIS records and Utah state data. The [39 signed chains](data/assembly.json) retain reversals, turns and unsnapped endpoint gaps. [13 Utah features](paths.py) provide 33.764 km of Burr Trail between two common points, within 4 cm of the federal line at either end. But the [two-way comparison](data/checks.json) finds separations up to 177.62 m in the west and 51.98 m inside Long Canyon. Compare [Deer Creek](imagery/ctr-deer.webp) and [the cut](imagery/ctr-wall.webp). Use the state alignment through that overlap. Keep the federal approaches at either end. Separation between sources is not absolute position accuracy.

**Check the ground beneath the line.** [58,396 cross sections](data/sections.json) use the registered photos from the air and the bare surface. [Alignment](alignment.py) balances colour consistency, grade across the bed and the amount and rate of lateral motion. It reserves 11,678 stations for checks. At the 90th percentile the transverse slope estimate fell from 0.106 to 0.056 on the Fold. [Fit statistics](data/fit.json) give both directions of displacement, including outliers. [Control points](controls.py) and [levels](levels.py) distinguish authored connections and road grade from measured relief. The 37 source paths and 13 local additions cover 151.28 km before game scaling. The [existing Bryce trace](../../../bryce/trace.dat) runs in the opposite direction to the original trail chain and keeps its timing gate. It remains the race line.

**Keep the road over the river.** [30 selected USGS flowlines](data/flowlines.geojson) supply [four local channels](data/hydrology.json). [Water levels](data/water.json) are fitted, including the two Calf Creek drops. [Deck fits](bridges.py) use class 17 laser points independent of the bare-earth surface. Among the middle lane points, 223 at Escalante River and 168 at Wolverine Wash were reserved. Absolute vertical residuals there are 0.070 m and 0.039 m at the 95th percentile. These figures describe consistency of the fitted planes only. The woodwork, banks, spray and alcoves are interpretations.

**Check what the player can see.** [Thirteen alternatives including the selected lines](profiles/options.json) report horizontal and surface distances separately. Grade uses a 30 m span and heading change a 46 m span. [29 viewpoints](profiles/sightlines.json) trace low and chase rays. [The Fold test](profiles/reveal.json) samples follower and leader pairs every five metres. 1,353 lines clear the bare terrain in a 100° cone. Terrain alone cannot predict whether a particular pack will be visible. Check the chase camera with live opponents. From the tent only Mount Pennell clears the intervening bench at the standard eye height. Move east to the [five-summit view](plates/bur182.webp) or walk out to Strike Valley to open up the rest of the range.

## Data, credits and limitations

* **UGRC SGID (data modified)** · Utah Geospatial Resource Center [Road Centerlines](https://gis.utah.gov/products/sgid/transportation/road-centerlines/) and [Trails and Pathways](https://gis.utah.gov/products/sgid/recreation/trails-pathways/), including BLM origin records, under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). See the [original license and full disclaimer](https://gis.utah.gov/documentation/policy/license/#disclaimer). Selected, clipped, reversed, transformed, fitted to imagery and relief, joined and given game widths and grades. Utah provides the data as supplied, without warranties or support. The user is responsible for suitability. No agency endorses the game.
* **USGS 3DEP** · [22 elevation inputs](data/elevation.json) build the [2 m corridors, 16 m regional surfaces and 32 m horizons](terrain/grids.json). The 7,218 fine tiles are 128 m square. Finer output spacing does not confer that accuracy on the whole study. [37 lidar tiles](data/laser.json) comprise 506,215,874 returns. The committed summaries preserve relative height, ground and multiple-return information and six detailed windows. Retrieve complete clouds only for a new measurement.
* **USDA NAIP** · [38 four-band sheets and windows](imagery/register.json), 2024 Utah flights at 0.6 m source sampling via Microsoft Planetary Computer. Regional sheets keep near infrared. WebP studies are for visual review. Each request, acquisition date, bounds, pitch and overlap order are recorded. **USGS Landsat Collection 2 Level 2** · [four scenes](imagery/orbits.json) with QA masks and scale factors extend the analysis outside the high-resolution strips. [Map layers](maps/layers.json) include the imagery, relief, masks and bounds used for the in-game maps.
* **Reference photographs** · [32 works and individual credits](plates/README.md). The [register](data/photos.json) identifies the original file, named author, rights and image hashes. Work from the source terms for each plate. A view caption is a comparison, not an assertion of camera co-location.

## Reproduce

Use Python 3.14, [these packages](requirements.txt), `rsvg-convert` and `cwebp`. From the repository root, the first check audits the committed files, the second remeasures the profiles and visibility tests without downloading anything.

```sh
d=geography/fieldwork/grand-staircase
python3 -B "$d/verify.py"
python3 -B "$d/verify.py" --replay
python3 -B geography/fieldwork/index/lookup.py "Waterpocket Fold"
```

To reconstruct the source study in a separate checkout, use an empty scratch directory outside the study. Allow about 14 GB for work files. The [restorer](restore.py) identifies 326 files, 10,413,612,471 bytes, and stops on changed content. Use `--group laser --only bur-497-4189` for a single cloud. Keep the checked-in photo register as the source of captions, rights and original URLs. If a service has changed, compare in a new study and preserve the old IDs and hashes.

```sh
cache="$(mktemp -d)"
python3 -B "$d/restore.py" "$cache"
python3 -B "$d/restore.py" "$cache" --check
for task in inventory streams capture landsat aerials orthos plates transects laser; do
    python3 -B "$d/$task.py" "$cache" || exit 1
done
for task in alignment water layers checkpoints sightlines assess charts options; do
    python3 -B "$d/$task.py" || exit 1
done
python3 -B "$d/verify.py" --replay
```

Used by the [park research process](../../../docs/road-trips/field-guide.md). Keep a change to a source observation distinct from a change in camera, lighting or route design.
