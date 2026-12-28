# The Mojave, three ways

[Mojave Madness](../../../docs/road-trips/research/trip/mojave-madness/brief.md) opens with [Hidden Valley in Joshua Tree](../index/joshua-tree.md#hidden-valley). The [trip index](study.json) joins that existing circuit to these three stages in race order. Open the individual records for [Hidden Valley](../../../docs/road-trips/research/joshua-tree/brief.md), [Amboy](../../../docs/road-trips/research/amboy-crater/brief.md), [Kelso](../../../docs/road-trips/research/kelso-dunes/brief.md) or [Artists Drive](../../../docs/road-trips/research/artists-drive/brief.md).

Three separate race studies, each with its own Explore area. A road becomes a trail in the black lava at Amboy, sand erases the route at Kelso, and the road itself carries the action over the dips in Death Valley. Preserve that difference from the driver's seat.

**Fictional game geography.** These files include hiking traces, closures, mixed management, fragments of transport networks and explicitly invented kart lines. They give no travel, property or access guidance. Never route between the survey windows.

| Location | Stage proposal | Explore envelope | First view to prove |
| --- | --- | ---: | --- |
| [Amboy Crater](amboy/README.md) | 4.491 km from Route 66 across the apron, up the breach and onto the rim | 107.31 km² | The cone stays visible behind the monument sign, then hides its two pale interior patches until the climb |
| [Kelso Dunes](kelso/README.md) · Mojave National Preserve | 3.892 km from a descending gravel road to the highest measured crest | 252.01 km² | The high crest disappears behind the shoulder before the final reveal |
| [Artists Drive](artists/README.md) · Death Valley National Park | 14.193 km along the south-to-north one-way road | 66.97 km² | The brightly coloured folds emerge on the side spur. The mainline keeps its tight cuts and delayed view of the salt floor |

Each study has one proposed point-to-point race. Keep the full-scale landforms for Explore. Where a playable lane needs width or gentler grades, author a distinct contact surface and record it against the source station. The lengths above precede game grading and resampling. They say nothing about lap times or the shipped build.

## Read a place

1. Start with the region's `fieldmap.webp` and its [ground-photo register](photo-register.csv). Search by picture key or region. Each row links the original, identifies the credit and stated rights, and describes what the image actually supports. The 347 observations include 346 distinct preview hashes. B65 and T08 reference the same train image.
2. Open [worlds.json](worlds.json). Use `mask_EN_m` in the regional grid. [landforms.geojson](landforms.geojson) separates map-derived materials from the authored play area. The [Amboy administrative overlays](amboy/administrative.geojson) are independent of both.
3. Check the public traces in `inventory.json` and the chosen pieces in `stage.json`. Source line order varies. Follow the stage vertex order for game travel. `checks.json` measures disagreement between records in both directions. The differences are sometimes several metres.
4. Inspect `profile.csv` and `sections.csv` together. Consult `registration.json` before cutting into a bank, widening a turn or placing a finish. The optional controls are local adjustments in metres. Preserve the original trace, blend each end, and recalculate ground, grade, collision and travel distance after editing. Never connect the last control of one window directly to the first of another.
5. Place against `structures.json`, `field-controls.json` and, at Amboy, `village.json`. `anchors.json` gives context pins and `sightlines.csv` tests selected views against terrain alone. The centre of a roof, the edge of a parking area and the point where the mapped line begins can all differ.
6. Check [Kelso signs](kelso/roadside.json), [Artists gate, signs and road edges](artists/roadside.json), and [Palette outcrops and the ridge that hides them](artists/palette-faces.json). Keep uncertain posts and historic lettering separate from the measured surfaces.
7. For Explore, the [western Kelso turn](kelso/west.json) and [Desolation Canyon channel](artists/canyon.json) replace two specific straight inventory shortcuts. Both have their own station axis and are separate from the three races.

## Reproduce the measurements

[Methods, coordinates and source limitations](measurements.md) · [Agency catalogue](sources.json) · [Terrain and orthophoto manifest](rasters.json) · [Laser study manifest](point-clouds.json)

From this folder, choose an empty cache outside the repository on a filesystem that supports sparse files. The retrieval scripts use Python 3.10+ and the standard library. The offline geometry review needs Shapely 2 and pyproj. The terrain reader needs NumPy and rasterio. Point export additionally needs laspy and lazrs. Use an existing geospatial environment where possible.

```sh
CACHE="$HOME/.cache/parkbound-mojave"
python3 verify.py
python3 restore.py --cache "$CACHE/grids"
python3 restore.py --cache "$CACHE/grids" --check
python3 terrain.py --cache "$CACHE/grids"
python3 sections.py --cache "$CACHE/grids"
```

The terrain download is about 1.67 GB. Add `--region kelso` on each terrain command for one place. For a smaller first look, `restore.py --regional` recovers 4 m overviews. Complete the normal restore before using the 1 m reader. The `--include-ortho` option is an explicit research-only request for USDA NAIP imagery. Keep those pixels private. All 426,297,430 one-metre cell centres within the three polygons passed a full read, including the southern Amboy extension and the northeastern dune lobe.

```sh
python3 points.py --cache "$CACHE/cloud" --group ro
python3 points.py --cache "$CACHE/cloud" --group ro --check --export "$CACHE/amboy-frontage"
python3 terrain.py --cache "$CACHE/grids" --region artists --output "$CACHE/artists-study.tif"
```

For a sightline check after restoring Artists, use `python3 palette.py --cache "$CACHE/grids" --spur`. It checks 1,494 samples inside seven hand-selected patches, then prints the visible count at each of 35 spur stations. Add `--eye-height 3.5` to try a taller chase camera.

The example `ro` study covers Roy's frontage and the skyline behind it. Select another group in [the catalogue](point-clouds.json), repeat `--group`, choose `--region` or omit both for all studies. Each export writes a fresh `.npz` with `ENH_class_intensity` columns. Cloud studies overlap and should be examined separately. Use a fresh destination for new exports.

## What travels with the fieldbook

These are measurements, authored game proposals, source identifiers and study maps. The metadata records the exact URLs, versions where available, capture times and digests used in December 2026. Keep these inputs and any changes to the fitted controls together. Caches, unlicensed images, raw point clouds, derived working GeoTIFFs and private visual comparisons stay outside version control. Recheck any rights before adapting photographs, the official insignia or a business identity for distribution.

The starting points are [USGS 3DEP](https://www.usgs.gov/3d-elevation-program), [The National Map](https://carto.nationalmap.gov/arcgis/rest/services/transportation/MapServer), [BLM Amboy Crater](https://www.blm.gov/visit/amboy-crater-national-natural-landmark), [NPS Kelso Dunes](https://www.nps.gov/places/kelso-dunes.htm) and [NPS Artists Drive](https://www.nps.gov/thingstodo/tour-artists-drive.htm). The regional notes tie individual claims to their sources.
