# Research a place for Parkbound

When asked **“Research XYZ for inclusion in Parkbound”**, return a decision that a designer can inspect and a survey that another person can reuse. Resolve the name, do the work, save it here, add the visual record to The World and tell the requester where to look. Proceed with a documented working interpretation when a name is incomplete. Ask only if the plausible interpretations would send the research to different places and context cannot distinguish them.

**Local reference.** Run `node game-guide/serve.mjs` from the root and open [the illustrated guide](http://127.0.0.1:4178/world/field-guide/), [park and source lookup](http://127.0.0.1:4178/world/archive/) or [Blue Ridge Run](http://127.0.0.1:4178/world/trips/blue-ridge-run/). The book and its inputs belong on main. Serve it only on loopback.

## 1 · Count places before dividing the work

From the repository root, substitute the requested place in the read-only lookup. Use `--json` to return separate assignment, archive and handoff fields. It works offline with Python 3.9 or later.

```sh
python3 -B docs/road-trips/scout.py "Blue Ridge"
python3 -B geography/fieldwork/index/lookup.py "Jumbo Rocks" --site 14
```

- Check [the park archive](../../geography/fieldwork/README.md), [trip catalog](catalog.json), [leads](leads.json), [intent](../Parkbound-Road-Trips-and-Destinations.md), [Explore](../Parkbound-Explore.md) and [trip questions](research.md). Look for names, alternative spellings and park codes. Check [race routes](../../apple/World/RaceRoute.swift), [menu](../../apple/Platform/RoadTrips.swift), [stage overrides](../../apple/Platform/RoadSurvey.swift) and [bundles](../../web/gpu/bundles/README.md). A pin is a label. Check what opens, what exists only as a survey and what is a proposal.
- Write one scope table. One row per **park unit or managing landscape**, with its stops, existing races, Explore coverage, public sources and owner. One unit may have several stops. A stop can straddle jurisdictions. For an unlisted place, use a short lowercase hyphenated slug in `docs/road-trips/research/lead/<slug>/brief.md`. Put the public place name in the first heading. The next lookup can find it by either name. Check for collisions in other states and record the closest existing work. Do not silently add it to the catalog. For a broad park, compare multiple districts before choosing a race site.
- Follow the [board](README.md) for scoped assignments. One person can handle all passes. When several work together, one person maintains shared park sources, coordinate frames and final integration. Each local study has an owner. Publish the exact task IDs, check for existing claims, share IDs instead of copying raw data, and have another reader verify the result. An existing race needs a reuse audit too.
- A cup has **four separate local races**. The itinerary records order and short travel or time cuts. Never join stops into a timed line, invent road between survey windows or imply a continuous Explore world without evidence. Propose Explore on its own merits.

**Worked studies.** [Blue Ridge Run](../../geography/fieldwork/blue-ridge/README.md) is the example for a new series. [Joshua Tree](../../geography/fieldwork/index/joshua-tree.md) is the example for an existing world. For two parks sharing a road, follow [Sunset Crater and Wupatki](../../geography/fieldwork/grand-canyon-country/README.md). Keep one surveyed centreline and one set of collisions. Establish both local events independently and check the full Explore drive from each end. Use a shared researcher when sources overlap. The number of workers follows the scope. It is fine to cover several units in sequence.

## 2 · Make a recoverable survey

Build a source register once per unit. Give each record a stable ID, provider, feature or image identifier, exact URL/query or local register row, acquisition and access dates, resolution, CRS and height reference where relevant, processing, credit and permitted use. Label **observed**, **derived**, **estimated** and **proposed** claims. Record conflicts and their practical effects. Keep exact file or window hashes and sizes for bytes used. For mutable services preserve the selected permitted measurements and a reproducible query. A whole-file checksum cannot stand in for a cropped response. Download one sample again into an empty location. If the service is mutable, retain the permitted observations, exact request and failure mode.

| Question | Start with | Save and check |
| --- | --- | --- |
| What belongs here? | Land manager, community accounts, visitor maps, historic records and dated conditions | Names, seasonal constraints, who manages each part, excluded places, date of each account |
| Where can the line go? | Agency road and trail vectors, official mileposts, inventories and an independent road or aerial source | Original IDs, order, direction, forks, barriers, selected spans and gaps. Inspect actual alignment instead of snapping to a pin |
| What is in view? | [3DEP](https://www.usgs.gov/3d-elevation-program/about-3dep-products-services) bare earth, lidar classes, orthophotos, hydrography, land cover and park species lists | Local, adjacent and skyline coverage. Grade, crossfall, water, cliffs, canopy and missing deck or tunnel geometry |
| What makes it recognizable? | Park photo albums, engineering drawings, ground-level images and dated inventories | A credited approach, defining view and independent reverse or side check. Exclude duplicates, wrong sites, temporary objects and misleading seasons |
| What can travel with the project? | Individual records, provider terms, [credits](../../web/gpu/parks/sources.md), [NPS](https://www.nps.gov/aboutus/disclaimer.htm) and [USGS](https://www.usgs.gov/information-policies-and-instructions/copyrights-and-credits) | Record distribution decisions per item. Keep restricted photos as links. Treat the GitHub repo, including Game Guide files, as public |

Store survey positions in projected metres. Declare EPSG, vertical datum or explicit unknown, grid origin, axis order and sampling convention. Keep regional and local frames separate. Use **X east, Z south**, Y above the reference height. Convert scale once at game export. Check a known point in both directions. Follow the [frame and camera examples](../park-terrain.md#2-establish-one-coordinate-frame). A denser game grid adds no survey precision.

**Check coverage along the actual line.** Intersect every station and cross section with valid raster cells. Test for no-data and missing coverage inside tile boundaries. Compare vertical references and overlapping heights before switching vintages. Use a consistent older survey when it covers the route better. Keep original ground even beneath a bridge or over a tunnel and store any separate wheel estimate with its evidence.

**Look past the name filter.** At every apparent break, check neighboring feature IDs and other layers, turnouts, duplicated lines, opposing endpoints, direction and distance. At Abbott Lake the four features labelled “Abott Lake Trail” end 0.288 m apart. A fifth feature, Johnson Farm Loop Trail 2668277, closes them exactly. A second Johnson feature shares the same endpoints as a 7 m trail segment. Adding both would double count. Never bridge a break on proximity alone.

**Test the original vertices before resampling.** Check one-way attributes against both digitized and proposed travel direction. Test self-intersections and the angle on both sides of each join, even when the endpoint separation is tiny. All three [Roaring Fork joins](../../geography/fieldwork/blue-ridge/profiles/fork-repair.json) measure less than 43 cm. Each reverses travel and the last forms a loop. Keep the source axis, edit a separate copy, recompute distance and compare in both directions. A layer crossing in plan can hide a culvert, trail or second road underneath.

**Check the sides.** Compare the flattest driveable bench across a road with visible pavement and survey marks. Mark weak or conflicting cases. A steep grade can come from a mapped line running onto the bank. Hold back independent controls when fitting a plan. In a [cover study](../../geography/fieldwork/blue-ridge/smokies/overstory.csv), sample laterally as well as at road centre. The twelve valley centre samples at Cades Cove all describe developed land. The side samples reveal grassland and forest.

**Check visibility at speed and at rest.** Test at least one lower eye height and an actual or proposed chase height. State the heading, grid bearing, difference from the driver, near blockage and competing skyline. Change the station and repeat. Bare-earth visibility still leaves trees and walls to check. Date aerials by intersecting acquisition footprints rather than the download year. Use height-classified returns or sightline photographs to test trees and structures. A label can be accurate while the view from the road faces away.

**Test an untimed stop on its own.** Compare a driving view with the direction a stopped visitor would choose. At the [Cades Cove meadow](../../geography/fieldwork/blue-ridge/cove/README.md), the distant ridge rises nearly 7° above the foreground to the south. Straight ahead, the lower eye misses it by 0.10°. Keep both observations with their camera heights, profiles, dates and limitations. Place the trigger for a future photo activity only after checking the viewpoint against trees and the running game.

Use public approaches. Omit sensitive locations and private or restricted access, including exact coordinates that would expose them. Seek appropriate guidance before interpreting cultural sites. Real travel and vehicle access must never be inferred from our game. If evidence is missing, record exactly what is missing and the best supported alternative. Do not manufacture a camera, bridge height, legal status or asset license.

## 3 · Compare distinct local races

For each stop, compare at least two credible alternatives when the geography permits. Change the driving decision or setting, beyond simply reversing the route. If there is only one defensible line, say what ruled out the others. Keep a short option record for unchosen lines. For each viable option capture the following.

1. **Place and beauty.** Which view identifies the place from the kart? What hides it, when does it appear, and on which side? Give an opening, a reveal and a test angle with source IDs. Record weather and time of year separately from artistic choices.
2. **Drive.** Circuit or stage, direction, actual endpoints or loop closure, length, grid, first decision, braking and passing zones, recovery, finish and runoff. Identify a specific corner or terrain change that rewards skill. Explain what distinguishes this race from the others. Protect important landmarks from shortcuts and kart furniture.
3. **Evidence.** Overlay the original trace, chosen parts, edits and alternatives on a registered aerial or relief map. Attach a station profile, ground grade and critical cross sections. State sampling and units. Show the worst discrepancy in both directions, gaps and constraints. Source distance, proposed line and final timed distance are separate. Leave unknowns open.
4. **Cost and choice.** Compare recognizability, driving variety, scenery, risk, evidence and reuse on the same basis. Pick a preferred line and explain the strongest alternative, the tradeoff and the observation that would reverse the choice. A no-build recommendation is valid.

## 4 · Plan Explore beyond the race

Survey a returnable area around each useful cluster. Separate the map point, possible arrival and heading, wheel surface, walking path, camera or flight view and return. Identify how the driver can get off the line, find something and get back without guidance. Mark surface changes, independent water or deck contacts, boundaries, visual horizon, necessary local inserts and unmeasured edges. Offer a small first visit and a credible wider area. Compare stops as a set. Note opportunities for photography, discoveries, sound, signs, season and motion based on evidence. Distinguish these ideas from implemented features.

## 5 · Save the work and prove it

- Use [the brief](brief-template.md) as a content guide. Put the decision or a pointer in `docs/road-trips/research/<stop-id>/brief.md`. For an area, lead or trip use `research/<kind>/<id>/brief.md`. Keep measurements and detailed studies together in `geography/fieldwork/<region>/` with a README, source register, trace, profiles, view anchors, relevant inputs, methods and checks. Link from the [archive](../../geography/fieldwork/README.md). Reuse existing registers. Do not fork a second source of truth.
- Register the study so future requests find it. Follow [study.json](../../geography/fieldwork/blue-ridge/study.json) for unit codes, exact catalog stop IDs, landmark aliases and source registers. Keep the regional README alongside it. Unlisted places can start with a lead brief alone. Run the lookup again using the park name, a stop, a local landmark and an agency ID. Confirm links on a clean checkout. [Register syntax](../../geography/fieldwork/index/README.md#regional-studies) describes CSV and JSON sources.
- Check that another person can open each option, find the underlying features by ID, recover the surveyed span, reproduce the units and follow every proposed change. Test endpoints, loops, gaps, projection, no-data, height discontinuities and independent views. Keep a failed check and its consequence visible. Record what needs a future drive, separately from tests performed.
- Add the illustrated findings to the [local Game Guide](../../game-guide/README.md) under The World. Use existing trip and stop pages where available. Show the preferred and alternate views, actual coverage and credits. Label proposals. Keep task status in Git. Check links, desktop, narrow layouts and 4K. Commit reviewed evidence and editable sources. Exclude scratch captures, caches and material without reuse permission.
- Give a short decision per stop, a comparison across the series, what is usable now and what still needs evidence. Link the archive, Game Guide and commit. If the task is research, stop before implementation. For a build, use [terrain, contact and review](../park-terrain.md) and the [asset procedure](../../AGENTS.md).

## Why these checks matter

| Existing work | What to repeat |
| --- | --- |
| [Hidden Valley](../../geography/README.md) | Preserve the surveyed fork and excluded parking approach. A 1,366.84 m trace became a 1,315.54 m race. Its two branches need separate explanations. |
| [Tour routes](../../geography/tour/README.md) | Olympic's worst race-to-trail distance was 5.06 m, yet the reverse direction reached 17.26 m. One direction can hide omitted ground. |
| [Skull Rock](../../geography/fieldwork/joshua-tree/skull-rock/views.csv) and [Jumbo Rocks](../../geography/fieldwork/joshua-tree/camps/jumbo.md) | Fit the hollow and sky gaps from multiple angles. The post and table at site 14 are about 65 m apart. A label cannot locate the arrival. |
| [Cedar Mesa](../../geography/fieldwork/cedar-mesa/README.md) | Check the road bench and deck against the cliff and wash. Surface contact and the visible road must agree. Give the far skyline its own survey. |
| [Grandview Point](research/grand-canyon-south-rim/brief.md) | Trace the horizon at the driver’s eye and the chase camera. Compare [bare ground and laser returns](../../geography/fieldwork/grand-canyon-country/profiles/reveal.json). Trees hide much of the view at the turn. Review the [finish sequence](http://127.0.0.1:4178/world/courses/grca/#across-the-line) at the same stations. |
| [Artists Drive](../../geography/fieldwork/mojave/artists/README.md) | Keep the Palette spur out of the timed through road. A large inventory discrepancy did not justify moving the road that far once lidar located its edges. |
