# The World

[Overview](http://127.0.0.1:4178/world/) · [Itineraries](http://127.0.0.1:4178/world/map/) · [Races](http://127.0.0.1:4178/world/courses/) · [Explore](http://127.0.0.1:4178/world/areas/) · [Field comparisons](http://127.0.0.1:4178/world/real-places/)

[Researching a place](http://127.0.0.1:4178/world/field-guide/) · [Archive](http://127.0.0.1:4178/world/archive/) · [Standalone courses](http://127.0.0.1:4178/world/courses/#standalone-courses) · [Mojave Madness](http://127.0.0.1:4178/world/trips/mojave-madness/) · [Blue Ridge Run](http://127.0.0.1:4178/world/trips/blue-ridge-run/) · [High Sierra](http://127.0.0.1:4178/world/trips/high-sierra/) · [Pacific Passage](http://127.0.0.1:4178/world/trips/pacific-passage/) · [Island Time](http://127.0.0.1:4178/world/trips/island-time/) · [Canyon Country](http://127.0.0.1:4178/world/trips/canyon-country/) · [The Grand Staircase](http://127.0.0.1:4178/world/trips/grand-staircase/) · [California Dreamin’](http://127.0.0.1:4178/world/trips/california-dreamin/) · [Grand Canyon Country](http://127.0.0.1:4178/world/trips/grand-canyon-country/) · [Far West Texas](http://127.0.0.1:4178/world/trips/far-west-texas/)

## What counts as a stop

The atlas has its own reading order outside the sixty numbered pages. Four index pages cover courses, Explore, the research method and the archive. The ten itinerary pages link to 40 race stops. Each one opens in Race or Explore. Six more courses open from Quick Race, bringing the total to 46 course pages.

The [catalog](../docs/road-trips/catalog.json) sets the order. The native [road trip menu](../apple/Platform/RoadTrips.swift) and [survey overrides](../apple/Platform/RoadSurvey.swift) determine which activities actually open. The [trip document](../docs/Parkbound-Road-Trips-and-Destinations.md) supplies the intent for previews. Mojave Madness, California Dreamin’, Canyon Country, The Grand Staircase, Pacific Passage, Blue Ridge Run, Island Time, High Sierra, Grand Canyon Country and Far West Texas each link four local races through the finish screen. Each destination starts a fresh clock. The game keeps a running total per seat. Players can choose any single race or visit.

Edit [the chapter](content/world.mjs), [stop descriptions](content/places.mjs) or [course notes](content/course-notes.mjs). The map links and stop pages come from [the atlas data](src/atlas.mjs). The build checks native pins against catalog order, game course codes and the survey overrides. The [native export](measurements/atlas.json) includes the game’s adjusted marker centers and label hit boxes. Regional lines show stop order only. The [map credits and license](../apple/Tools/roadmap/README.md) also appear with the maps.

## Reviewing a race

[Standalone courses](http://127.0.0.1:4178/world/courses/#standalone-courses) groups the six races that have their own pins on the Quick Race map. Each has two shots from Watch, a park photograph beside the game, the original walking route over the race and a closer look at one turn. At [Nisqually Vista](http://127.0.0.1:4178/world/courses/mora/#trail-detail), the box on the full loop marks the hairpin. **See this turn** opens the same location on the profile. These six circuits have no separate Explore district.

Every trip starts with four linked game views above its itinerary map. Choose **Watch this race** beneath a course portrait to open the recording on the first frame of that stop. The arrows move one frame at a time. **View on map** follows the kart to its distance on the timed route. A finish camera can keep moving after the kart stops. The chain icon beside the frame counter copies a one-based frame link. [Frame 166 of Blue Ridge Run](http://127.0.0.1:4178/world/trips/blue-ridge-run/?frame=166#four-races-in-motion) is the first frame at Abbott Lake.

All 46 race profiles share the game overhead, aerial and elevation cursor. Pick a section, drag the profile or click the line. The gallery follows the nearest recorded view. Choosing a picture moves the cursor back to its recorded position. **Weather on the grid** compares Fair and the local forecast at the same start. At destinations with guided drives, the Explore map follows the separate, untimed path. The two walking areas use their own studies.

## Course records

- [Camera frames](measurements/course-frames.json) bind the 14 additional profiles to the route bytes and distances reported by the Mac. [Overheads](measurements/course-plans.json) record camera centres and widths in local metres. [The profile](src/profile.mjs) converts remaining lap or stage distance to the closest timed sample. [The trail study](tools/trace_laps.py) compares both directions of the six trail fits in projected metres. Its box centres on the largest measured offset from the walking trail to the race.
- [The player](src/course-film.mjs) reads [the seven new film logs](measurements/course-films.json), five earlier sound logs and [the four original Watch timelines](measurements/course-archive.json). The last group records unequal cut lengths from a replay using the same Watch seed. Check the clock and cuts against the published film before pairing a new replay with an older recording. California and Grand Staircase recorded road distance over the surface. The player converts this to survey distance for the map.
- [Mojave Madness](http://127.0.0.1:4178/world/trips/mojave-madness/) and [Blue Ridge Run](http://127.0.0.1:4178/world/trips/blue-ridge-run/) use the same crop for each stop’s aerial and elevation square. [The windows](measurements/course-layers.json) record each request, its projected extent, grid spacing and checksums. [The exporter](tools/course_layers.py) reads the public [NAIP image service](https://imagery.nationalmap.gov/arcgis/rest/services/USGSNAIPImagery/ImageServer). Map services and data available from U.S. Geological Survey, National Geospatial Program. [Source terms](https://www.usgs.gov/faqs/what-are-terms-uselicensing-map-services-and-data-national-map). The service can update its mosaic. Output pixel spacing is the requested sampling interval.
- [Park photographs](measurements/course-photos.json) retain the source files, credits and rights records for the six Quick Race circuits and three Mojave stages. Blue Ridge uses [its own plates](../geography/fieldwork/blue-ridge/data/photos.json). The pairs show the same feature from different viewpoints. The [Skull Rock camera records](../geography/fieldwork/joshua-tree/skull-rock/views.csv) describe the matched study.

## Field studies

[The agent guide](../docs/road-trips/field-guide.md) explains how to research a place. The [archive page](content/field-guide.mjs) uses [the same reader](../geography/fieldwork/index/lookup.py) as the command line. The reader expands the declared groups and passes source records and current in-game camp positions to a [local index](tools/research_index.py). The archive is the only page that loads that index. Search results link to records in main. A register can describe externally hosted data or earlier working files. A URL is not permission to republish an image.

The [untimed valley viewer](http://127.0.0.1:4178/world/courses/grsm/#valley) compares measured bare-earth profiles at eight locations. Select a location, eye height and compass direction. The arrow and vertical cursor share a bearing. The [valley survey](../geography/fieldwork/blue-ridge/cove/README.md) defines each range. Each stop also has its own independent Explore points. No line joins those observations.

The [playable Blue Ridge series](../web/gpu/parks/blue_ridge/README.md) adds a stage on [Skyline Drive](http://127.0.0.1:4178/world/courses/shen/), a circuit at [Abbott Lake](http://127.0.0.1:4178/world/courses/abbt/) and a stage across [Linn Cove Viaduct](http://127.0.0.1:4178/world/courses/linn/). [Fighting Creek](http://127.0.0.1:4178/world/courses/grsm/) keeps its existing race geometry. Open a race page to compare its timed line with the original studies and to see the actual arrival views. In **Beyond the race**, select a name under **Explore starts**. The gallery opens at that exact picture and lets you copy a direct link such as [Grotto Falls](http://127.0.0.1:4178/world/courses/grsm/#image-smky-9). Bookmarks to the old study pages keep their position and map settings.

For a like-for-like review of the 38 arrivals and four destination pictures, use the [game’s card exporter](../apple/Tools/ridge_cards.py) from a fresh session. It renders the [survey views](../web/gpu/parks/blue_ridge/cameras.json) before the first drive. [The full weather run](../apple/Tests/BlueRidge4K.sh) uses the same cameras after visiting the stops. The game clock affects fog, clouds, reflections and the water wheel. The driver’s last position also affects which Lost & Found items appear.

[Island Time](../web/gpu/parks/island_time/README.md) has two circuits, [ʻAkaka Falls](http://127.0.0.1:4178/world/courses/akak/) and [Hilo Bay](http://127.0.0.1:4178/world/courses/hilo/), and two open stages, [Hawaiʻi Volcanoes](http://127.0.0.1:4178/world/courses/havo/) and [Chain of Craters Road](http://127.0.0.1:4178/world/courses/cocr/). The 53 Explore starts include 16 guided drives. The last two stops share the entire drive between Uēkahuna and the coast.

The [Island Time cameras](../web/gpu/parks/island_time/cameras.json) record 53 Explore arrivals and four destination cards. For a local comparison, follow the [fresh-session instructions](../web/gpu/parks/island_time/README.md#rebuild-and-inspect) with `--compare`. For byte equality when encoding the same source images, use `--check`. The full weather pass gives a different moment in each scene.

On the [trip page](http://127.0.0.1:4178/world/trips/island-time/), switch from the road map to satellite or terrain. The same four numbered links sit on the [projected course lines](../geography/fieldwork/island-time/maps/island.json). The unclocked section between the rim district and the start of the descent appears separately. Open a course to inspect the full profile.

On the [race profile](http://127.0.0.1:4178/world/courses/cocr/?metres=6200#profile), use the arrow controls to locate a race shot or click the route to see its nearest shot. The photo caption carries the distance of the capture. The chart reads the selected position. Enlarge a shot for a description of the scene and a link to that frame. Switch between **Game** and **Satellite** to keep the same scale and position.

The [race logs](measurements/island-frames.json) keep the distance remaining in the actual captured frame, after camera warm-up. The viewer uses the midpoint of each logged metre and the nearest game sample. The two stages report horizontal distance. The circuits report remaining three-dimensional race distance. The viewer removes the additional laps, accounts for physics scale and finds the horizontal distance at that point. The line shot is on the last lap. The 60 pictures are discrete snapshots. Their markers indicate the kart along the centreline, independent of lane or lens position. The [overhead views](measurements/island-plans.json) look straight down with an orthographic projection. Refresh the captures and [descriptions](src/race-views.mjs) whenever a route changes.

In **Explore paths**, follow any guide, switch between game and satellite views, and select a numbered pin to open a free start. The link button keeps the guide, distance, layer and zoom. At [the upper Hōlei Pali turn](http://127.0.0.1:4178/world/courses/havo/?guide=13&distance=28444.03&surface=satellite&focus=close#explore-paths), choose **Same spot in reverse** to view the uphill guide at that bend. The two guides cover 39.19 km in opposite directions.

The [guide extractor](tools/guide_maps.py) reads the verified guide bytes and the indexed maps from the same four game catalogues. The two volcano entrances share one map. Each displayed line preserves the original guide distance. The maximum difference from a source sample before centimetre rounding is 35 cm. Numbered labels can shift to clear a bend. A leader marks the actual point. These lines are independent of the [timed routes](src/profile.mjs) and the proposed alternatives.

In **Photographs and game views**, choose a location to compare the [credited photograph](../geography/fieldwork/island-time/data/photos.json) with a game capture. Expand **Game camera** to see the camera direction on the satellite image and open the closest Explore start. The direction comes from the game’s [arrival cameras](../web/gpu/parks/island_time/cameras.json) or [additional views](measurements/island-views.json). The photographer can be on a different bank or at a different height. The indicated distance is horizontal. The photo register preserves the original subjects and dates.

[The Island Time comparison](src/island.mjs) checks the survey and game trace hashes against [the exported heights](measurements/island-lines.json). The selected route shows ground and track together. Each alternate is a separate study with a ground profile. The same [field archive](../geography/fieldwork/island-time/README.md) supplies the three route traces, shaded terrain and dated satellite sheets. Contains modified Copernicus Sentinel data (2025, 2026).

Use the [Blue Ridge Run package](../geography/fieldwork/blue-ridge/README.md) as the example for a new study. Keep original measurements and route selection in fieldwork. Place [briefs](../docs/road-trips/research/trip/blue-ridge-run/brief.md) with the assignments. Put the reading order and presentation in the guide. [Stop pages](content/places.mjs) preserve their game classification. [Survey figures](src/field.mjs) derive the line and markers from the measured profiles. View links store actual distances along the selected option. Ground is sampled terrain. The dashed tunnel chord is an estimate. The Linn Cove deck is a laser fit. Fighting Creek follows its existing game chart.

For a new landscape, extend the study manifest and [catalogue](../geography/fieldwork/index/catalog.json) where appropriate. Keep a survey separate from the playable catalogue. Connect the trip and stops to their papers and permitted assets. Preserve an alternative and a separate Explore study. Verify a clean build, an exact-position link and a source lookup. The guide and archive belong to the unnumbered World atlas.

The Blue Ridge field photographs keep their [credits and original dimensions](../geography/fieldwork/blue-ridge/data/photos.json). Air photos are [USDA NAIP via USGS](../geography/fieldwork/blue-ridge/data/rasters.json). Shaded relief uses [3DEP bare earth](../geography/fieldwork/blue-ridge/terrain/grids.json). Read the [method and limits](../geography/fieldwork/blue-ridge/METHOD.md) before interpreting them. These are real-world study images, separate from the game captures.

## High Sierra

[California · Trip 08](http://127.0.0.1:4178/world/trips/high-sierra/#stops) runs from the sequoias to the high country. Race time stops between parks and during the transfer from the valley to the pass.

- [Sequoia National Park](http://127.0.0.1:4178/world/courses/sequ/) follows the Generals Highway and the narrower road through Tunnel Log. Take the bypass on foot for a side view of the opening.
- [Kings Canyon National Park](http://127.0.0.1:4178/world/courses/kica/) descends from Road’s End to Lewis Creek. Leave the road at Roaring River Falls or cross the South Fork at Cedar Grove.
- [Yosemite National Park · Valley](http://127.0.0.1:4178/world/courses/yose/) keeps the original three laps of Cook’s Meadow and the walk on the valley floor.
- [Yosemite National Park · High country](http://127.0.0.1:4178/world/courses/tiog/) crosses Tuolumne Meadows and climbs to Tioga Pass. Explore continues to Tioga Lake in Inyo National Forest.

Each page has a measured race line and two alternative studies. The three road areas have 17 starts apiece, including four guides each. Compare [park photos and game cameras](http://127.0.0.1:4178/world/courses/sequ/#explore-views) or open the [field archive](../geography/fieldwork/high-sierra/README.md).

## Pacific Passage

[Washington · Trip 05](http://127.0.0.1:4178/world/trips/pacific-passage/#stops) opens on the game map. Satellite and relief show four separate local sheets. Each has its own distance bar. Select a stop to see the lap or stage, local forecast and profile.

- [Ross Lake National Recreation Area](http://127.0.0.1:4178/world/courses/diab/) follows the North Cascades Highway from Diablo Dam to the upper overlook. Compare the curved dam face with the view along the crest in the Library of Congress collection.
- [Deception Pass State Park](http://127.0.0.1:4178/world/courses/decp/) crosses Canoe Pass, Pass Island and the long bridge before turning towards Cranberry Lake and West Beach.
- [Ebey’s Landing National Historical Reserve](http://127.0.0.1:4178/world/courses/ebey/) loops from the farms to the shore. The trip continues with a shared, untimed [ferry crossing](http://127.0.0.1:4178/world/trips/pacific-passage/#crossing-admiralty-inlet).
- [Olympic National Park](http://127.0.0.1:4178/world/courses/olym/) keeps its original Hall of Mosses race and ranger station. Its photo pairs show the forest from different positions. The camera maps on the other courses use recorded game viewpoints.

The [field archive](../geography/fieldwork/pacific-passage/README.md) includes the measured courses, eight alternate studies, stereo film shot locations through the [distance record](measurements/passage-sound.json) and the source photography. The [4K tests](http://127.0.0.1:4178/graphics/quality/#pacific-passage-at-4k) cover solo, split screen, all twelve guides and 57 camera pans.

## Canyon Country

[Trip 03](http://127.0.0.1:4178/world/trips/canyon-country/#stops) covers four local races in San Juan County, Utah. Each has its own start, finish and set of Explore guides. The [playable terrain](../web/gpu/parks/canyon_country/README.md) uses one coordinate frame for all four.

- [Goosenecks State Park](http://127.0.0.1:4178/world/courses/goos/) follows San Juan Rim past the first view of the river. Open [Rim camp](http://127.0.0.1:4178/world/courses/goos/#rim-camp) to see sunrise over the bends.
- [Bears Ears National Monument](http://127.0.0.1:4178/world/courses/vall/) starts below Castle Butte. The timed road covers the western part of Valley of the Gods. Explore also follows the eastern approach.
- [Moki Dugway on Utah 261](http://127.0.0.1:4178/world/courses/moki/) climbs Cedar Mesa. Compare [the view up from the valley with the view back from the shelf](http://127.0.0.1:4178/world/trips/canyon-country/#two-sides-of-the-climb). The original Southern Utah area still opens in [Explore](http://127.0.0.1:4178/world/areas/#cedar-mesa).
- [Natural Bridges National Monument](http://127.0.0.1:4178/world/courses/nabr/) runs along Bridge View Drive. Choose a [cross section](http://127.0.0.1:4178/world/courses/nabr/#three-spans-at-the-same-scale) to see through Sipapu, Kachina or Owachomo from below. [The extractor](tools/mesa_sections.py) measures the packed surfaces. The [survey](../geography/fieldwork/canyon-country/data/openings.json) distinguishes measured crowns from interpreted undersides.

The [fieldwork](../geography/fieldwork/canyon-country/README.md) holds twelve options, 34 reference photographs and the elevation, water and imagery records. The [stop pages](src/mesa.mjs) pair 19 photographs with game views. Each page has a playable line and two alternatives. [Valley to rim](http://127.0.0.1:4178/world/courses/vall/?guide=16&distance=0&focus=guide#explore-paths) and [From the top](http://127.0.0.1:4178/world/courses/moki/?guide=14&distance=0&focus=guide#explore-paths) meet on the switchbacks and have different endpoints.

## The Grand Staircase

[Trip 04](http://127.0.0.1:4178/world/trips/grand-staircase/#stops) runs west to east in Utah. Use **Game map** for the order, **Aerial** to place each race on a photograph and **Elevation** to follow the relief. Each local window has its own scale. The clocks run only on the four courses.

- [Bryce Canyon National Park](http://127.0.0.1:4178/world/courses/brca/#from-the-rim-to-the-floor) keeps the three-lap Navajo Loop circuit. Bryce Amphitheater adds walks, lodge roads and rim overlooks.
- [Grand Staircase–Escalante National Monument](http://127.0.0.1:4178/world/courses/hogb/) opens with The Hogback on Scenic Byway 12. The stage crosses the Escalante River before the exposed crest. Walk to Lower Calf Creek Falls in Explore.
- [Long Canyon](http://127.0.0.1:4178/world/courses/lcyn/) stays in the monument. Its stage follows Burr Trail Road between the Wingate walls. Visit Singing Canyon on foot or wake at [Slickrock camp](http://127.0.0.1:4178/world/courses/lcyn/#slickrock-camp).
- [Capitol Reef National Park](http://127.0.0.1:4178/world/courses/burr/#two-turns-below) takes the gravel switchbacks down the Waterpocket Fold. Choose a driver under the chase frame to locate a kart on the lower shelf.

There are 68 starts, including 16 guided drives. [Across the Staircase](http://127.0.0.1:4178/world/courses/hogb/?guide=16&distance=0&focus=guide#explore-paths) and [the return](http://127.0.0.1:4178/world/courses/burr/?guide=16&distance=0&focus=guide#explore-paths) follow 54.3 miles of connected ground between the three eastern stops. Both maps use the same coordinates and preserve the selected position when you reverse the route. Bryce has its own terrain.

The [Utah study](../geography/fieldwork/grand-staircase/README.md) holds 13 measured race options, 32 reference photographs, the rights records and the public survey inputs. The [four pages](src/staircase.mjs) show 20 comparisons. Each camera diagram belongs to the game view. See [the media guide](README.md#refresh-the-grand-staircase) to reproduce the two films, 4K images and timing traces.

## California Dreamin’

[Trip 02](http://127.0.0.1:4178/world/trips/california-dreamin/#stops) follows the California coast from north to south. The dashed line gives the playing order. [Aerial](http://127.0.0.1:4178/world/trips/california-dreamin/?map=satellite#stops) and [Elevation](http://127.0.0.1:4178/world/trips/california-dreamin/?map=relief#stops) show each race at its own scale, north up. The circles mark starts. The two stages end at squares.

- [Redwood National and State Parks](http://127.0.0.1:4178/world/courses/redw/#above-bald-hills-road) opens with three laps of Lady Bird Johnson Grove. Switch between the lap, Bald Hills Road and the walk over the timber bridge. The original REDW race and the BALD Explore area have different survey origins. The overlay places both on the same aerial using the two sets of projected coordinates.
- [Mendocino Headlands State Park](http://127.0.0.1:4178/world/courses/mend/#where-the-lap-leaves-the-shore) takes Heeser Drive past the bluffs. The lap turns into the village at Little Lake Street. Follow Village return in Explore for the longer loop via Main Street. The [three studies](http://127.0.0.1:4178/world/courses/mend/#route-study) compare the two loops and a short descent.
- [Point Sur State Historic Park](http://127.0.0.1:4178/world/courses/psur/#crossing-bixby-creek) is the destination of the southbound Highway 1 stage. Compare the Watch and driver cameras at Bixby Creek Bridge. The race ends on the highway. Explore continues to the station road and a walk to the lantern.
- [Leo Carrillo State Park](http://127.0.0.1:4178/world/courses/leoc/#one-crossing-two-levels) closes the trip at North Beach. The Mulholland descent joins Pacific Coast Highway above Arroyo Sequit. The beach road passes below it. The fitted surfaces are 3.95 m apart at the crossing.

The [study](../geography/fieldwork/california-dreamin/README.md) keeps the 13 race options, 20 aerial sheets, 27 reference photographs and measured approaches. The [game build](../web/gpu/parks/california/README.md) supplies 66 Explore starts, including 16 guides. At 24 stops the walker starts separately from the kart. [The course pages](src/california.mjs) pair 21 reference photographs with game views and locate each game camera. See the [capture instructions](README.md#refresh-california-dreamin) for the 4K race frames and the [four shots in motion](http://127.0.0.1:4178/world/trips/california-dreamin/#four-races-in-motion).

## Grand Canyon Country

[Trip 09 in Arizona](http://127.0.0.1:4178/world/trips/grand-canyon-country/) opens on the in-game map. Select [Satellite](http://127.0.0.1:4178/world/trips/grand-canyon-country/?map=satellite#stops) for the Landsat view or [Elevation](http://127.0.0.1:4178/world/trips/grand-canyon-country/?map=relief#stops) to follow the volcanic field out to the rim. Each map pin and stop entry pairs the destination with its park and state. The dashed line shows trip order. Each clock starts and stops at a single park.

- [Walnut Canyon National Monument](http://127.0.0.1:4178/world/courses/waca/) opens with a 4.455 km approach through the pines. On foot, compare the three upper views with the photographed limestone walls. The driving route ends above the canyon.
- [Sunset Crater Volcano National Monument](http://127.0.0.1:4178/world/courses/sucr/#the-lap-beside-loop-road) has two separate maps at one stop. Switch between the original Lava Flow Trail circuit, the Bonito area and the overlay. The race runs three laps of 1.090 km. The long road belongs to Explore.
- [Wupatki National Monument](http://127.0.0.1:4178/world/courses/wupa/#explore-paths) climbs 8.700 km towards Doney. The two [Loop Road guides](http://127.0.0.1:4178/world/trips/grand-canyon-country/#loop-road-in-both-directions) follow the same 55.5 km in opposite directions. Choose a spot along one and open the corresponding point on the return drive. The [map exporter](tools/guide_maps.py) checks the two sets of 132,180 game positions against each other before drawing the same line in both directions. The return link subtracts the selected distance from the full length to the nearest centimetre.
- [Grand Canyon National Park](http://127.0.0.1:4178/world/courses/grca/#across-the-line) finishes the 7.825 km stage with a turn towards Grandview Point. The camera rises beyond the kart. Watch the [final 713 m with the score](http://127.0.0.1:4178/sound/music/#grandview-in-motion), or listen to [Grandview](http://127.0.0.1:4178/sound/music/#grandview) separately. Compare [five rim views](http://127.0.0.1:4178/world/courses/grca/#explore-views) and the [four route studies](http://127.0.0.1:4178/world/courses/grca/#route-study).

The [field archive](../geography/fieldwork/grand-canyon-country/README.md) holds the imagery, elevation, projected paths, credits, camera records and alternatives. The [terrain build](../web/gpu/parks/grand_canyon/README.md) connects those records to three landscapes, four timed routes and sixty Explore starts. The [Game Guide](src/canyon.mjs) reads the game paths and uses the [composed cameras](../web/gpu/parks/grand_canyon/cameras.json) for its view comparisons. The [capture procedure](README.md#refresh-grand-canyon-country) keeps the timing tables, race frames and browser movie together.

## Far West Texas

[Big Bend National Park, Texas](http://127.0.0.1:4178/world/trips/far-west-texas/) has four separate timed stages. The numbered pins stay in trip order on all three maps. The game illustration connects them in sequence. On the aerial and elevation maps the solid lines follow the actual race traces and the dashed line follows an untimed guide between the two canyons. The Chisos is a side trip on that drive.

- [Boquillas Canyon](http://127.0.0.1:4178/world/courses/boqu/) starts at the eastern end of the park. Choose the tunnel study under **Race and alternatives** to see the estimated road beneath the hillside.
- [Chisos Basin](http://127.0.0.1:4178/world/courses/chis/) crosses Panther Pass. The race profile and the overhead view share the tight switchbacks. The camera maps show where to enter for views of Casa Grande and the Window.
- [Ross Maxwell Scenic Drive](http://127.0.0.1:4178/world/courses/ross/#the-far-rim) shows the gap at Santa Elena from Sotol Vista. The skyline diagram uses the [measured fan of bearings](../geography/fieldwork/big-bend/profiles/sotol.json). It separates the foreground ridge from the distant limestone wall.
- [Santa Elena Canyon](http://127.0.0.1:4178/world/courses/elen/) follows the river. Compare the measured bridge deck with the bare terrain on its first line. The two other lines on every page are research alternatives.

[Explore paths](http://127.0.0.1:4178/world/courses/boqu/?guide=14&focus=guide#explore-paths) use one park map with 44 free starts and 16 guides. **Same spot in reverse** opens the equivalent position on the opposite guide. Each side has its own arrival names. [The extractor](tools/guide_maps.py) preserves distance along the original game path when drawing fewer points. [The guide checks](verify.mjs) compare the two directions at every retained turn. The road and paper map come from the [game bundles](../web/gpu/parks/big_bend/README.md).

The green shading on the in-game map uses a [single red and infrared grid](../geography/fieldwork/big-bend/maps/greenness.tif) for the whole park. It follows the river and the higher woods across survey boundaries. The exposed ridges and ravines come from the same terrain as the kart roads.

The [field archive](../geography/fieldwork/big-bend/README.md) keeps the camera credits, source records, geometry and reconstruction commands. [Map registration](../geography/fieldwork/big-bend/maps/layers.json) uses metres in NAD83 / UTM zone 13N. Gray marks USGS relief beyond the NAIP imagery. The two border sheets use the same grid as the original images. The [photo comparisons](src/comparisons.mjs) locate the game camera and the nearest arrival, independently of the photographer’s position.

The [race log](measurements/bend-frames.json) pairs the 58 driving images with distances from the HUD. The [map cameras](measurements/bend-plans.json) register the orthographic renders with the north-up aerials. [The track measurements](measurements/bend-lines.json) tie the playable profile to its survey and the exported game trace by checksum. Rebuild the [4K captures](README.md#refresh-far-west-texas) together when the route changes.

## Source images

The [source records](measurements/sources.json) contain the original links, credits, pixel dimensions and file checksums. All imagery is served locally. Source links in captions are optional.

- Samantha Laarman’s [Busy Skull Rock](https://commons.wikimedia.org/wiki/File:Busy_Skull_Rock_%2853371995375%29.jpg) and Preston Jordan Jr.’s [Skull Rock Area](https://commons.wikimedia.org/wiki/File:Skull_Rock_Area_%2851125932218%29.jpg) are public-domain National Park Service photographs. The corresponding game frames use the [face and fork records](../geography/fieldwork/joshua-tree/skull-rock/views.csv) with a 1.6 m eye height. Pair and Slide fit the two views to the photograph’s aspect ratio. Enlarge either image to see the full frame.
- Gary B. Edstrom released [Moki Dugway](https://commons.wikimedia.org/wiki/File:Moki_Dugway.jpg) to the public domain. It is record 04-006 in the [Cedar Mesa study](../geography/fieldwork/cedar-mesa/views.json). The game view uses the Moki Ascent overlook with the lens aimed down the shelf. The two views are approximate.
- The Hidden Valley background is a 640 × 480 m RGB export from [USDA NAIP via USGS](https://imagery.nationalmap.gov/arcgis/rest/services/USGSNAIPImagery/ImageServer) at 0.4 m output spacing, EPSG 26911. It illustrates the [survey](../geography/README.md). The service mosaic may change over time. The trail and both branches share the same fixed registration. The branch outlines use the plan coordinates in sand.csv and jump.csv. Their heights precede final banking and ramp lift.
- The three northern Blue Ridge profiles use their field study’s NAIP imagery. The six standalone circuits, Fighting Creek and the four Mojave stops use the [course window register](measurements/course-layers.json). Hidden Valley’s 1 m relief comes directly from the [game height grid](../elevation.dat) cut by [the terrain builder](../geography/terrain.py). The other three desert reliefs follow the game’s 8 m cells. At Bryce, the profile uses the Sunset Point aerial. The separate race and footpaths diagram uses the original [one-metre relief](../bryce/README.md). The original Mojave field sheets retain the earlier survey distances. The interactive profiles follow the timed race lines in [RaceRoute](../apple/World/RaceRoute.swift). For stages the first and last timed records exclude the grid apron and runoff. Heights are relative to the start.

For a source refresh, check the downloaded JPG against its original SHA-256 in the source records. The two NPS photographs retain their dimensions and use `cwebp -sharp_yuv -metadata icc -m 5 -q 92`. The Moki and Hidden Valley JPEGs are unchanged.

## Refresh the course atlas

Run a normal build first to stage the routes and paths. The authoring tools use the [Mac capture setup](README.md#refresh-selected-media). Use a new scratch directory with room for the full video masters. Set `revision` to the commit used to build the app. These commands start in the repository root under Bash.

```bash
set -euo pipefail
work=$(mktemp -d "${TMPDIR:-/tmp}/parkbound-courses.XXXXXX")
game="${PARKBOUND_APP:-$PWD/build/Parkbound.app}/Contents/MacOS/Parkbound"
studio="$PWD/game-guide/.work/Studio.app/Contents/MacOS/Studio"
revision=$(git rev-parse HEAD)   # only for an app built from this commit
node game-guide/build.mjs
bash game-guide/tools/studio.sh --build-only
mkdir -p "$work"/{Tour,Retakes,Starts,Films,Archive}
views=(ROMO WHSA YELL ACAD MORA LAVO JOTR AMBO KELS ARTD SHEN ABBT LINN GRSM)
grid=("${views[@]}" AKAK HILO HAVO COCR BOQU CHIS ROSS ELEN WACA SUCR WUPA GRCA)
for code in "${views[@]}"; do
  "$game" --race-smoke "$work/Tour" --stage-tour --course "$code" --4k > "$work/$code.log"
done
for code in ROMO ACAD YELL; do
  "$studio" "$work/Retakes" --course-views "$code" --4k > "$work/Retakes/$code.log"
done
"$studio" "$work/Plan" --course-plans --4k
"$studio" "$work/Grid" --course-grids "${grid[@]}" --4k
"$game" --region-smoke "$work/Starts/JOTR" --4k > "$work/Starts/JOTR.log"
for code in AMBO KELS ARTD; do
  "$game" --region-smoke "$work/Starts/$code" --district "$code" --4k > "$work/Starts/$code.log"
done
"$studio" "$work/Settled" --course-arrivals --4k
for code in ROMO WHSA YELL ACAD MORA LAVO Mojave; do
  "$studio" "$work/Films/$code" --course-film "$code" --4k
  bash game-guide/tools/movies.sh --course-only "$work/Films/$code" "$code"
done
for series in ridge island texas canyon; do
  "$studio" "$work/Archive/$series" "--$series-film" --4k
done
```

Inspect the 4K frames, including alternate views and each cut. The camera pass uses a different station on the same lap at three parks. Hidden Valley and Jumbo Rocks use settled Explore views at the recorded start positions. The movie encoder checks every 60 Hz frame against the master and verifies the stereo track. Keep the per-frame PSNR and SSIM logs in `game-guide/.work` until the export records each minimum beside the movie checksum. These measurements describe encoding quality. They cannot detect a camera passing through a tree in the source. When the replay and existing cuts agree, run `node game-guide/tools/course-media.mjs "$work" "$revision"`. A third argument limits the export to `views`, `plans`, `weather`, `starts`, `films` or `archive`.

Only refresh the surveys when the underlying data changes. Python needs NumPy, SciPy, pyproj, rasterio and requests. An optional list of window names limits the downloads.

```bash
python3 -B game-guide/tools/trace_laps.py
python3 -B game-guide/tools/course_layers.py "$work/surveys"
node game-guide/tools/terrain.mjs JOTR AMBO KELS ARTD
"$studio" "$work/Paper" --course-paper --4k
for plate in "$work"/Paper/*-map.png; do
  name=$(basename "$plate" .png)
  cwebp -quiet -m 5 -sharp_yuv -metadata icc -q 94 "$plate" -o "game-guide/references/courses/$name.webp"
done
node game-guide/verify.mjs --live
```

Run [the course browser test](tools/check-courses.js) on a fresh local tab. It checks the gallery, weather, arrivals, every guide, standalone detail links and both directions of each film cut. Stage the intended source changes before adding `--sources` to the verification command. The working images, sparse data caches, raw recordings and generated site stay local.

## Refresh the published studies

A normal guide build uses the committed maps, geometry, imagery and 4K plates. To regenerate them, run the following from the repository root with the [capture tools](README.md#refresh-selected-media) and the matching Parkbound Mac app. Keep the site on the loopback address.

```sh
bash game-guide/tools/studio.sh --maps --field-views --approaches
node game-guide/tools/atlas.mjs
node game-guide/tools/terrain.mjs
REFRESH=1 node game-guide/tools/export.mjs field
```

The offscreen map pass uses a temporary copy of the native map drawing source with the active pin cleared. Hover and focus move the selection on the page. The thirteen exported sheets are 4524 × 2916. The field plates are 3840 × 2160.

### Park and state labels

The [directory](http://127.0.0.1:4178/world/map/#itineraries) and each itinerary use the same two-line labels. The original game sheet is available under **Map credits**. The game still supplies the art, shield positions, stop order and destinations. The guide draws the text so it stays sharp at any zoom. The pin and its label open the same page.

1. Check the actual start or landmark against the field study and the responsible agency's map. Use the state at that point. A trip can cross several parks, and one park can cross a state line. On [Blue Ridge Run](http://127.0.0.1:4178/world/trips/blue-ridge-run/#stops), the [three units](../geography/fieldwork/blue-ridge/study.json) include two Blue Ridge Parkway stops, one in Virginia and the other in North Carolina.
2. Add the full place name and state in [locations.mjs](src/locations.mjs). Use the game code where one exists and the catalogue ID for a preview. Include a compact name for narrow maps when needed. Keep the stop, race and Explore titles in their own records. A stop that spells out the entire park needs only the state above its title.
3. Set each label's left edge, top edge and width on the native 754 × 486 sheet. A short second line can identify the local landmark. Place the box beside its shield, clear of the other shields, route, compass and scale. Add a location for any new photo series with known camera positions. Leave general menus and multi-park footage unassigned.
4. Refresh the backgrounds with the matching game build. Use the trip ID in place of `all` to refresh one. The exporter checks the measured pin positions and race and Explore destinations before writing the images.

```sh
bash game-guide/tools/studio.sh --map-base all
node game-guide/tools/atlas.mjs --bases
node game-guide/verify.mjs --live
```

Review the full map, its directory card and the narrow layout. Check the original and compact names, the route between stops, the linked page and search results. Island Time also has independent satellite and elevation views.

Some stops require a more specific source than the trip title.

- [Diablo Lake](https://www.nps.gov/places/diablo-lake-overlook.htm) is in Ross Lake National Recreation Area. [Ebey’s Landing](https://www.nps.gov/ebla/index.htm) is a national historical reserve.
- [Point Sur](https://www.parks.ca.gov/?page_id=565) is a state historic park. The [Redwood grove](https://www.nps.gov/places/lbjtrailhead.htm) uses the joint national and state park name.
- [Valley of the Gods](https://www.blm.gov/visit/valley-gods) and Moki Dugway share the Cedar Mesa landscape. The [Muley Point overlook](https://www.nps.gov/glca/planyourvisit/muley-point.htm) has its own Glen Canyon National Recreation Area label. Compare the [BLM Utah boundaries](https://gis.blm.gov/utarcgis/rest/services/NLCS/BLM_UT_NMNCA/MapServer/1) with the actual coordinates when naming a monument.
- The Hilo Bay race circles the county’s [Liliʻuokalani Gardens](https://www.parks.hawaiicounty.gov/Home/Components/FacilityDirectory/FacilityDirectory/574/3283). The [local study](../docs/road-trips/research/hilo-bay/brief.md) shows how the Explore drive extends along the peninsula.

### Skull Rock sculpture

The rotatable study samples the original [sculpture](../web/gpu/parks/skull/art/skull.cpp) at its base and carved stages. It uses a 9 cm grid and surface nets to illustrate the two fields. The [game mesh generator](../web/gpu/parks/skull/src/form.py) separately applies surface detail, placement and simplification. The study writes only to the Game Guide.

```sh
mkdir -p game-guide/.work
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun --sdk macosx clang++ -std=c++20 -O3 game-guide/tools/carving.cpp -o game-guide/.work/carving
game-guide/.work/carving > game-guide/.work/stone.bin
cp game-guide/.work/stone.bin game-guide/measurements/stone.bin
node game-guide/verify.mjs --live
```

For the optional interaction checks, open the local guide in an isolated Playwright CLI session and run `run-code --filename game-guide/tools/check-atlas.js`. The checks exercise map pins, direct links, photo comparison, rotation, search, route controls and multiple screen widths. Run `run-code --filename game-guide/tools/check-field.js` for the eight route options, all numbered observations, the deck, archive, camp positions, responsive views and copied links. Both tests substitute a clipboard in the test tab.
