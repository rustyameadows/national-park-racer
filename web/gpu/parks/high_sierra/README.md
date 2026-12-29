# High Sierra · California

[Trip 08](../../../../docs/road-trips/research/trip/high-sierra/brief.md) has four independent races. Only the three stages below use this generator. The order on the map carries no race time between parks. The [field archive](../../../../geography/fieldwork/high-sierra/README.md) holds the routes, alternatives, photographs with credits, bridge register, imagery, processed elevations and retrieval records.

| Stop | Park | Race | Explore |
| --- | --- | --- | --- |
| SEQU · Sequoia | Sequoia National Park | 8.278 km from Giant Forest to Crescent Meadow via Tunnel Log | General Sherman, Round Meadow, Moro Rock, the log and bypass, Tharp’s Log |
| KICA · Kings Canyon | Kings Canyon National Park | 11.772 km west from Road’s End along the South Fork | Muir Rock, Zumwalt Meadow, Roaring River Falls, Cedar Grove, both banks |
| YOSE · Yosemite Valley | Yosemite National Park | [Cook’s Meadow](../../../../geography/tour/routes/YOSE.json), the original three laps | [Existing valley and wider Yosemite](../../../../geography/explore/yose.md) |
| TIOG · Tioga Pass | Yosemite National Park | 15.832 km east from Pothole Dome to the entrance | Tuolumne Meadows, Soda Springs, Lembert Dome, Gaylor Lakes and Tioga Lake in Inyo National Forest |

## From survey to controller

1. [country.py](country.py) joins fitted highway centrelines, side roads and walks. Grid north is negative Z. Horizontal units are NAD83 UTM 11N metres and the source heights are NAVD88. Subtract the game origin for each local frame. Kings Canyon uses **1,730 m** instead of the research frame’s **1,510 m** to fit the regional peaks. Race distances in the record are road metres before the 1.62 scale used by race physics.
2. [sierra.py](sierra.py) keeps a 16 m field with 2 m patches near the roads. The 32 m regional skyline extends beyond it. Vegetation, stone and wet margins take cues from the imagery. Material and lighting come from [Sierra.h](../../../../apple/Renderer/Sierra.h). [scatter.py](scatter.py) uses inferred crowns and vegetation masks, keeps camera corridors open and plants banks relative to the rendered water.
3. [structures.py](structures.py) builds seven vehicle bridges and three smaller foot crossings. Span family, count, length and width come from the [bridge study](../../../../geography/fieldwork/high-sierra/data/spans.json) or the footway seats. Pier placement and parapets are interpretations. [waters.py](waters.py) feeds the same triangles to water rendering and contact. The 12.814 m drop between fitted pools at Roaring River Falls follows [these controls](../../../../geography/fieldwork/high-sierra/data/roaring.json). The interpolated bed is lowered locally beneath the jet. Water level is unchanged.
4. [redwood.py](redwood.py) sweeps the measured sections over Crescent Meadow Road. The centre opening is 5.1816 × 2.4384 m. Keep the bore, local collision limits in [ParkContent.swift](../../../../apple/World/ParkContent.swift), race approach width in [RaceRoute.swift](../../../../apple/World/RaceRoute.swift), ceiling in [RidgeGround.swift](../../../../apple/World/RidgeGround.swift) and camera together. [grove.py](grove.py) fits General Sherman independently. A detected crown alone cannot identify a species or establish a trunk position.
5. [journeys.py](journeys.py) gives each district 13 free starts and four guided drives. Ten starts also have an arrival on foot. [cameras.json](cameras.json) holds the 17 cards, the course cover and two additional views per district. Each row lists eye X/Z, aim X/Z, height above terrain, pitch and vertical field of view in degrees. [optics.py](optics.py) follows the race camera rails. The verifier rejects a rail change that leaves its forest clearance behind.

## Architecture and sources

The small buildings, trail furniture and individual boulders in [wayside.py](wayside.py) are authored forms. Use the [reference photographs](../../../../geography/fieldwork/high-sierra/plates/README.md) for the Giant Forest Museum, Moro Rock, the waterfalls and Parsons Memorial Lodge. The [NPS Parsons landscape study, page 48](https://irma.nps.gov/Datastore/FileSource/Get/2185566?filename=YOSE_Soda_Springs_CLI.pdf#page=48) documents the lodge façade. See also [Tharp’s Log](https://www.nps.gov/places/tharps-log-wayside.htm), [its approximate location](https://atlasobscura.herokuapp.com/places/tharp-s-log) and [the Tioga entrance](https://www.nps.gov/places/000/tioga-pass-entrance.htm). These details describe a playable reconstruction. They do not establish current trail, road or water access.

## Rebuild from the repository root

Use a clean checkout, the [Python environment](requirements.txt), Node and the WebP and librsvg tools. No network access is needed once the tools and repository assets are present.

```sh
park=web/gpu/parks/high_sierra
work=$(mktemp -d)
python3 -B geography/fieldwork/high-sierra/verify.py --replay
python3 -B "$park/bake.py" "$work/raw" --surveys "$work/SierraSurveys.bin"
cmp "$work/SierraSurveys.bin" apple/Assets/SierraSurveys.bin
python3 -B web/gpu/parks/blue_ridge/export.py "$work/raw" "$work/game"
python3 -B web/gpu/assetio.py stage "$work/game" "$work/staged"
python3 -B "$park/verify.py" --bundles "$work/staged/bundles"
python3 -B web/gpu/assetio.py verify --tracked --game "$work/game"
```

The build only replaces the three High Sierra catalogues. After a deliberate change review the page list and atlas, then follow [the asset procedure](../../../../AGENTS.md). Use `verify.py --write` to update the [measured game profiles](../../../../game-guide/measurements/sierra-lines.json) after checking the line. If the menu survey changes, compare the rebuilt file against both zoom levels in the source maps, then record its SHA-256 in [RoadTerrain.surveyDigests](../../../../apple/Platform/RoadTerrain.swift). Packaging and the coverage audit check all ten survey files against that list. Rebuild the Mac app after recording the lock so its stamp agrees with the assets. [Run the native 4K review](../../../../apple/README.md#checking-high-sierra-at-4k).
