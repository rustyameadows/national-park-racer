# Building a park in PARKBOUND

[Scout a new place](road-trips/field-guide.md) · [Survey records](../geography/fieldwork/README.md) · [Field sources and credits](../web/gpu/parks/sources.md) · [Art standards](../art/README.md) · [Playable data](../web/gpu/bundles/README.md)

A place should be recognizable from the driver's seat before the name appears. Start with an actual walk, road or junction. Keep the order of discoveries, the side of the road they occur on, the grade, the skyline and the spaces between them. Give a kart enough room to move. Keep a record of where that required a change.

This guide is for an artist, developer or agent working on a park. In this project a game trail can borrow the alignment of a hiking trail. **Nothing here is a navigation map, a claim about legal vehicle access or a guarantee of present-day conditions.**

## 1. Choose a particular place and a playable route

Draw the route on a real map before building terrain. Read the park's [GIS notes](https://www.nps.gov/articles/000/geographic-information-systems-at-joshua-tree-national-park.htm), [official maps](https://www.nps.gov/jotr/planyourvisit/maps.htm), current visitor information, road and trail sources, and cultural landscape inventories. Record the park code, public feature IDs, survey dates, intersection choices, original direction, both endpoints and the part actually used. Preserve forks and parallel paths. Record a gap as a gap. Keep private facilities, sensitive resources and closed access out of the game route.

**Race.** Pick a legible start straight. Draw the line and original trace together over the aerial. List the bends that need extra width, sight distance, two-way overtaking room or a safer landing. Store source distance separately from distance around the race. Check deviations in both directions so cutting off a switchback cannot pass as a good fit.

- [Hidden Valley](../geography/README.md) uses points 0–386 of the second line of NPS trail 32593. The fork closes the loop and the parking approach stays out. The 1,366.84 m trace became a 1,315.54 m graded racing line. Banking, the two racing branches and the wind jump are game design.
- [Other circuits](../geography/tour/README.md) keep their component trails in [routes](../geography/tour/routes/) and adjusted stations in [charts](../geography/tour/charts/). A chart has race distance `d` in game units, projected `E,N`, elevation `h` and original distance `gps_m` in metres. [fit.py](../geography/tour/fit.py) measures the geometric change. Review the worst bend as well as the percentile.

**Explore.** Preserve independent position, heading and height. The route can guide a player without constraining movement. The three [original walk areas](../geography/explore/README.md) have their own authored terrain. The [larger regions](../geography/regions/README.md) join these areas to the rest of the park. Design a visit both forward and backward, stopping often. A turn that works at race speed should also survive a slow orbit.

## 2. Establish one coordinate frame

| Regional frame | EPSG | East origin | North origin | Height origin |
|---|---:|---:|---:|---:|
| Joshua Tree | 26911 | 576500 | 3764100 | 1270 |
| Olympic | 32610 | 430240 | 5301520 | 189 |
| Yosemite | 32611 | 271680 | 4180720 | 1208 |
| Skull Rock insert within Joshua Tree | 26911 | 586820 | 3762300 | 1316 |

All numbers in the last three columns are metres. Project into the correct zone and datum first. For a surveyed point use `x = E − E₀`, `z = N₀ − N` and `y = H − H₀`. A crest or roof marked `Y` in a field record is often an **absolute** height. Some model calls already subtract the datum. Check the consumer. Preserve precision in survey space, then convert to near-camera floats and apply the asset's display scale once. Hidden Valley and Skull Rock use 1.62 game units per metre. Other tour courses use 1.65. Read the catalogue for each layer.

For a grid bearing `b` clockwise from north the forward vector in X,Z is `(sin b, −cos b)`. A table axis `cwFromEast` instead uses `(cos a, sin a)`. Convert degrees to radians before taking sines. Lens measurements may be horizontal or vertical. Use `vfov = 2 atan(tan(hfov / 2) / aspect)`. Keep the original image's aspect and roll when matching it.

**Quick check.** A local Skull Rock viewpoint at X 6.54, Z −24.57 becomes regional X 10326.54, Z 1775.43. The local origin is **46 m above** the regional origin. The two height offsets should never be added twice. [Five comparison views](../geography/fieldwork/joshua-tree/skull-rock/views.csv) preserve the original camera studies.

## 3. Keep evidence with the feature

| Evidence | What to use | Common mistake |
|---|---|---|
| NPS / USGS public lines and plans | Boundary rings, route continuity, entrances, loops, trail names, crossings | Treating a diagram, proposed plan or digitization direction as the current construction or traffic flow |
| [USGS 3DEP](https://www.usgs.gov/3d-elevation-program/about-3dep-products-services) elevation | Grade, long sightlines, ridgelines, washes, approach slopes | Reading sub-metre geometry from a resampled grid |
| Classified laser returns and intensity | Ground, rock shoulder, table slab, seat, vent, roof, paving and height differences | Interpreting a parked truck or bush as a permanent structure |
| NAIP and dated aerials | Painted lane ends, gaps, island shapes, trail colour and canopy extent | Painting a photo onto the ground or identifying a plant from colour alone |
| Park albums, Recreation.gov and dated inventories | Which face, crest, opening, sign or site number a person sees | Counting the same rock in two views twice, or anchoring a table on the booking pin |

Record public URL, provider, feature ID, acquisition date if known, projection, native resolution, processing and credit. Preserve URLs and the digest of the source bytes when available. Record plausible error and conflicting dates. Use survey control where it exists, an explicit estimate where the evidence is partial, and leave unresolved IDs blank in the research. Keep an authored interpretation separate from the observation. Third-party photos stay references. Use approved assets for the game and retain attribution. The [land-cover credits](../web/gpu/parks/sources.md) apply to modified data too.

For a hero area, look through the entire relevant album. Sort photographs by recurring skyline, trail direction, viewpoint and date. Identify out-of-area images. Fit several well-separated anchors across depth, then check a reverse angle and a view that was left out of the fit. Note permanent objects separately from people, tents, RVs, equipment and seasonal changes.

## 4. Build the land in layers

1. **Regional survey.** [Source queries](../web/gpu/parks/source.py) and [survey collection](../web/gpu/parks/survey_sources.py) use projected public data. [Boundary handling](../web/gpu/parks/basin.py) keeps interior holes. [Relief](../web/gpu/parks/relief.py) samples 1/3 arc-second elevation onto an 8 m lattice. [Land cover](../web/gpu/parks/cover.py), [aerial analysis](../web/gpu/parks/orthos.py) and [stands](../web/gpu/parks/stands.py) provide broad habitat and canopy guides. Preserve unmapped or ambiguous areas. [The packer](../web/gpu/parks/pack.py) emits 2,048 m detail tiles, 8,192 m intermediate tiles at 32 m spacing, a 128 m overview and separate vector lines. The game keeps the reviewed samples in Git.
2. **Travel and grade.** [District](../web/gpu/runtime/land.js) decodes the original vectors and applies local corrections. [Arrivals](../web/gpu/runtime/arrivals.js) and [camp roads](../web/gpu/runtime/camp-roads.js) refine specific junctions, driveways, shoulders and aprons. Preserve the dirt between two bays. A narrow path across a parking island is not evidence of a through road. [The terrain worker](../web/gpu/runtime/contours.js) fits the visible surface to roads, washes, special surveys, pads and existing area edges. The 1 m near mesh and 0.5 m mask are rendering and gameplay resolutions.
3. **Hand-built rock.** Treat the ridge as the support for individual stones. Put the crest in the right place and measure how much of it the base terrain already represents. Cut back a buried apron locally before adding the visible mass. Block in the largest pieces and their negative space first. Check them from the opposite side and in silhouette. Sculpt the fracture planes, stacked lips, detached caps, rough undersides and hollows. Preserve sky gaps, a strip of light at the foot and a way to drive or jump through. Then add grit, colour variation and weathering. A smooth height surface across a field of boulders destroys those gaps.
4. **Place features with a purpose.** Use [hand placement](../web/gpu/runtime/boulevard.js), [authored rock forms](../web/gpu/parks/tors.py), [the model library](../web/gpu/parks/nursery.py) and [vegetation](../web/gpu/runtime/understory.js). Place distinctive plants, posts and structures by hand. Use deterministic filler only within its intended habitat and away from sightlines, seats, roads and landings. A signature yucca or lit ocotillo can frame a view without moving its landmark.
5. **Give the ground a physical meaning.** Pair the rendered bed, rock top, bridge, ford, curb or bench with the matching contact test. Keep low obstacles jumpable, leave valid overhead clearance and allow downhill drops. Place a map marker on the feature and an arrival on a safe approach. Reuse the same survey and placements for the map, contact, visual mesh and guide.

## 5. Two worked examples

### Skull Rock and Jumbo Rocks

The [42-photo album index](../geography/fieldwork/joshua-tree/skull-rock/album.csv) identifies two Twin Tanks images that do not establish Skull Rock geometry. Check the [face](https://www.flickr.com/photos/joshuatreenp/53371995375), then [the fork](https://www.flickr.com/photos/joshuatreenp/51125932218). Watch the brow hide and reveal the hollows. Include the knuckle above the forehead, the sloping apron, the foot of the trail, the foreground scrub and the steps of granite beyond. The pale dike and twin boulder study positions are artistic estimates.

[The rock sculpture](../web/gpu/parks/skull/art/skull.cpp), [individual stones, gardens and yard files](../web/gpu/parks/skull/art/), [ground](../web/gpu/parks/skull/src/ground.py) and [loop](../web/gpu/parks/skull/src/journey.py) work together. [Formation](../web/gpu/runtime/formation.js) places the detailed bed and a separate sparse rock-top layer on the regional map. Its edge grades into the region. Use the 0.5 m ground and 0.25 m rock contacts from the **same revision**. Inspect the full loop and [Jumbo observations](../geography/fieldwork/joshua-tree/camps/jumbo.md) from both directions.

A walk-in table can be far from the approach. At Jumbo Rocks 14 the post and table are about 65 m apart. [Use the measured or interpreted post](../web/gpu/parks/skull/src/plots.py) for the arrival and aim the kart at the label. Compare both the regional atlas and the [complete detailed insert](../web/gpu/inspection.md#the-complete-skull-rock-and-jumbo-rocks-insert). For a change to a numbered site, keep the two catalogues, site register, secondary offsets and road IDs in the same commit.

### Cottonwood group site 2

A map symbol identifies a group. It cannot tell you which shelter or way the seats face. In [the listing photograph](https://www.recreation.gov/camping/campsites/3504) use the numeral and adjacent shelters to recover the order. [Camera G2](../geography/fieldwork/joshua-tree/camps/survey/cotton-match-cameras.csv) estimates X 33298.401, Z 29774.717, eye elevation 932.602, bearing 300.605°, pitch −6.845° and horizontal field 62.866°. Keep the 700 × 525 frame and its small roll. Compare the [roof survey](../geography/fieldwork/joshua-tree/camps/survey/cotton-match-roofs.csv), [fixture study](../geography/fieldwork/joshua-tree/camps/survey/cotton-match-fixtures.csv) and [paths](../geography/fieldwork/joshua-tree/camps/survey/cotton-match-paths.json).

Block the roof and posts first. Fit a pad under them. Check the two crosswise tables in tandem and where the other shelters appear behind. Confirm the path to the comfort station from another angle. Give the sign a legible number. Check the [built scene and known estimates](../web/gpu/parks/campgrounds.md#cottonwood-group-camp). The [camp index](../web/gpu/runtime/camp-index.js) should take the kart to the parking lane, clear of the tables.

## 6. Review and commit the change

- [ ] Overlay the route on the original aerial. Compare trace, shape, road surface, direction, grade, names and junctions. Account for the dates of the surveys.
- [ ] Review matched views, a side view, reverse view, skyline and kart-height approach. Keep the lens constant. Check the near silhouette, a recognisable middle distance and a clear far ridge at speed.
- [ ] Drive the turn, reverse out, stop beside the number, jump onto and off the rock, cross from one surface to another, inspect the map and return. Test a cold approach, a revisit and the low-detail transition. Check a clear path at each landing and both sides of a seam.
- [ ] Run the relevant [terrain tests](../web/gpu/tests/terrain.mjs), [camp checks](../web/gpu/tests/campgrounds.mjs) and browser checks on the exported data. Test an adjacent unchanged place too. Include a race-line fit and overtaking check if a course changed.
- [ ] Commit source evidence and confidence, authored placement and mesh changes, contacts, necessary packed pages and updated tests together. Follow [the release notes](../web/gpu/README.md). Verify the exported game against the [shared bundle lock](../web/gpu/asset-lock.json). Keep routine captures and work caches out of the repository.
