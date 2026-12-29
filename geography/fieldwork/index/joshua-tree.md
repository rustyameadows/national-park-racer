# Joshua Tree

[All parks](README.md) · [Hidden Valley](#hidden-valley) · [Regional terrain](#regional-terrain) · [Gates and drives](#gates-and-drives) · [Skull Rock](#skull-rock) · [Campgrounds](#campgrounds) · [Check a change](#check-a-change)

`JOTR` includes a race, an original Explore area, regional terrain and the Skull Rock insert. The map also contains 25 starts and 517 campsite labels across nine campgrounds. Pick the feature first. The source for the route, the visual model and the final point of contact may live in different files.

```sh
python3 -B geography/fieldwork/index/lookup.py JOTR --files
python3 -B geography/fieldwork/index/lookup.py "West Entrance" --json
python3 -B geography/fieldwork/index/lookup.py "Jumbo Rocks" --site 14
python3 -B geography/fieldwork/index/lookup.py --source 53371995375
python3 -B geography/fieldwork/index/lookup.py --regional-sources JOTR
```

## Source records

| Question | Open first | How to use it |
|---|---|---|
| Which map and elevation requests covered the park? | [Three-park register](../surveys.csv) · [query definitions](../../../web/gpu/parks/region.py) | `--regional-sources JOTR` selects 498 Joshua Tree requests plus one shared service record. It includes 19 source queries, four regional elevation tiles, one WorldCover tile, regional imagery and 54 named detail requests. A recorded query can return no features. Check the retained vectors. |
| Which local photos, plans, terrain samples and laser tiles were consulted? | [Joshua Tree register](../joshua-tree/sources.csv) · [use and credits](../../../web/gpu/parks/sources.md) | The 678 entries group into `joshua/` (322), `camps/` (297), `landmarks/` (45) and `skull/` (14). The prefix belongs to the research cache. Use the URL, byte count and digest to identify a response. |
| Which sample was used for the race or walk? | [Trail](../../hidden-valley.geojson) · [local DEM](../../dem/hidden.json) · [wider DEM](../../dem/jtree.json) · [distant terrain](../../far/sources.json) · [aerial windows](../../ortho/naip.json) | Keep the selected geometry, height datum and pixel centre convention. Regenerating the local arrays needs external rasters. The game already contains the derived data. |
| What did the driver actually see? | [Game terrain and contacts](../../../web/gpu/bundles/README.md) · [recorded views](../../../game-guide/WORLD.md) · [measurement and photo credits](../../../game-guide/measurements/sources.json) | The [photographs and Mac comparisons](http://127.0.0.1:4178/world/real-places/) reproduce selected views. Use the source ID and pose to review a change. |

A URL alone establishes neither availability nor permission to republish. The laser downloads, individual working rasters and research albums generally stay outside Git. Preserve the creator, stated terms, date and conflicting interpretations. The [register guide](../README.md) explains how to read source IDs and sparse downloads. The [source credits](../../../web/gpu/parks/sources.md#geography) include the attribution for modified ESA WorldCover data. All map positions are for this fictional game.

## Hidden Valley

**Course.** [NPS trail 32593](../../README.md) supplies the loop from the fork, points 0–386 of the second line. Its selected 1,366.84 m trace became a 1,315.54 m graded centreline. Compare the [main chart](../../line.csv) with the [sand lane](../../sand.csv) and [wind lane](../../jump.csv). The two extra lines share progress with the main circuit and their chart heights precede final banking and lift. [Race geometry](../../trace.py), [terrain](../../terrain.py), [rock placement](../../rocks.py), [vegetation](../../trees.py) and [long views](../../far/build.py) explain the baked data. [The aerial overlay](http://127.0.0.1:4178/world/real-places/#from-a-trail-to-a-circuit) shows why the branches matter.

**Explore.** Use the [five original views and their bearings](../../explore/jotr.md), [connecting footpaths](../../explore/JOTR-connections.json), [roads](../../explore/JOTR-roadway.json), [canopy builder](../../explore/jotr.py) and [granite and desert pass](../../explore/desert.py). The local walk omits the race shortcut's added rock pile. [Surface definitions](../../explore/surfaces.json) and [Lost & Found](../../explore/lost-found.md) refer to the free-roam area. The exported [path](../../../explore/JOTR_path.dat), [field](../../../explore/JOTR_field.dat) and [finds](../../../explore/JOTR_finds.dat) are distinct from the root race data. Hidden Valley Campground has its own road-fork arrival.

## Regional terrain

Use [NAD83 UTM zone 11N, EPSG 26911](../../../web/gpu/parks/region.py). In metres, `X = E − 576500`, `Z = 3764100 − N` and `Y = H − 1270`. Check whether a table carries absolute NAVD88 height or a local offset before subtracting. Convert to the 1.62 game scale once at the relevant boundary. Bearings measured clockwise from grid north differ from the `cwFromEast` angles in some furniture studies.

| Layer | Editable evidence and construction | What to inspect |
|---|---|---|
| Roads, trails, water and boundary | [Public vectors](../../../web/gpu/parks/source.py) · [transport and elevation requests](../../../web/gpu/parks/survey_sources.py) · [boundary rings](../../../web/gpu/parks/basin.py) | [Regional package](../../../web/gpu/bundles/JOTR-region.json) and [road adjustments](../../../web/gpu/runtime/land.js). Keep holes, overlaps, missing segments and conflicting agency lines visible. |
| Ground and distance | [Elevation resampling](../../../web/gpu/parks/relief.py) · [packer](../../../web/gpu/parks/pack.py) · [grid reader](../../regions/README.md) | Native 1/3 arc-second elevation feeds an 8 m regional lattice with 32 m and 128 m distant tiers. Local overlays can change the rendered road. A finer mesh adds no new measurement. |
| Cover and plants | [WorldCover](../../../web/gpu/parks/cover.py) · [ortho tiles](../../../web/gpu/parks/orthos.py) · [sample plots](../../../web/gpu/parks/stands.py) · [stand data](../../../web/gpu/bundles/JOTR-stands.json) | [Canopy and stone placements](../../../web/gpu/runtime/understory.js) combine habitat and authored choices. Read the [yuccas](../../../web/gpu/parks/yucca.py), [shrubs](../../../web/gpu/parks/grama.py), [Colorado Desert plants](../../../web/gpu/parks/arroyo.py) and [spring studies](../../../web/gpu/parks/spring.py) separately. |
| Landmarks | [Local relief windows](../../../web/gpu/parks/prospect.py) · [retained grids](../../../web/gpu/parks/keys/) · [model library](../../../web/gpu/parks/nursery.py) · [kit](../../../web/gpu/bundles/JOTR-kit.json) | Check the silhouette, gap under a cap and wheel contact independently. The [extra rock surface](../../../web/gpu/runtime/stone-contacts.js) and [terrain worker](../../../web/gpu/runtime/contours.js) affect how a kart crosses the scene. |
| Starts and guides | [Named starts](../../../web/gpu/runtime/itineraries.js) · [route pieces](../../../web/gpu/runtime/waypoints.js) · [drives](../../../web/gpu/runtime/drives.js) | Inspect the starting heading and road under the driver. [Map staging](../../../apple/Tools/stage_atlas.mjs) builds the Mac atlas from the same edited network. |

## Gates and drives

[Entrance notes](../joshua-tree/entrances.md) explain direction, structures and historical changes. [Corridor observations](../joshua-tree/corridor.md) tie signs, terrain and skyline to photographs. The [station folder](../joshua-tree/stations/) holds the measured positions and camera fits. A proposed plaza plan and a later photograph can describe different dates.

| Location | Measurements and references | Edited result |
|---|---|---|
| West Entrance | [Camera](../joshua-tree/stations/west-fit.json) · [profiles](../joshua-tree/stations/west-profile.json) · [plaza ridges](../joshua-tree/stations/plaza-ridges.json) | [Sign and road](../../../web/gpu/runtime/arrivals.js) · [plaza](../../../web/gpu/runtime/forecourt.js). Keep the monument and later fee area separate. |
| North Entrance | [Camera](../joshua-tree/stations/north-fit.json) · [profile](../joshua-tree/stations/north-profile.json) · [approach grade](../joshua-tree/stations/approach-heights.json) | [Entrance buildings](../../../web/gpu/parks/quarters.py) · [gables](../../../web/gpu/parks/gables.py). One narrow building sits on a planted island. |
| South Entrance | [Camera](../joshua-tree/stations/south-fit.json) · [ridges](../joshua-tree/stations/south-lines.json) · [aprons](../joshua-tree/stations/walls-aprons.json) | [Paired signs](../../../web/gpu/parks/mission.py) · [Bajada and Contact Mine shelters](../../../web/gpu/parks/waysides.py) · [planting](../../../web/gpu/runtime/april.js). The south threshold is open between signs. |
| Park Boulevard, both approaches | [Drive controls](../joshua-tree/stations/guides/corridor.json) · [Sheep Pass](../joshua-tree/stations/guides/sheep.json) · [Geology Tour trace](../joshua-tree/stations/geology.json) | [Intersection Rock](../../../web/gpu/parks/intersection.py) · [boulders](../../../web/gpu/runtime/boulevard.js) · [Ryan Ranch](../../../web/gpu/parks/ranch.py) · [turnouts](../../../web/gpu/runtime/pullouts.js). The Geology Tour study ends at the image edge. |
| Keys View Road and overlook | [Evidence](../../../web/gpu/parks/sources.md#keys-view) · [490 m window](../../../web/gpu/parks/keys/lookout.gz) · [skyline](../../../web/gpu/parks/keys/skyline.gz) · [valley](../../../web/gpu/parks/keys/valley.gz) | [Traced path](../../../web/gpu/runtime/keys.js). The valley lights and field colours serve a distant view. |
| Pinto Basin, Cholla and Cottonwood Springs | [Plant and boardwalk sources](../../../web/gpu/parks/sources.md#cholla-cactus-garden) · [460 m window](../../../web/gpu/parks/keys/garden.gz) | [Garden placement](../../../web/gpu/runtime/garden.js) · [cholla forms](../../../web/gpu/parks/teddybear.py). Cactus growth and path width reflect artistic choices. |
| Twin Tanks, Arch Rock and Heart Rock | [Source views](../../../web/gpu/parks/sources.md#twin-tanks-arch-rock-and-heart-rock) · [1,270 m window](../../../web/gpu/parks/keys/twin.gz) | [Trail and spur](../../../web/gpu/runtime/twin.js) · [arch geometry](../../../web/gpu/parks/span.py) · [trailhead buildings](../../../web/gpu/parks/twin.py). The two Twin Tanks images in the Skull Rock album are excluded there. |

## Skull Rock

**Recover the reference.** Match names and photographer credits in the [42-frame register](../joshua-tree/skull-rock/album.csv), [five poses](../joshua-tree/skull-rock/views.csv) and [context links](../joshua-tree/skull-rock/context.csv). The face is photo `53371995375` and the fork is `51125932218`. The [recorded pair](../../../game-guide/measurements/sources.json) and [Mac capture recipe](../../../game-guide/WORLD.md) preserve the source of each comparison. Camera yaw and pitch use radians, vertical field of view uses degrees, and the estimated eye sits above local ground.

**Match the terrain.** [Site inputs](../../../web/gpu/parks/skull/geo/) include `relief.npz` and two selective vector inputs. [The reader](../../../web/gpu/parks/skull/src/atlas.py) uses E 586820, N 3762300. The [insert origin](../../../web/gpu/bundles/JOTR-skull.json) is `[10320, 46, 1800]` in regional X, Y, Z metres. The face pose at local X 6.54, Z −24.57 becomes regional X 10326.54, Z 1775.43. The height offset is already in the transform.

**Check which bytes survived.** At this revision the [road file](../../../web/gpu/parks/skull/geo/roads32.json) matches the 45,102-byte `skull/roads32.json` record. The [trail file](../../../web/gpu/parks/skull/geo/trails.json) is a 35,762-byte selection of features 32622 and 32648. Its [request](../../../web/gpu/parks/skull/geo/trails.json.url) fetched a 4,744,959-byte park-wide response, whose digest is recorded against `skull/trails.json`. Compare the selected IDs and the source digest separately.

**Follow the build.** The [authored brow and hollows](../../../web/gpu/parks/skull/art/skull.cpp), [stone, garden and yard layouts](../../../web/gpu/parks/skull/art/), [route edits](../../../web/gpu/parks/skull/src/journey.py) and [ground](../../../web/gpu/parks/skull/src/ground.py) converge in the [site bake](../../../web/gpu/parks/skull/bake.py). It also reads the Jumbo survey controls. [Riding surfaces](../../../web/gpu/parks/skull/src/ride.py) supply a 0.5 m bed and a separate sparse 0.25 m rock-top layer. The [packer](../../../web/gpu/parks/formation.py) and [runtime insert](../../../web/gpu/runtime/formation.js) keep the site aligned at the boundary. Compare [the whole insert](../../../web/gpu/inspection.md#the-complete-skull-rock-and-jumbo-rocks-insert) and the [Mac ground queries](../../../apple/World/SkullRockGround.swift). A single height field cannot resolve everything above the trail.

## Campgrounds

Start with the [nine camp plans and inventories](../joshua-tree/camps/sources/sources.csv). The [survey guide](../joshua-tree/camps/README.md) explains the 204 files in [survey](../joshua-tree/camps/survey/), [earlier estimates](../joshua-tree/camps/first-pass/) and [supporting studies](../joshua-tree/camps/sources/). A tour of the evidence for one site can use several independent keys.

1. **Identity.** [RIDB labels](../joshua-tree/camps/survey/ridb-all.csv), [field observations](../joshua-tree/camps/sources/field-images.json), [NPS image credits](../joshua-tree/camps/sources/nps-images.json) and the [1,204 Recreation.gov frame records](../joshua-tree/camps/survey/rec-photos-all.csv) describe different subsets. The frame register includes repeated images. An absent reservation row says little about the game.
2. **Position.** Compare the [69 survey sources](../joshua-tree/camps/survey/survey-all.csv), dated plan, matching camera, point returns, crests, fittings and approach surfaces. Retain the confidence of each item. A numbered sign can be identified more confidently than an obscured grill.
3. **Play.** [Authored fittings](../../../web/gpu/parks/campgrounds.py), [camp model notes](../../../web/gpu/parks/campgrounds.md), [positions](../../../web/gpu/runtime/camp-map.js), [roads](../../../web/gpu/runtime/camp-roads.js), [pull-ins](../../../web/gpu/runtime/camp-bays.js), [site selection](../../../web/gpu/runtime/camp-index.js) and [Mac map](../../../apple/Platform/RegionAtlas.swift) together determine how a visitor gets there.

| Camp · atlas IDs | Starting studies | What changes the interpretation |
|---|---|---|
| [Hidden Valley](../joshua-tree/camps/survey/numbered-hidden.csv) · 44 | [Day use](../joshua-tree/camps/survey/hidden-day-use.csv) · [station](../joshua-tree/camps/survey/hidden-station-controls.csv) · [west loop](../../../web/gpu/runtime/camp-hidden.js) | The numbered plan skips 4. The campground, picnic area and nature trail have different arrivals. |
| [Belle](../joshua-tree/camps/survey/numbered-belle.csv) · 18 | [Stack](../joshua-tree/camps/survey/belle-stack.csv) · [fittings](../joshua-tree/camps/survey/belle-fixtures.csv) · [camp geometry](../../../web/gpu/runtime/camp-belle.js) | Keep the hollow beneath the block visible and the grill distinct from the ring. |
| [White Tank](../joshua-tree/camps/survey/numbered-white.csv) · 15 | [Fixtures](../joshua-tree/camps/survey/white-fixtures.csv) · [wall](../../../web/gpu/runtime/camp-white.js) | Preserve the change from asphalt to gravel and the gap between granite faces. |
| [Ryan](../joshua-tree/camps/survey/numbered-ryan.csv) · 32 | [Horse and bike areas](../joshua-tree/camps/survey/ryan-horse-bike.csv) · [ridges](../joshua-tree/camps/survey/ryhill-peaks.json) · [north shoulder](../../../web/gpu/runtime/camp-ryan.js) | The map labels site 32 as the bike camp. |
| [Black Rock](../../../web/gpu/parks/black-rock.md) · 99 | [Tables](../joshua-tree/camps/survey/br-numbered.csv) · [east](../joshua-tree/camps/survey/br-numbered-east.csv) · [nature centre](../joshua-tree/camps/survey/br-center.json) · [horse yard](../joshua-tree/camps/survey/br-horse.json) | The horse camp has a separate start. The common yard does not add individually numbered atlas sites. |
| [Indian Cove](../joshua-tree/camps/survey/numbered-indian.csv) · 114 | [Tables](../joshua-tree/camps/survey/indian-tables.csv) · [amphitheatre](../joshua-tree/camps/survey/theater-access.json) · [west mouth](../../../web/gpu/runtime/camp-cove.js) | At walk-ins 100 and 101, uncertain table ownership makes the numbered posts better labels. |
| [Cottonwood](../joshua-tree/camps/cottonwood.md) · 65 | [62 loop positions](../joshua-tree/camps/survey/cotton-crosswalk-v2.csv) · [group cameras](../joshua-tree/camps/survey/cotton-match-cameras.csv) · [roofs](../joshua-tree/camps/survey/cotton-match-roofs.csv) · [placement](../../../web/gpu/runtime/cottonwood.js) | A22 is the host. The three group sites have a separate shelter study. Match G2 using its camera's own lens and roll. |
| [Sheep Pass](../joshua-tree/camps/survey/sheep-tables.csv) · 6 | [Cooking fixtures](../joshua-tree/camps/survey/sheep-cooking.csv) · [arrival cameras](../joshua-tree/camps/survey/sheep-access-cameras.csv) · [roadside controls](../joshua-tree/stations/guides/sheep.json) | One group ID can represent several tables. `G3` in the game corresponds to group `3` in the survey. |
| [Jumbo Rocks](../joshua-tree/camps/jumbo.md) · 124 | [Third crosswalk](../joshua-tree/camps/survey/jumbo-crosswalk-v3.csv) · [roads](../joshua-tree/camps/survey/jumbo-roads-final.json) · [models and registration](../../../web/gpu/parks/skull/src/plots.py) | Use the third crosswalk for assignments and retain the second as history. The formation and the regional atlas both consume this data. |

**Jumbo Rocks 14.** The [site register](../joshua-tree/camps/survey/jumbo-crosswalk-v3.csv) puts the reservation pin at (9848.99, 2452.12), the post at (9852.93, 2447.95) and the table at (9841.75, 2511.48). The table lies about 65 m from the post. The map labels the table. [The lane resolver](../../../web/gpu/runtime/camp-index.js) places the kart on the road at about (9853.83, 2436.91), 75.54 m from that label. The live `--site 14` command returns those last two positions, heading in radians and the matching historical rows, including their confidence notes. It joins on explicit site IDs. A nearby camera, rock or shared structure may instead use a view ID. Read the companion files for that camp.

## Check a change

Use [the game reader](../../../web/gpu/inspection.md), [six catalogues](../../../web/gpu/bundles/README.md) and [four Joshua Tree support packs](../../../web/gpu/support/index.json) at one revision. `JOTRplay` contains the race data. `JOTRfield`, `JOTRlanding` and `JOTRfloor` describe the original Explore area. The regional roads, inserts and contacts add their own surfaces. The [native region bridge](../../../apple/Tools/bundle_region.py) and [ground reader](../../../apple/World/RegionContact.swift) carry the placement and contact logic to the Mac.

```sh
python3 -B geography/fieldwork/index/lookup.py --check --atlas
node web/gpu/tests/terrain.mjs web/gpu/bundles
```

The first command compares the current atlas with the historical **IDs**, without treating first-pass positions as final. The second exercises roads, seams, foliage, terrain contacts, [campgrounds](../../../web/gpu/tests/campgrounds.mjs) and [Jumbo Rocks](../../../web/gpu/tests/jumbo.mjs). For a changed world, also run the [asset checks](../../../docs/assets.md), [native contact tests](../../../apple/Tests/test-region-contacts.sh) and [atlas tests](../../../apple/Tests/test-atlas.sh). Compare the same turn forward and backward, the ground at the landing, the nearby unchanged area and the far skyline.
