# Canyon Country · San Juan County, Utah

[Road trip 03](../../../docs/road-trips/research/trip/canyon-country/brief.md) · [Park units and names](study.json) · [Regional map](maps/mes-wide.webp) · [Roads and walks](maps/network.geojson) · [Photographs and credits](plates/README.md)

Keep the two sides of Cedar Mesa in a single coordinate frame. From the last straight of Valley of the Gods Road, find the shelf that cuts across the cliff. From the shelf, turn back and identify the same stretch of gravel. The older [Cedar Mesa archive](../cedar-mesa/README.md) fixes the valley alignment and its named formations. This study adds the rim south of the valley, the highway north, the loop through Natural Bridges and the ground beneath the three openings.

| Local study | Race and alternatives | Detail | Reference |
|---|---|---|---|
| [Goosenecks State Park](../../../docs/road-trips/research/goosenecks/brief.md) | [San Juan Rim](maps/goosenecks.webp) · [two alternatives](maps/goosenecks-options.webp) | [River from above](maps/mes-bends.webp) · [east rim](imagery/mes-camp.webp) | [The two necks](plates/go47.webp) |
| [Bears Ears National Monument](../../../docs/road-trips/research/valley-of-the-gods/brief.md) | [Valley of the Gods](maps/valley-of-the-gods.webp) · [alternatives](maps/valley-of-the-gods-options.webp) | [Castle Butte](maps/mes-castle-detail.webp) · [wash](imagery/mes-wash.webp) | [The castle](plates/va19.webp) |
| [Cedar Mesa · Utah 261](../../../docs/road-trips/research/moki-dugway/brief.md) | [Moki Dugway](maps/moki-dugway.webp) · [alternatives](maps/moki-dugway-options.webp) | [Shelf](maps/mes-shelves-detail.webp) · [upper bends](imagery/mes-hairpins.webp) | [Looking back](plates/du21.webp) |
| [Natural Bridges National Monument](../../../docs/road-trips/research/natural-bridges/brief.md) | [Bridge View Drive](maps/natural-bridges.webp) · [alternatives](maps/natural-bridges-options.webp) | [White Canyon](maps/mes-white-detail.webp) · [Owachomo](maps/mes-arch-detail.webp) | [Sipapu](plates/br41.webp) · [Kachina](plates/br10.webp) · [Owachomo](plates/br137.webp) |

## Read the measurements

All four share NAD83 UTM 12N (EPSG 26912), NAVD88 metres. Local x is easting − 594,000 m. Local z is 4,126,000 m − northing. Local y is height − 1,500 m. Stations follow the named plan in metres. The GeoJSON files use longitude and latitude. Design widths, wheel beds, timing gates and access to the fictional race are game choices. These sheets are unsuitable for navigation or determining access. No cultural sites are added as targets.

1. Reconstruct the [signed chains](data/assembly.json) from [217 selected features](data/features.geojson) and the [inherited valley IDs](../cedar-mesa/roads.json). A negative ID reverses the section. Check the loop and the short end gaps before joining anything. The additional reference lines check the centerline independently.
2. Register [17 elevation inputs](data/elevation.json) and the [grids](terrain/grids.json). Keep the 16 m regional and 32 m skyline layers beyond 6,723 detailed pages. Each fine page samples 65 × 65 heights at two metres with a shared edge. [The map register](maps/layers.json) links 18 images to their sources and metric extents.
3. Check the road on [USDA aerials](imagery/register.json). The 15 close windows use 60 cm sampling. Eleven regional windows preserve the broader approaches. [Cross sections](data/sections.json) store 65,523 stations at 49 lateral offsets, one metre apart. Read height, colour and source together. Adjust within the visible bed, inspect the [held-out stations](data/fit.json) and compare against the [independent checks](data/checks.json). Preserve the original valley plan. [Local controls](controls.py) handle short spurs, parking, shelf edges and ties.
4. Compare [three lines at each stop](profiles/options.json). The records carry plan and surface distances, turn and grade extremes, direct source offsets, the bare ground and the wheel profile. [The final network](maps/network.geojson) follows 30 roads and paths for roughly 135.77 km. Only the four local sections are timed.
5. Test [20 viewpoints](profiles/sightlines.json) at 1.15 m and 2.12 m. Angles are clockwise from grid north. A negative margin places the subject behind the intervening terrain. [The reciprocal test](profiles/reveal.json) separately checks a camera four metres behind the kart against a target 35 cm above each road. It keeps 2,310 pairs on bare terrain. Review the two [valley](imagery/mes-west.webp) to [shelf](imagery/mes-incline.webp) views with the Moki photo set. Trees, rock and haze still need a render.

## Where a height field fails

**The San Juan River.** Link the NHD flowline to the mapped banks and visible summer channel. [The water profile](data/water.json) covers 36.25 km. At 9,063 sections the surface drops 51.56 m downstream, with no uphill steps. [The model](water.py) adjusts the line and regularizes width and level where shadows or sediment obscure the water. The 28 m width floor keeps the thinnest reach legible at distance. It is an artistic allowance.

**Three natural bridges.** [27 laser tiles](data/laser.json) contain 186,725,114 observations. The retained returns include 1,024,027 points in the three samples. [Crown strips and lower surface masks](data/openings.json) distinguish what was measured from the interpolation under solid rock. [Sipapu](https://www.nps.gov/nabr/planyourvisit/sipapubridge.htm) is 1,123 m from the name point used in the check. The DEM shows the creek here. At [Kachina](https://www.nps.gov/nabr/planyourvisit/kachinabridge.htm) and [Owachomo](https://www.nps.gov/nabr/planyourvisit/owachomobridge.htm) it shows the top. Use the [lower surface](arches.py) on the trail. Each roof is a separate surface with an interpreted soffit constrained by NPS dimensions. The point cloud cannot show every underside.

## Sources and reuse

See the [public queries, IDs and dates](data/vectors.json). Roads include Utah Geospatial Resource Center, SGID Utah Roads, selected and modified under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Keep the [UGRC credit](https://gis.utah.gov/products/sgid/transportation/road-centerlines/) and the originating agency on each NTD line. Additional USGS sources include GNIS, NHD, [3DEP](https://www.usgs.gov/3d-elevation-program/about-3dep-products-services) and [Landsat Collection 2](https://www.usgs.gov/landsat-missions/landsat-collection-2-surface-reflectance). The [two Landsat observations](imagery/orbits.json) supply a masked regional estimate of vegetation, brightness and soil colour. [USDA NAIP](https://www.fpacbc.usda.gov/geospatial-services/customer-services) and Landsat windows came through Microsoft Planetary Computer. The 34 photographs have [individual terms](plates/README.md). Retain attribution and applicable ShareAlike terms with any reused photo. No endorsement is implied.

## Reproduce

From the repo root, use Python 3.14 with [the locked packages](requirements.txt). Both checks run offline. The second regenerates the route profiles, sightlines and GeoJSON in a temporary folder.

```sh
d=geography/fieldwork/canyon-country
python3 -B "$d/verify.py"
python3 -B "$d/verify.py" --replay
```

For a raw rebuild use a clean checkout with `cwebp` and `rsvg-convert`. Allow about 11 GB of scratch space. The [restorer](restore.py) checks each of 231 inputs, 7,137,903,744 bytes. For a single tile add `--group laser --only mes-587-4163`. If an upstream service returns changed bytes, preserve the registered version and compare the new observation separately. Run the following with the existing photo metadata and Cedar Mesa sources available.

```sh
cache="$(mktemp -d)"
python3 -B "$d/restore.py" "$cache"
python3 -B "$d/restore.py" "$cache" --check
for task in inventory capture landsat aerials orthos plates transects laser; do
    echo "$task"; python -B "$d/$task.py" "$cache" || exit 1
done
for task in alignment water arches layers checkpoints sightlines assess charts options; do
    echo "$task"; python -B "$d/$task.py" || exit 1
done
python -B "$d/verify.py" --replay
```
