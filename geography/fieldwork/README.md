# Park field records

**[Browse the research archive](index/README.md)** · [Joshua Tree, from fieldwork to the game](index/joshua-tree.md) · [Find a destination](../../docs/road-trips/field-guide.md)

From the repo root, run `python3 -B docs/road-trips/scout.py "Blue Ridge"` for proposed and playable work, or `python3 -B geography/fieldwork/index/lookup.py "Jumbo Rocks" --site 14` for a specific record.

[Research a new place](../../docs/road-trips/field-guide.md) · [How we turn references into playable terrain](../../docs/park-terrain.md) · [The maps in the game](../regions/README.md) · [Sources and credits](../../web/gpu/parks/sources.md)

Use this directory to check a placement or plan a revision. **The playable world lives in [the shared bundles](../../web/gpu/bundles/README.md) and [the corresponding runtime](../../web/gpu/runtime/).** Evidence can lead a model update. A point being listed here doesn't mean it has already been built.

| Looking for | Start here |
|---|---|
| [High Sierra](high-sierra/README.md) | [Three playable districts](../../web/gpu/parks/high_sierra/README.md), [three parks and four local races](../../docs/road-trips/research/trip/high-sierra/brief.md), [Giant Forest laser survey](high-sierra/maps/giant-forest.webp), [bridges](high-sierra/data/spans.json), [16 streams and ten lakes](high-sierra/data/channels.json), [horizon tests](high-sierra/profiles/rims.json), [source register](high-sierra/study.json) and [credits](high-sierra/plates/README.md) |
| [Pacific Passage](pacific-passage/README.md) | [Four Washington studies](../../docs/road-trips/research/trip/pacific-passage/brief.md), [bridges and dam](pacific-passage/data/spans.json), [race and alternate alignments](pacific-passage/maps/), [photos and credits](pacific-passage/plates/README.md), [untimed crossing](../../web/gpu/parks/pacific_passage/crossing.py) and [game build](../../web/gpu/parks/pacific_passage/README.md) |
| [Canyon Country](canyon-country/README.md) | [Southern Utah trip](../../docs/road-trips/research/trip/canyon-country/brief.md), [playable terrain and cameras](../../web/gpu/parks/canyon_country/README.md), [San Juan River](canyon-country/data/water.json), [Valley of the Gods and Moki Dugway](canyon-country/profiles/reveal.json), [three natural bridge surveys](canyon-country/data/openings.json), [road network](canyon-country/maps/network.geojson), [photographs](canyon-country/plates/README.md) |
| [The Grand Staircase](grand-staircase/README.md) | [Utah trip](../../docs/road-trips/research/trip/grand-staircase/brief.md), [source register](grand-staircase/study.json), [all routes](grand-staircase/maps/network.geojson), [views through the Fold](grand-staircase/profiles/reveal.json), [plates](grand-staircase/plates/README.md). Bryce Canyon, Grand Staircase–Escalante and Capitol Reef. Four local courses and nine alternate lines. |
| [California Dreamin’](california-dreamin/README.md) | [Pacific coast sources](california-dreamin/study.json), [roads and paths](california-dreamin/data/assembly.json), [creeks and bridges](california-dreamin/data/banks.json), [aerials](california-dreamin/imagery/register.json), [photos](california-dreamin/plates/README.md), [survey replay](california-dreamin/verify.py), [courses and visits](../../web/gpu/parks/california/README.md) |
| [Grand Canyon Country](grand-canyon-country/README.md) | [Four Arizona parks](../../docs/road-trips/research/trip/grand-canyon-country/brief.md), [routes and aerial maps](grand-canyon-country/maps/), [24 field photographs](grand-canyon-country/data/photos.json), [three approach sweeps](grand-canyon-country/profiles/reveal.json), [source catalogue](grand-canyon-country/study.json), [survey replay](grand-canyon-country/verify.py), [game build](../../web/gpu/parks/grand_canyon/README.md) |
| [Big Bend](big-bend/README.md) | [Far West Texas](../../docs/road-trips/research/trip/far-west-texas/brief.md), [local races and alternatives](big-bend/maps/), [Explore roads](../../docs/road-trips/research/area/big-bend/brief.md), [image register](big-bend/imagery/register.json), [20 ground views](big-bend/data/photos.json), [camera bearings](big-bend/profiles/sightlines.json), [terrain and survey](big-bend/study.json), [game generator and release check](../../web/gpu/parks/big_bend/README.md) |
| [Island Time](island-time/README.md) | [Four local studies](../../docs/road-trips/research/trip/island-time/brief.md), [20 photos](island-time/data/photos.json), [playable terrain](../../web/gpu/parks/island_time/README.md), [survey records](island-time/data/register.json), [maps](island-time/maps/) and [camera checks](island-time/profiles/sightlines.json) |
| [Blue Ridge Run](blue-ridge/README.md) | [Skyline](blue-ridge/skyline/README.md), [two Parkway stops](blue-ridge/parkway/README.md), [Smokies](blue-ridge/smokies/README.md), [profiles](blue-ridge/profiles/) and [source windows](blue-ridge/data/rasters.json) |
| [Mojave Madness](mojave/README.md) | [Hidden Valley](index/joshua-tree.md#hidden-valley), [Amboy, Kelso and Artists Drive](mojave/study.json), [Stage and Explore methods](mojave/measurements.md), [photo register](mojave/photo-register.csv) and [source windows](mojave/rasters.json) |
| [Cedar Mesa and Valley of the Gods](cedar-mesa/README.md) | [Roads](cedar-mesa/roads.json), [1 m surveys and imagery](cedar-mesa/rasters.json), [visual references](cedar-mesa/views.json) |
| An exact raster window, scan or public vector query | [Original three regions](surveys.csv) and [Joshua Tree close studies](joshua-tree/sources.csv) |
| Original route geometry | [Hidden Valley](../README.md), [other race routes](../tour/README.md), [original Explore areas](../explore/README.md) |
| Joshua Tree entry signs, grade and structures | [Three approaches](joshua-tree/entrances.md) and [station controls](joshua-tree/stations/) |
| Rock shoulders and negative space | [Park Boulevard, the plaza and monuments](joshua-tree/corridor.md) |
| Skull Rock | [42 album records](joshua-tree/skull-rock/album.csv), [five camera matches](joshua-tree/skull-rock/views.csv), [other leads](joshua-tree/skull-rock/context.csv) |
| Campsites and facilities | [Survey guide](joshua-tree/camps/README.md) and [Jumbo Rocks](joshua-tree/camps/jumbo.md) |

## Read the registers

- `source_id` is the field team's identifier for a locally consulted source, including the original filename. Use the URL column to retrieve it. The byte count and SHA-256 identify the cached response. A dynamic service can return different bytes later. Some large survey rasters were acquired in windows, so a local digest may represent only the working raster. The [shared asset version](../../web/gpu/asset-lock.json) identifies the **actual** terrain used for play.
- The CSV and JSON studies preserve relative research filenames as identifiers. Look up the filename in a source register or follow the row's public URL. A reference to a photograph, extracted inventory sheet or study plate does not imply that the file is distributed. Keep the photographer credit and check reuse terms at the original source.
- `region` covers the three park surveys. `joshua`, `landmarks`, `skull` and `camps` denote more focused work. The study folders contain inputs and confidence notes. Reconcile conflicting dates and avoid inserting the same feature twice. A number of decimal places is useful for registration, never a measure of certainty.

## Recreate a photographic view

The five Skull Rock views come from the original playable landmark study. Use an eye at walking height over the local ground. The local columns are relative to E 586820, N 3762300, H 1316. Uppercase X and Z are the equivalent Joshua Tree coordinates. Angles are radians with positive yaw turning from north toward east. The last angle is vertical field of view in degrees. Compare at a landscape aspect ratio before adjusting the framing. Each view has an NPS credit and photo ID. The album's two Twin Tanks images are excluded from Skull Rock placement.

[Face](https://www.flickr.com/photos/joshuatreenp/53371995375/) · [Trail sign](https://www.flickr.com/photos/joshuatreenp/30660985186/) · [Fork](https://www.flickr.com/photos/joshuatreenp/51125932218/) · [Pale dike](https://www.flickr.com/photos/joshuatreenp/31244812891/) · [Paired boulders](https://www.flickr.com/photos/joshuatreenp/16645168852/)

The campground cameras use a different schema. Read each header before applying a pose. These are estimates for matching scenes. They say nothing about safe access, route status or permission to drive.
