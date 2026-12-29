# California Dreamin’ · the Pacific coast

[Park archive](../README.md) · [Source register](study.json) · [Photo credits](plates/README.md) · [Playable export](../../../web/gpu/parks/california/README.md) · [Itinerary in the local book](http://127.0.0.1:4178/world/trips/california-dreamin/)

Each park introduces a local race and its own area to explore. Travel cuts across the gaps. Even the two stops beside State Route 1 are in separate survey frames.

| Place and management | Local evidence | What to look at | Owner |
|---|---|---|---|
| [Redwood National and State Parks](https://www.nps.gov/thingstodo/lbjgrove.htm) · National Park Service and California State Parks · the race is in Redwood National Park | [Lady Bird Johnson Grove](imagery/red-grove.webp) · [Bald Hills Road](imagery/red-hills.webp) · [Redwood Creek](imagery/red-creek.webp) | The [existing loop](../../tour/routes/REDW.json) excludes the bridge approach. Compare [the bridge above the road](plates/red10.webp) with the stand on the [forest floor](plates/red3.webp). | mac |
| [Mendocino Headlands State Park](https://www.parks.ca.gov/?page_id=442) · California State Parks and the adjacent village in Mendocino County | [Heeser Drive](imagery/men-bluffs.webp) · [Big River](imagery/men-river.webp) | Little Lake, Lansing and Heeser form a closed road circuit. A [village return](plates/men14.webp) and a [bluff walk](plates/men23.webp) ask for different cameras. | mac |
| [Point Sur State Historic Park](https://www.parks.ca.gov/?page_id=565) · the approach is Caltrans Highway 1 through Big Sur | [Bixby](imagery/sur-bridge.webp) · [Hurricane Point](imagery/sur-turn.webp) · [Little Sur](imagery/sur-river.webp) · [Point Sur](imagery/sur-light.webp) | Look back at the [arches from the bend](plates/sur68.webp), then south to the [volcanic headland](plates/sur102.webp). The light station requires a tour. Keep the drive on the highway. | mac |
| [Leo Carrillo State Park](https://www.parks.ca.gov/?page_id=616) · California State Parks, Los Angeles County and Caltrans approaches | [Mulholland Highway](imagery/leo-canyon.webp) · [park and beach](imagery/leo-sequit.webp) · [campground](imagery/leo-valley.webp) | A descent reaches Pacific Coast Highway. The park access road comes back **under** the highway to North Beach. See the [park access description, p. 38](https://www.parks.ca.gov/pages/980/files/leo%20cabins%20final%20mnd.pdf#page=38). | mac |

Research date 28 December 2026. Vehicle routes, walking sequences and overlooks in the game are interpretations. A mapped path or a photograph does not establish public access, current conditions or safe travel. The reference sheets describe different years. They do not assert what reopened after a fire or storm.

## Evidence in this folder

- [Public lines and names](data/features.geojson) retain 216 selected features. [The register](data/vectors.json) carries exact requests to USGS The National Map. [Signed assembly](data/assembly.json) records the original order, forward and reverse IDs, joins, changes of direction and endpoints. The 0.55 m gap on the lower Redwood Creek trail remains in the audit. The two surveyed sides of the [existing grove circuit](../../tour/charts/REDW.geojson) meet at each end.
- [Hydrography](data/channels.geojson) clips 373 USGS National Hydrography Dataset features to the buffered local frames, including islands and separate river mouths. [Crossings](data/banks.json) pairs those source queries with 14 records from the [Federal Highway Administration inventory via USDOT](https://services.arcgis.com/xOi1kZaI0eWDREZv/ArcGIS/rest/services/NTAD_National_Bridge_Inventory/FeatureServer/0). A bridge inventory point can be near an abutment. Use measured deck positions for a crossing. Compare [Caltrans' Bixby account](https://dot.ca.gov/-/media/dot-media/programs/environmental-analysis/documents/env/bridges-inventory-update-2024-a11y.pdf#page=93) with the classified returns. The two eight-metre-separated highway nodes in the beach chain describe a single grade separation, not two turns.
- [Elevation](data/elevation.json) records each USGS 3DEP tile used in [the field grids](terrain/grids.json). Use NAD83 / UTM zone 10N for the first three sites and 11N for Malibu. Easting minus origin gives x, origin northing minus northing gives z. Heights are NAVD88 metres. The 16 m regional and 32 m horizon rasters use 1/3 arc-second relief. The 3,182 local 128 m tiles store samples on a 2 m lattice from 1 m DEMs. A measured value of zero is distinct from the missing-data sentinel. The SoCal Wildfires survey fills a missing strip just west of the Los Angeles County data. Ocean voids survive in the field record.
- [Aerial index](imagery/register.json) includes each acquisition date, tile ID, flight footprint, native scale, window, resampling and checksum for the twenty sheets. USDA FSA National Agriculture Imagery Program, California 2024, 60 cm originals via Microsoft Planetary Computer. Four georeferenced GeoTIFFs include near infrared, with the larger-scale RGB views in WebP. The far corners of three wide sheets extend past the flight selection. Masked cells do not imply water.
- [Landsat context](imagery/orbits.json) keeps two 2024 Collection 2 scenes per stop, including the exact retrieval windows. [Landsat preprocessing](landsat.py) selects the first clear, unsaturated observation in the listed order using [USGS quality bands](https://www.usgs.gov/landsat-missions/landsat-collection-2-quality-assessment-bands). The local cover model uses reflectance and the [USGS scale factors](https://www.usgs.gov/faqs/how-do-i-use-a-scale-factor-landsat-level-2-science-products). Small masked regions use nearest observations in the game only.
- [Map layers](maps/layers.json) keep each image in its own projected frame. [Build the layers](layers.py) with `python -B geography/fieldwork/california-dreamin/layers.py` from the checkout. A 30 m Landsat scene supports each Explore map outside the aerial windows. Grey cells mark a gap in both Landsat acquisitions. The regional relief uses the 16 m grid. Two closer itinerary views use the 2 m survey. The Redwood inset lies entirely on fine posts. Outside the mapped part of the Mendocino shore, the regional surface fills the remaining cells with a 24 m transition along the edge. Each inset records this count. The Point Sur race uses a single 4 m NAIP window across the two bridge studies and the river.
- [Sections](data/sections.json) index 26,024 cuts with [height, colour and image index](data/sections.npz). The 65 observations on each cut run from 32 m left to 32 m right at one-metre steps. NIR comes from the regional sheet. The centre and both edges have elevation and imagery throughout.
- [Photograph register](data/photos.json) preserves author, original file, work, licence, source link, size, reported coordinates where provided and digest. The [individual licences](plates/README.md) apply to the photographs and their WebP copies. They are study references. No photographs are pasted onto the game landscape. The US federal surveys are public data. Credit the agencies and original contributors without implying endorsement.

## Driving and walking studies

[Series decisions and park briefs](../../../docs/road-trips/research/trip/california-dreamin/brief.md) · [13 routes and profiles](profiles/options.json) · [52 road, path and context lines](maps/network.geojson) · [Camera bearings](profiles/sightlines.json) · [Moving views](profiles/reveal.json)

| Site | First choice | Other lines and profiles | Geographic layers |
|---|---|---|---|
| Redwood National and State Parks | [Grove lap](maps/redwood.webp) | [Bald Hills and prairie](maps/redwood-options.webp) | [Redwood](maps/redwood.geojson) |
| Mendocino Headlands State Park | [Heeser Drive](maps/mendocino-headlands.webp) | [Main and Ukiah](maps/mendocino-headlands-options.webp) | [Headlands](maps/mendocino-headlands.geojson) |
| Point Sur State Historic Park | [Highway 1](maps/point-sur.webp) | [Arches, climb and approach](maps/point-sur-options.webp) | [Big Sur](maps/point-sur.geojson) |
| Leo Carrillo State Park | [Mulholland to North Beach](maps/leo-carrillo.webp) | [Upper canyon and Pacific Coast Highway](maps/leo-carrillo-options.webp) | [Malibu](maps/leo-carrillo.geojson) |

Each option keeps signed feature IDs, source and design lengths, two directions of nearest distance, station profiles, a 30 m grade and a 46 m heading change. The [fit](data/fit.json) holds back every fifth road cross-section from the local cost. Its slope and colour statistics compare the initial surface fit with the original line. Final shape distances include junctions and bridges. Colour is a local cue. A bright stripe can score worse than the asphalt, and foliage obscures much of Bald Hills Road. [Access controls](controls.py) describe the eleven short additional lines traced on clear areas, the trimmed sections and the walk on higher sand. [Original features](data/features.geojson) remain separate.

The [laser register](data/laser.json) gives the USGS point cloud source, coordinates and checksum for every derived field. Keep the original horizontal units and the vertical scale separate. The [deck measurements](data/deck-points.npz) contain millimetre UTM easting, northing and NAVD88 height for selected class 17 returns. [Fitted sections](data/spans.json) give metres and right-hand crossfall. Seven spans use 39,611 classified deck returns. The median absolute height residual ranges from 8 mm on the campground crossing to 25 mm at Big River. Residuals measure the deck fit only. Check the 90th and 98th percentiles at the ends, particularly at Little Sur River. The sampled envelope includes approach slabs and skewed ends and can differ from a structural inventory length. The FHWA point for Bixby is displaced along the span. Neither that pin nor the deeply cut bare-earth DEM determines the axis. At Sequit the upper highway and returning beach road are separated in [levels.py](levels.py), including their two appearances in the same timed route.

The [timber footbridge](plates/red10.webp) at Lady Bird Johnson Grove is separate. Tile 10TDL1472 does not label its deck. The model spans stations 30–49.5 m of the approach path. Its height rises from 403.22 to 403.65 m between the two measured banks. The width, sides and span between the ties are estimates. Prairie Creek uses the inventory length and two approach heights.

The [building survey](data/roofs.json) records 512 rectangles extracted from classified Mendocino returns. They describe roof masses, sometimes multiple rectangles for one building. The four tall and narrow returns are candidates for the [village tower form](https://www.kelleyhousemuseum.org/whats-with-all-the-water-towers/). [Point Sur roof groups](imagery/sur-light.webp) use aerial controls and separate high returns. Roof colour, gables, openings, tanks and small details are interpretations. After a laser refresh run [settlement.py](settlement.py).

Each camera target is an annotation. Sightline sweeps sample bare earth and, where recorded, local high surfaces. Their margins do not account for every wall, leaf or vehicle. The camera layer attaches a source photo identifier when available for comparison. A camera position derived from a game road is distinct from the photographer's own reported coordinates.

## From study to game

Match REDW to the original [Grove chart](../../tour/charts/REDW-line.csv) and BALD to the separate Bald Hills visit. MEND, PSUR and LEOC use the same code for race and visit. [Measured route profiles](../../../game-guide/measurements/california-lines.json) come from the packed data.

At Little Sur the [water outline](data/lagoon.json) follows the [aerial](imagery/sur-river.webp) across the spit. The 23,988 m² area covers water visible on that flight plus an interpreted link below the trees. [Water placement](../../../web/gpu/parks/california/lagoon.py) uses the low flat at 2.3125 m on the terrain grid and grades the outlet toward the game tide. The tidal state and bank widths can change.

[Coastal openings](../../../web/gpu/parks/california/windows.py) retain the measured shoulders. The [Mendocino bluff](plates/men23.webp) and [South cove](plates/leo21.webp) photographs guide the openings below the upper surface. The arches, rock thicknesses, pools, planting and camp details are artistic reconstructions. Inspect the lip and the passage separately with the free camera.

## Reuse and audit

Run from the repository root. The data here suffice for an offline replay. The first check only needs the Python standard library.

```sh
field=geography/fieldwork/california-dreamin
python3 -B "$field/verify.py"
python3 -B docs/road-trips/scout.py "Bixby Creek Bridge"
work="$(mktemp -d)"
python3.14 -m venv "$work/env"
. "$work/env/bin/activate"
python -m pip install -r "$field/requirements.txt"
python -B "$field/verify.py" --replay
python -B "$field/charts.py" --output "$work/maps"
python -B "$field/options.py" --output "$work/maps"
```

For a source refresh, use [restore.py](restore.py) on a **separate** cache. Select a group or a single key with `--group` and `--only`. It checks lengths and SHA-256, including the originals of individual photos. Keep changed service replies separate until their effects have been checked. The 22 elevation sources alone take 4.65 GB. [inventory.py](inventory.py), [banks.py](banks.py), [capture.py](capture.py) and [transects.py](transects.py) consume that cache in order. For aerials, run [aerials.py](aerials.py) then [orthos.py](orthos.py) before regenerating sections. For plates, [plates.py](plates.py) uses the committed credits and the original files. WebP output uses cwebp. Run `landsat.py CACHE` to rebuild the regional cover sheets from the [scene windows](imagery/orbits.json).

In a fresh checkout, [bridges.py](bridges.py) without arguments uses the committed points. Run [alignment.py](alignment.py), [sightlines.py](sightlines.py) and [assess.py](assess.py) in that order to refresh the derived data. Both map writers need rsvg-convert and cwebp. To regenerate laser products after restoring the source files, use `clouds.py CACHE` then `bridges.py --collect CACHE` and `settlement.py`. Re-run the offline checks before exporting.
