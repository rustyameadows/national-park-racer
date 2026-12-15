# Cook’s Meadow, Yosemite Valley

The [National Park Service loop description](https://www.nps.gov/yose/planyourvisit/cooksmeadowtrail.htm) identifies Yosemite Falls, Half Dome, Glacier Point and Sentinel Rock as sights from this walk. All four are visible on the actual terrain from the trail cameras. The fifth view looks along the boardwalk. These are camera positions chosen for the game, without any claim that there are official overlooks or signs there.

The 1,234 m core loop follows [25 NPS Public Trails records](../tour/routes/YOSE.json) in [this order](../tour/routes/YOSE.geojson). The official one-mile itinerary includes other walking. The guide omits the approach from Yosemite Village and the out-and-back walk onto Sentinel Bridge. The 2,048 m free-roam square also includes routes outside that guided loop. The Half Dome view is across the meadow.

## Bearings

Locations are approximate intersections with the source line. The trail data include segments of unknown horizontal accuracy. Stations measure projected distance from the first archived vertex. Angles are clockwise from UTM grid north, using WGS84 zone 11N. Distances are horizontal, rounded to the nearest ten metres. The camera centres the body of the cliff below each summit.

| Trail station | Latitude, longitude | Sight | Bearing | Distance |
| ---: | --- | --- | ---: | ---: |
| 105 m | 37.74454, −119.59358 | Half Dome | 92° | 5,250 m |
| 278 m | 37.74397, −119.59188 | Upper Yosemite Fall | 345° | 1,500 m |
| 418 m | 37.74414, −119.59031 | Glacier Point | 138° | 2,060 m |
| 626 m | 37.74550, −119.58943 | Cook’s Meadow boardwalk | Along the path | — |
| 1,026 m | 37.74653, −119.59212 | Sentinel Rock | 188° | 1,970 m |

* The [USGS Half Dome high point](https://edits.nationalmap.gov/apps/gaz-domestic/public/summary/253497) projects to 276728 E, 4180480 N. The [Geology Hut exhibits](https://www.nps.gov/yose/learn/nature/geology-exhibits.htm) explain the sheer face and why more than half remains.
* The upper waterfall is framed on the Yosemite Creek lip in the elevation grid, near 271237 E, 4182017 N. The lower drop starts near 271201 E, 4181413 N. The local minima in cross-channel 2 m DEM transects anchor the two flowing ribbons. [NPS dimensions](https://www.nps.gov/yose/learn/nature/natural-resource-statistics.htm) distinguish the upper fall, middle cascades and lower fall. The flowing water is a stylized view of [seasonal runoff](https://www.nps.gov/yose/planyourvisit/waterfalls.htm). The lower section can be obscured by trees. The game does not simulate the full stream or changes in discharge.
* The [Glacier Point](https://www.nps.gov/places/000/glacier-point.htm) camera faces the projecting rim near 273162 E, 4179064 N. The [Sentinel Rock](https://www.nps.gov/yose/planyourvisit/formations.htm) camera faces the rounded crest near 271342 E, 4178902 N. These are terrain targets on the formations. The cameras stay on the valley floor.
* NPS records 16293 and 22066 specify wood. Their mapped runs span stations 237–300 m and 565–719 m. The other source records specify asphalt. See the [surface records](surfaces.json) and [park guidance on boardwalks and meadow soil](https://www.nps.gov/places/000/cooks-meadow-loop-trailhead.htm).

## Terrain and vegetation

The [USGS 3DEP elevation service](https://elevation.nationalmap.gov/arcgis/rest/services/3DEPElevation/ImageServer) supplied four additional elevation rasters. [yose_build.py](yose_build.py) records each request and source SHA-256. Half Dome and Glacier Point use 4 m pixels, Sentinel Rock 3 m and Yosemite Falls 2 m. These are export spacings. Native survey precision varies. The game uses 8 m mesh spacing around Half Dome and 4 m around the other three sights. Sixty-one matching terrain tiles blend into the regional grid over the outer 96 m. A height field smooths vertical faces and cannot capture overhangs.

Each new vertex carries sky and directional light exposure computed from that elevation grid. The distant trees move to the new ground triangles. The grass along the path uses red and near-infrared values from the [2 m USDA NAIP imagery export](../tour/terrain/YOSE/info.json). Greener areas support denser clumps. Individual blades, species, colours, water and trees are illustrative. Buildings, street infrastructure and individual plants have not been surveyed for this recreation.

After rebuilding the regional and trail data, run `python3 geography/explore/yose_build.py` from the project root with NumPy, requests and libgdal. A directory argument selects a cache of the four source TIFFs named half, glacier, sentinel and falls. The generator checks pixel locations and hashes before writing `explore/yose.dat` and `explore/yose_grass.dat`. A changed source hash requires reviewing the USGS imagery revision before rebuilding. Game playback works offline.


## Crossings in free roam

The game bridges bare-earth depressions at these [road](YOSE-roadway.json) and [path](YOSE-connections.json) alignments. Approach heights use the 2 m DEM with a local elevation datum of 1,208 m. Spans extend to the banks that support each landing. Their horizontal alignments, sight lines and broad materials are grounded in archival sources. Dimensions, approach grades, pavement markings, rail profiles and deck details are approximations.

* [Sentinel Bridge](https://www.nps.gov/places/000/sentinel-bridge.htm) follows Sentinel Drive features 37567779 and 37567780 over the Merced. The sidewalks correspond to 20751 on the west and 16489 on the east, with connections 21598 and 20024. The stone and concrete edges and dark railings refer to the 1993–94 replacement described in the [Yosemite Valley Cultural Landscape Report](https://npshistory.com/publications/yose/clr-valley-2.pdf#page=36). The map marker sits on the roadway. From the eastern sidewalk, turn east for the long view toward Half Dome.
* The Northside Drive crossing on feature 37567763 has a stone-faced arch and low parapets, based on the [Yosemite Creek Bridge engineering record](https://pubs.nps.gov/eTIC/YOSE/YOSE_104_122243.pdf#page=2). Trail feature 20694 just upstream crosses the same channel separately. The [NPS replacement proposal](https://parkplanning.nps.gov/projectHome.cfm?ProjectID=20179) informs its wood deck and rails.
* Feature 15346 crosses the Merced west of Sentinel. Features 16526 and 22143 cross low channels farther north. All three have wood in the trail inventory. Their timber decks follow those traces. These are distinct from the two boardwalk sections of the guided loop.
