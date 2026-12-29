# Park research archive

Find a place here before surveying it again. The index follows each playable area from source records to the surfaces the game draws and the ones the wheels touch. Original records stay beside their tools. The links below work in a checkout and on GitHub.

**[Joshua Tree, end to end](joshua-tree.md)** · [Field registers](../README.md) · [Terrain method](../../../docs/park-terrain.md) · [Game assets](../../../docs/assets.md) · [Research another place](../../../docs/road-trips/field-guide.md)

For a visual search, run `node game-guide/serve.mjs` at the project root. [Open the local archive](http://127.0.0.1:4178/world/archive/), [find Skull Rock](http://127.0.0.1:4178/world/archive/?find=Skull%20Rock#lookup) or [look up Jumbo Rocks 14](http://127.0.0.1:4178/world/archive/?find=Jumbo%20Rocks%2014#lookup). It reads the same registers, asset catalogues and current campsite arrivals as the offline lookup.

## Find a trip, park, landmark or source

Run from the repository root. The [reader](lookup.py) works offline with Python 3.9 or later. A specific campsite or a live atlas check also uses the game's Node.js modules.

```sh
python3 -B geography/fieldwork/index/lookup.py
python3 -B geography/fieldwork/index/lookup.py "Singing Canyon"
python3 -B geography/fieldwork/index/lookup.py "Grand Staircase"
python3 -B geography/fieldwork/index/lookup.py "California Dreaming"
python3 -B geography/fieldwork/index/lookup.py "Skull Rock"
python3 -B geography/fieldwork/index/lookup.py "Jumbo Rocks" --site 14
python3 -B geography/fieldwork/index/lookup.py --source skull/roads32.json
python3 -B geography/fieldwork/index/lookup.py --regional-sources JOTR
python3 -B geography/fieldwork/index/lookup.py JOTR --files
python3 -B geography/fieldwork/index/lookup.py GRSM --json
```

Use a complete trip name such as [California Dreamin’](../california-dreamin/README.md) or its alias “California Dreaming” to see all four local races, their parks, study files and Explore areas in driving order. On an itinerary, `--files` lists shared sources once. `--json` keeps each stop’s full inventory. For a proposed itinerary use [scout](../../../docs/road-trips/scout.py).

A short result gives starting paths in each section. `--files` expands the study, build, runtime, verification and Game Guide paths. `--json` includes them as arrays and lists the matching gameplay packs in part order. Add `--pages` for the actual park-specific binary files referenced by the catalogues. Shared textures, cast, engine and audio are separate. The [asset index](../../../docs/assets.md) covers the rest of a release.

`--source` searches the regional and Joshua Tree registers, campsite references, Skull Rock albums and views, Cedar Mesa views and raster windows, Mojave photography, acquisitions, raster and point-cloud manifests, and the eleven tour route and terrain records. It also reads all campground survey, first-pass and source tables, the Geology Tour and corridor records, additional regional horizons and the source lists in each study manifest. Try a source ID, photographer, URL fragment or digest. CSV rows count from one **after** the header. Names referenced inside a source register can be names in an earlier survey cache. Use their published URL and credit. For inline citations, plans or per-feature notes, follow the study links.

`--regional-sources JOTR` returns the Joshua Tree rows from the shared `surveys.csv`. Substitute `OLYM` or `YOSE` for the other parks. The [selectors](catalog.json) use recorded source prefixes, named sightlines, elevation sheets, WorldCover tiles and extents of the existing USGS tile requests at each zoom. The ranges are [column minimum, column maximum, row minimum, row maximum]. They select existing records only. Each park also gets the common service metadata record. The checker flags unfamiliar and multiply assigned rows.

## Regional studies

[High Sierra](../high-sierra/README.md) covers Giant Forest, Cedar Grove, Cook’s Meadow and Tioga Pass. Search for `Tunnel Log`, `Roaring River Falls`, `Gaylor Lakes` or a source such as `LA4246`. [The game generator](../../../web/gpu/parks/high_sierra/README.md) distinguishes the original Yosemite circuit from the three new districts.

[Pacific Passage](../pacific-passage/README.md) follows the North Cascades Highway, the two steel bridges between Fidalgo and Whidbey, the farms and coast around Coupeville, and the Hall of Mosses. The [ferry](../../../web/gpu/parks/pacific_passage/crossing.py) is an interlude. Search OLYM for both the [Hoh study](../pacific-passage/maps/olympic.webp) and the [older Olympic region](../../explore/olym.md).

[Mojave Madness](../mojave/README.md) joins [Hidden Valley](joshua-tree.md#hidden-valley) to the three desert stages. Use `Mojave Madness` for the four clocks or `Mojave National Preserve` for Kelso Dunes alone.

[Canyon Country](../canyon-country/README.md) covers all four local clocks and one shared road network. Search for Castle Butte or Moki Dugway for the new VALL or MOKI study. Use VOGS for [the earlier Cedar Mesa work](../cedar-mesa/README.md). Both sets retain the original road and butte sources. For creek elevations and bridge roofs, see [the laser and bridge records](../canyon-country/data/openings.json).

[The Grand Staircase](../grand-staircase/README.md) joins the original Bryce Canyon race (BRCA) to a new Bryce Amphitheater visit (AMPH). The Hogback, Long Canyon and Burr Trail Switchbacks share a second field. Try `HOGB`, `LCYN` and `BURR`. See the [independent road check](../grand-staircase/data/checks.json), [29 viewpoints](../grand-staircase/profiles/sightlines.json) and [views down the Fold](../grand-staircase/profiles/reveal.json).

[California Dreamin’](../california-dreamin/README.md) includes the Bald Hills visit paired with the original REDW lap, the Mendocino Headlands circuit, Highway 1 to Point Sur and Mulholland to North Beach. Start with the [route register](../california-dreamin/profiles/options.json), [aerials](../california-dreamin/imagery/register.json), [source photographs](../california-dreamin/plates/README.md) and [playable exports](../../../web/gpu/parks/california/README.md).

[Grand Canyon Country](../grand-canyon-country/README.md) follows Walnut Canyon, Sunset Crater Volcano, Wupatki and Grand Canyon National Park. Try `WACA`, `SUCR`, `WUPA` and `GRCA`. The original Lava Flow circuit and the Bonito Explore district share the Sunset Crater entry. Search `--source AZ_GrandCanyonNP_1_2019` for the laser returns. The [regional layers](../grand-canyon-country/maps/layers.json) locate the imagery behind the routes. Use `Grand Canyon South Rim` or `Amboy South Rim` to distinguish the two rims.

[Big Bend](../big-bend/README.md) covers four Far West Texas stops and the roads between them. Look up `Big Bend`, `Sotol Vista` or source `36278241`. The [measured tunnel and bridge](../big-bend/data/laser.json) have separate road and ground profiles.

[Island Time](../island-time/README.md) covers three Hawaiʻi Island landscapes. Try `python3 -B docs/road-trips/scout.py "Kealakomo"` or `python3 -B geography/fieldwork/index/lookup.py --source 37108814` for the overlook turnout.

[Blue Ridge Run](../blue-ridge/README.md) covers Shenandoah, both Parkway stops and the Smokies. Use `python3 -B docs/road-trips/scout.py "Abbott Lake"` to find the lake survey and its ABBT entry by name. Use `python3 -B geography/fieldwork/index/lookup.py --source 5140182P0000000` to trace an inventory record back to the Linn Cove study.

The [study manifest](../blue-ridge/study.json) exposes place aliases and source lists. Each `registers` key is a path within the study. Give CSV files an empty array. For JSON objects list the sections whose children are records, with `/` between nested keys. Use `[""]` for the top level. A scalar section returns its value. Use `["features"]` for GeoJSON to index the IDs and properties without expanding every vertex. Search returns a record and its precise location. A study is independent of a game catalogue.

## Places with Explore

The catalogue code identifies a world. A road-trip stop can launch part of a world, and several starts can share it. The [trip menu](../../../apple/Platform/RoadTrips.swift), [stage entries](../../../apple/Platform/RoadSurvey.swift) and [game starts](../../../web/gpu/runtime/itineraries.js) resolve the differences. An atlas pin alone supplies neither precision survey coordinates nor evidence of a playable route.

| Place | Source and interpretation | Current game data |
|---|---|---|
| **JOTR** · Joshua Tree | [Full park guide](joshua-tree.md) · [Hidden Valley survey](../../README.md) · [regional records](../surveys.csv) | [Race](../../../web/gpu/bundles/JOTR.json) · [walk](../../../web/gpu/bundles/JOTR-walk.json) · [region](../../../web/gpu/bundles/JOTR-region.json) · [Skull Rock and Jumbo Rocks](../../../web/gpu/bundles/JOTR-skull.json) |
| **OLYM** · Olympic | [Hall of Mosses](../../tour/routes/OLYM.json) · [Hoh](../../explore/olym.md) · [Mora bridge](../../../web/gpu/parks/dickey.py) · [Sol Duc](../../../web/gpu/parks/solduc.py) · [Hurricane Ridge](../../../web/gpu/runtime/hurricane.js) · [Rialto](../../../web/gpu/runtime/headlands.js) | [Race](../../../web/gpu/bundles/OLYM.json) · [walk](../../../web/gpu/bundles/OLYM-walk.json) · [regional survey](../../../web/gpu/bundles/OLYM-region.json) |
| **YOSE** · Yosemite | [Cook’s Meadow](../../tour/routes/YOSE.json) · [valley walk](../../explore/yose.md) · [Wawona](../../../web/gpu/runtime/wawona.js) · [Glacier Point](../../../web/gpu/runtime/glacier.js) · [Mariposa](../../../web/gpu/runtime/mariposa.js) · [Tioga](../../../web/gpu/runtime/pass.js) | [Race](../../../web/gpu/bundles/YOSE.json) · [walk](../../../web/gpu/bundles/YOSE-walk.json) · [regional survey](../../../web/gpu/bundles/YOSE-region.json) |
| **AMPH** · Bryce Canyon | [Utah survey](../grand-staircase/README.md) · [Navajo Loop and alternatives](../grand-staircase/maps/bryce-canyon.geojson) · [production](../../../web/gpu/parks/staircase/README.md) | [Race BRCA](../../../web/gpu/bundles/BRCA.json) · [Explore](../../../web/gpu/bundles/AMPH-ridge.json) · [cameras](../../../web/gpu/parks/staircase/cameras.json) |
| **HOGB** · The Hogback | [Utah survey](../grand-staircase/README.md) · [The Hogback and alternatives](../grand-staircase/maps/hogback.geojson) · [production](../../../web/gpu/parks/staircase/README.md) | [Race and Explore](../../../web/gpu/bundles/HOGB-ridge.json) · [cameras](../../../web/gpu/parks/staircase/cameras.json) |
| **LCYN** · Long Canyon | [Utah survey](../grand-staircase/README.md) · [Long Canyon and alternatives](../grand-staircase/maps/long-canyon.geojson) · [production](../../../web/gpu/parks/staircase/README.md) | [Race and Explore](../../../web/gpu/bundles/LCYN-ridge.json) · [cameras](../../../web/gpu/parks/staircase/cameras.json) |
| **BURR** · Burr Trail Switchbacks | [Utah survey](../grand-staircase/README.md) · [Burr Trail Switchbacks and alternatives](../grand-staircase/maps/burr-trail-switchbacks.geojson) · [production](../../../web/gpu/parks/staircase/README.md) | [Race and Explore](../../../web/gpu/bundles/BURR-ridge.json) · [cameras](../../../web/gpu/parks/staircase/cameras.json) |
| **SEQU** · Sequoia National Park | [Study](../../../docs/road-trips/research/sequoia/brief.md) · [Sequoia](../high-sierra/maps/sequoia.webp) · [construction](../../../web/gpu/parks/high_sierra/README.md) |
| **KICA** · Kings Canyon National Park | [Study](../../../docs/road-trips/research/kings-canyon/brief.md) · [Kings Canyon](../high-sierra/maps/kings-canyon.webp) · [construction](../../../web/gpu/parks/high_sierra/README.md) |
| **TIOG** · Yosemite National Park · High Country | [Study](../../../docs/road-trips/research/tioga-pass/brief.md) · [Tioga Pass](../high-sierra/maps/tioga-pass.webp) · [construction](../../../web/gpu/parks/high_sierra/README.md) |
| **DIAB** · Ross Lake National Recreation Area | [Study](../../../docs/road-trips/research/diablo-lake/brief.md) · [reconstruction](../pacific-passage/maps/diablo-lake.webp) · [sources](../pacific-passage/README.md) | [Terrain and route](../../../web/gpu/bundles/DIAB-ridge.json) · [visits](../../../web/gpu/parks/pacific_passage/journeys.py) |
| **DECP** · Deception Pass State Park | [Study](../../../docs/road-trips/research/deception-pass/brief.md) · [reconstruction](../pacific-passage/maps/deception-pass.webp) · [sources](../pacific-passage/README.md) | [Terrain and route](../../../web/gpu/bundles/DECP-ridge.json) · [visits](../../../web/gpu/parks/pacific_passage/journeys.py) |
| **EBEY** · Ebey’s Landing National Historical Reserve | [Study](../../../docs/road-trips/research/ebeys-landing/brief.md) · [reconstruction](../pacific-passage/maps/ebeys-landing.webp) · [sources](../pacific-passage/README.md) | [Terrain and route](../../../web/gpu/bundles/EBEY-ridge.json) · [visits](../../../web/gpu/parks/pacific_passage/journeys.py) |
| **GOOS** · Goosenecks State Park | [Utah survey](../canyon-country/README.md) · [San Juan Rim and alternatives](../canyon-country/maps/goosenecks.geojson) · [production](../../../web/gpu/parks/canyon_country/README.md) | [Race and Explore](../../../web/gpu/bundles/GOOS-ridge.json) · [cameras](../../../web/gpu/parks/canyon_country/cameras.json) |
| **VALL** · Bears Ears National Monument | [Utah survey](../canyon-country/README.md) · [Valley of the Gods and alternatives](../canyon-country/maps/valley-of-the-gods.geojson) · [production](../../../web/gpu/parks/canyon_country/README.md) | [Race and Explore](../../../web/gpu/bundles/VALL-ridge.json) · [cameras](../../../web/gpu/parks/canyon_country/cameras.json) |
| **MOKI** · Cedar Mesa · UT 261 | [Utah survey](../canyon-country/README.md) · [Moki Dugway and alternatives](../canyon-country/maps/moki-dugway.geojson) · [production](../../../web/gpu/parks/canyon_country/README.md) | [Race and Explore](../../../web/gpu/bundles/MOKI-ridge.json) · [cameras](../../../web/gpu/parks/canyon_country/cameras.json) |
| **NABR** · Natural Bridges National Monument | [Utah survey](../canyon-country/README.md) · [Bridge View Drive and alternatives](../canyon-country/maps/natural-bridges.geojson) · [production](../../../web/gpu/parks/canyon_country/README.md) | [Race and Explore](../../../web/gpu/bundles/NABR-ridge.json) · [cameras](../../../web/gpu/parks/canyon_country/cameras.json) |
| **VOGS** · Cedar Mesa | [Moki Dugway, Muley Point and Valley of the Gods](../cedar-mesa/README.md) · [roads](../cedar-mesa/roads.json) · [photography](../cedar-mesa/views.json) · [cameras](../cedar-mesa/cameras.json) · [build](../../../web/gpu/parks/cedar/README.md) | [Terrain and road grades](../../../web/gpu/bundles/VOGS-region.json) · [directed legs](../../../web/gpu/runtime/mesa.js) · ten Explore drives, no timed race |
| **AMBO** · Amboy Crater | [Route 66, access road, trail and cone](../mojave/amboy/README.md) · [survey](../mojave/amboy/fieldmap.webp) | [Stage](../../../web/gpu/bundles/AMBO.json) · [region](../../../web/gpu/bundles/AMBO-region.json) |
| **KELS** · Kelso Dunes | [Gravel road and dune crest](../mojave/kelso/README.md) · [survey](../mojave/kelso/fieldmap.webp) | [Stage](../../../web/gpu/bundles/KELS.json) · [region](../../../web/gpu/bundles/KELS-region.json) |
| **ARTD** · Artists Drive | [Through lane, Palette spur and Desolation Canyon](../mojave/artists/README.md) · [survey](../mojave/artists/fieldmap.webp) | [Stage](../../../web/gpu/bundles/ARTD.json) · [region](../../../web/gpu/bundles/ARTD-region.json) |
| **BOQU** · Boquillas Canyon | [Survey and alternatives](../big-bend/maps/boquillas-canyon.webp) · [brief](../../../docs/road-trips/research/boquillas-canyon/brief.md) | [Canyon road and Explore](../../../web/gpu/bundles/BOQU-ridge.json) · [local book](http://127.0.0.1:4178/world/courses/boqu/) |
| **CHIS** · Chisos Basin | [Survey and alternatives](../big-bend/maps/chisos-basin.webp) · [brief](../../../docs/road-trips/research/chisos-basin/brief.md) | [Panther Pass and Explore](../../../web/gpu/bundles/CHIS-ridge.json) · [local book](http://127.0.0.1:4178/world/courses/chis/) |
| **ROSS** · Ross Maxwell Scenic Drive | [Survey and alternatives](../big-bend/maps/ross-maxwell.webp) · [brief](../../../docs/road-trips/research/ross-maxwell/brief.md) | [Sotol descent and Explore](../../../web/gpu/bundles/ROSS-ridge.json) · [local book](http://127.0.0.1:4178/world/courses/ross/) |
| **ELEN** · Santa Elena Canyon | [Survey and alternatives](../big-bend/maps/santa-elena-canyon.webp) · [brief](../../../docs/road-trips/research/santa-elena-canyon/brief.md) | [River bends and Explore](../../../web/gpu/bundles/ELEN-ridge.json) · [local book](http://127.0.0.1:4178/world/courses/elen/) |
| **SHEN** · Skyline Drive | [Marys Rock and high crest](../blue-ridge/skyline/README.md) · [portal](../blue-ridge/skyline/portal.csv) | [Uphill race and 9 starts](../../../web/gpu/bundles/SHEN-ridge.json) |
| **ABBT** · Peaks of Otter | [Abbott Lake and Fallingwater](../blue-ridge/parkway/peaks-of-otter.md) · [shore](../blue-ridge/orthos/abbott-plan.jpg) | [Lake circuit and 8 starts](../../../web/gpu/bundles/ABBT-ridge.json) |
| **LINN** · Linn Cove | [Viaduct and Pilot Ridge](../blue-ridge/parkway/linn-cove-viaduct.md) · [laser sections](../blue-ridge/deck/sections.csv) | [Viaduct race and 7 starts](../../../web/gpu/bundles/LINN-ridge.json) |
| **GRSM** · Great Smoky Mountains · **SMKY** in Explore | [Race sources](../../tour/routes/GRSM.json) · [line](../../tour/routes/GRSM.geojson) · [grid](../../tour/terrain/GRSM/info.json) · [Sugarlands, Roaring Fork and Cades Cove](../blue-ridge/smokies/README.md) | [Chart](../../tour/charts/GRSM-line.csv) · [Fighting Creek race](../../../web/gpu/bundles/GRSM.json) · [14 starts](../../../web/gpu/bundles/SMKY-ridge.json) |

**Island Time.** Look up `AKAK` or `Honomū` for the waterfall loop, town and climb, `HILO` for the gardens and island landing, `HAVO` for Kīlauea and `COCR` for the coastal descent. [The four builds](../../../web/gpu/parks/island_time/README.md) share [a field record](../island-time/README.md). Compare [the measured plans](../island-time/profiles/options.json) with the [line, surface ties and departures](../../../web/gpu/parks/island_time/voyage.py) and [game cameras](../../../web/gpu/parks/island_time/cameras.json). Both volcano codes reference the same landscape. Their races, quests and starting points are distinct.

**Blue Ridge.** [The construction record](../../../web/gpu/parks/blue_ridge/README.md) gives the exact local limits and geometry of each visit. Keep the timed Fighting Creek circuit separate from the newer Sugarlands terrain. Use [the itinerary](../../../web/gpu/parks/blue_ridge/itinerary.py) to recover a stop, tie, grade, guide or course start and [the cameras](../../../web/gpu/parks/blue_ridge/cameras.json) to repeat the game views.

**Three large park surveys.** [Source IDs](../surveys.csv) identify the requests for JOTR, OLYM and YOSE. Use the [grid reader](../../regions/README.md) for the measured surface, the [insets](../../../web/gpu/parks/prospect.py) for local relief and the [runtime](../../../web/gpu/runtime/land.js) for the final treatment. The [original local areas](../../explore/README.md) also have their own paths, contacts and vegetation. [Mac staging](../../../apple/Tools/stage_explore.py) reads the three original walks. [Regional atlas staging](../../../apple/Tools/stage_atlas.mjs) lists the five streamed worlds used by that map. Check what the current menu actually opens before describing a larger survey as playable.

**Desert districts.** The [Cedar Mesa raster record](../cedar-mesa/rasters.json) identifies the near and horizon windows. The three [Mojave studies](../mojave/README.md) keep separate envelopes. The [source queries](../mojave/sources.json), [raster windows](../mojave/rasters.json), [laser tiles](../mojave/point-clouds.json) and [photo observations](../mojave/photo-register.csv) support all three. Compare their [field measurements](../mojave/measurements.md) with the [adapted lines](../../../web/gpu/parks/mojave/desert_lines.py), [timing and runoff](../../../web/gpu/parks/mojave/desert_stage.py) and [reason for each change](../../../web/gpu/parks/mojave/README.md). Survey stations and timed distances differ. No road connects the separate playable windows.

## Other playable races

A regional race file can predate an Explore proposal for the same park. It only proves the extent of that circuit. For the [tour courses](../../tour/README.md), each route JSON records the ordered source features, cuts, visual references and design notes. The matching GeoJSON retains the selected line. Grid metadata records the exact service requests and sampling. Compare the chart with the source in both directions using [fit.py](../../tour/fit.py). [Atlas](../../../atlas/) holds the original generated resources.

| Race | Evidence and grid | Adjusted route and package |
|---|---|---|

| **ACAD** · Acadia · Great Head Trail | [Sources](../../tour/routes/ACAD.json) · [line](../../tour/routes/ACAD.geojson) · [grid](../../tour/terrain/ACAD/info.json) | [Chart](../../tour/charts/ACAD-line.csv) · [race](../../../web/gpu/bundles/ACAD.json) |
| **LAVO** · Lassen Volcanic · Lily Pond and Reflection Lake trails | [Sources](../../tour/routes/LAVO.json) · [line](../../tour/routes/LAVO.geojson) · [grid](../../tour/terrain/LAVO/info.json) | [Chart](../../tour/charts/LAVO-line.csv) · [race](../../../web/gpu/bundles/LAVO.json) |
| **MORA** · Mount Rainier · Nisqually Vista Trail | [Sources](../../tour/routes/MORA.json) · [line](../../tour/routes/MORA.geojson) · [grid](../../tour/terrain/MORA/info.json) | [Chart](../../tour/charts/MORA-line.csv) · [race](../../../web/gpu/bundles/MORA.json) |
| **REDW** · Redwood · Lady Bird Johnson Grove Trail | [Sources](../../tour/routes/REDW.json) · [line](../../tour/routes/REDW.geojson) · [grid](../../tour/terrain/REDW/info.json) | [Chart](../../tour/charts/REDW-line.csv) · [race](../../../web/gpu/bundles/REDW.json) |
| **ROMO** · Rocky Mountain · Bear Lake Loop Trail | [Sources](../../tour/routes/ROMO.json) · [line](../../tour/routes/ROMO.geojson) · [grid](../../tour/terrain/ROMO/info.json) | [Chart](../../tour/charts/ROMO-line.csv) · [race](../../../web/gpu/bundles/ROMO.json) |
| **SUCR** · Sunset Crater Volcano · Lava Flow Trail | [Sources](../../tour/routes/SUCR.json) · [line](../../tour/routes/SUCR.geojson) · [grid](../../tour/terrain/SUCR/info.json) | [Chart](../../tour/charts/SUCR-line.csv) · [race](../../../web/gpu/bundles/SUCR.json) |
| **WHSA** · White Sands · Dune Life Nature Trail | [Sources](../../tour/routes/WHSA.json) · [line](../../tour/routes/WHSA.geojson) · [grid](../../tour/terrain/WHSA/info.json) | [Chart](../../tour/charts/WHSA-line.csv) · [race](../../../web/gpu/bundles/WHSA.json) |
| **YELL** · Yellowstone · Mud Volcano Trail | [Sources](../../tour/routes/YELL.json) · [line](../../tour/routes/YELL.geojson) · [grid](../../tour/terrain/YELL/info.json) | [Chart](../../tour/charts/YELL-line.csv) · [race](../../../web/gpu/bundles/YELL.json) |

## National and local maps

The [road map sources](../../../apple/Tools/roadmap/README.md) connect the state outlines, elevation tiles, checksums and generator to the Mac [map artwork](../../../apple/Platform/RoadMapArt.swift) and [relief](../../../apple/Renderer/RoadRelief.metal). Compare the [Mac survey notes](../../../apple/PARK_DATA.md) and [Mojave preview](../../../apple/Platform/RoadSurveyView.swift) with the [Game Guide map register](../../../game-guide/measurements/atlas.json). At Skull Rock, [Mac mesh extraction](../../../apple/Geometry/SkullRockMesh.swift) explains how the [playable view](../../../game-guide/assets/places/skul-drive.webp) uses the model.

## Which version is recoverable?

- **Original observations.** Retain agency IDs, exact query or bounds, sampling, dates, credits and the digest of the bytes actually read. A window, a crop and a full source file may have different hashes. Where only a link survives, future retrieval can return different content. Respect [source-specific reuse terms](../../../web/gpu/parks/sources.md). Keep private and reference-only pixels, point-cloud caches and routine review captures out of Git.
- **Selected measurements and authored changes.** Together the trace, observed controls, edited line, meshes, placements and build scripts explain the interpretation. Distinguish a historical fit from a final control and both from a kart route. Follow the [terrain guide](../../../docs/park-terrain.md) for local frames, movement and acceptance checks. These locations describe fictional gameplay, never visitor access.
- **Exact game output.** Use the [locked files](../../../web/gpu/asset-lock.json), [GPU catalogues](../../../web/gpu/bundles/README.md), [support files](../../../web/gpu/support/README.md) and [paired runtime](../../../web/gpu/runtime/) from one commit. Read the [local Game Guide](../../../game-guide/README.md) for the Mac captures and [map and photo credits](../../../game-guide/WORLD.md). Regenerating from a current online service is a new study.

## Check or extend the archive

```sh
python3 -B geography/fieldwork/index/lookup.py --check --atlas
python3 -B web/gpu/assetio.py verify --tracked
```

The first command checks the [catalog](catalog.json), links in this folder, declared study and construction paths, regional register IDs, per-catalogue fingerprints, page sizes and support paths. `--atlas` also builds the in-memory Joshua Tree map and checks its named starts and campground IDs. Omit that flag if Node.js is unavailable. The second command uses the project's full verifier with Python 3.11+ for content hashes and Git tracking.

For a new study, add it to the [field records](../README.md) and link its scope, evidence and limits from the corresponding trip brief. Add a playable place to `parks` here once its catalogues exist. Reuse a `groups` entry for a shared pipeline. Patterns are relative to the repository root. `{code}`, `{lower}` and `{area}` resolve to the asset code, its lowercase form and a named study folder. `topics` describe the Joshua Tree studies. A campground uses the same `camp` key as the atlas. Extend the audit scope when adding a new family. Keep file history intact with `git log --follow -- path/to/file`.
