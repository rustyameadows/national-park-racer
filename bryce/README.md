# Hoodoo Hop · Navajo Loop

Start at the fork below Sunset Point in Bryce Canyon National Park, Utah. The clockwise route passes Thor’s Hammer, descends the east switchbacks, rounds the Queen’s Garden junction and climbs through Wall Street. The signed paths to Two Bridges and Queen’s Garden are scenic spurs. All twelve racers stay on the main loop.

## How the game follows the trail

The [National Park Service trail records](https://mapservices.nps.gov/arcgis/rest/services/NationalDatasets/NPS_Public_Trails/FeatureServer/0) supply the centerline. Bryce Canyon Conservancy publishes the [geometry](https://brycecanyon.co/data/trail-journeys/navajo-loop.geojson), [profile](https://brycecanyon.co/data/trail-journeys/navajo-loop-profile.csv) and [data methods](https://brycecanyon.co/methods.html). The recorded itinerary runs in the opposite direction to the race. The track reverses it and drops the 97 m approach shared by the start and finish. It softens and combines tight switchbacks, widens the trail to fit the karts and banks each bend. The resulting **1,830 m racing line climbs about 142 m** per lap.

The [NPS hiking guide](https://www.nps.gov/thingstodo/navajo-loop-trail.htm) describes the actual pedestrian route. The game’s racing surface, rails, start gate, supply drops and pennants are fictional. The trail record’s horizontal accuracy is unknown. Use the park’s own maps for hiking.

## Elevation and landscape

- The local terrain uses the USGS 3D Elevation Program [Southern Utah QL1 2018 lidar survey](https://www.sciencebase.gov/catalog/item/5eacf13282cefae35a24c833), [tile x39y417](https://prd-tnm.s3.amazonaws.com/StagedProducts/Elevation/1m/Projects/UT_Southern_QL1_2018/TIFF/USGS_one_meter_x39y417_UT_Southern_QL1_2018.tif). The grid measures bare earth at 1 m spacing. Interpolation at 0.5 m near the race line smooths the cut into the shoulder.
- Two USGS one-arcsecond elevation tiles, [n38w113](https://prd-tnm.s3.amazonaws.com/StagedProducts/Elevation/1/TIFF/current/n38w113/USGS_1_n38w113.tif) and [n38w112](https://prd-tnm.s3.amazonaws.com/StagedProducts/Elevation/1/TIFF/current/n38w112/USGS_1_n38w112.tif), extend the distant ridges to the edge of a 64.5 km square.
- Red and near-infrared bands from [USGS and USDA NAIP orthoimagery](https://imagery.nationalmap.gov/arcgis/rest/services/USGSNAIPImagery/ImageServer) guide vegetation placement. Individual species, sizes and shapes are inferred. The imagery service credit is dated January 9, 2025. The original flight date is unverified.
- The height field cannot capture the underside of a natural bridge or an overhang. Thor’s Hammer, the two spans and the Wall Street firs use [photo-guided models](references.md). The shared sky artwork supplies high clouds and sunlight at dawn. The night sky is procedural.

## Game data

The origin is 397100 E, 4164500 N in NAD83 / UTM zone 12N (EPSG 26912), at 2300 m NAVD88. One meter equals 1.9 game units. Positive X points east, positive Y up and positive Z south. Survey stations are horizontal meters along the full clockwise itinerary from Sunset Point. The race starts at station 96.919 m.

| File | Runtime use |
| --- | --- |
| `trace.dat` | 6,954 samples with XYZ, survey station, normalized turn, curvature and total game length |
| `elevation.dat` | 1 m height lookup for landmark paths on a 1,300 × 1,500 grid |
| `mesh.dat` | Local terrain with slope normals, ground color, canopy, exposure and grading weights |
| `forest.dat` | Tree and scrub positions, dimensions, color variation and mesh detail |
| `horizon.dat` | Six rings of regional terrain with shared elevations at the inner edge |

Keep all five files under `res://bryce/` when exporting. The road inherits the shared tire contact mesh and suspension probes. Seventeen sections of bunting mark the supply rows, spaced by driving time to allow for the steep switchbacks. The game reads the prepared meshes directly and needs no web connection.
