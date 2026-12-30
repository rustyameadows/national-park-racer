# Parkbound Game Guide

[Read the public Game Guide](https://parkbound-guide.rameadows.chatgpt.site/) · [Game icons](https://parkbound-guide.rameadows.chatgpt.site/interface/icons/) · [Type comparisons](https://parkbound-guide.rameadows.chatgpt.site/interface/type-study/)

An illustrated reference to the game. The twelve chapters cover sixty numbered pages. The World adds an unnumbered [atlas](WORLD.md) with a page for every itinerary, race and proposed stop. The reference follows the Mac game in this checkout, including the compact controller layout.

## Read it

From the repository root, use Node.js 20 or newer and Python 3.9 or newer. No package installation, running game, cloud service or account is required.

```sh
node game-guide/serve.mjs
```

Open [the Game Guide](http://127.0.0.1:4178/). The server listens on IPv4 loopback and serves only `game-guide/_site`. Set `PORT` to use a different local port. Stop it with Control-C.

- [Interface](http://127.0.0.1:4178/interface/) groups the Mac screens by activity. Open [the desk](http://127.0.0.1:4178/interface/screens/desk/) to compare keyboard, full-size controller and Zero 2 prompts. The tabs switch views of the same screen. Left and Right move between screens. Click the image to inspect a detail at 1:1, drag to pan and press Escape to fit.
- [Game icons](http://127.0.0.1:4178/interface/icons/) groups the Mac symbols, controller prompts and artwork by use. Search by label, code or activity. Open a tile to copy its link or follow its in-game example. Use **Designer CSV** to export the visible selection with names, identifiers, uses and sources. The CSV contains text only.
- [Compare Parkbound 0.218](http://127.0.0.1:4178/interface/type-study/) on the desk, Race setup, Blue Ridge Run, the race HUD and a Lost & Found letter. Press **C** for Current, **A** for Trail signs or **B** for Travel print. The arrows and the screen title let you change screens while keeping the same treatment. Switch at 1:1 to hold the same position. Choose a close-up or mark any part of the image to compare matching crops.
- Choose **Mark** to click a point or drag a box. With the keyboard, use the arrows, Shift for single pixels, then Enter. **Copy marked link** includes the coordinates on the 3840 × 2160 frame. Type a comment and choose **Copy note** to paste the screen name, comment and link into chat. The URL carries the view and the position or box. The site never stores or sends the comment. Clear removes the mark.
- [Standalone courses](http://127.0.0.1:4178/world/courses/#standalone-courses) opens the six Quick Race laps. Try [Mount Rainier](http://127.0.0.1:4178/world/courses/mora/) for the film, the trail fit and the turn below the vista. The same [course controls](WORLD.md#reviewing-a-race) work throughout the atlas.
- [Mojave Madness](http://127.0.0.1:4178/world/trips/mojave-madness/) begins with the four parks and their race lengths. Choose a stop, compare the game and aerial maps, then follow one of 25 guides from the 58 Explore starts. The [capture notes](WORLD.md#refresh-the-course-atlas) cover Mojave, Blue Ridge and the standalone laps.
- [Researching a place](http://127.0.0.1:4178/world/field-guide/) follows the [agent field guide](../docs/road-trips/field-guide.md). [Search the park archive](http://127.0.0.1:4178/world/archive/) by place, landmark, source ID, photographer or campsite. For example, [Jumbo Rocks 14](http://127.0.0.1:4178/world/archive/?find=Jumbo%20Rocks%2014#lookup) shows the label, kart arrival and matching survey and photo records for that site. Open a place to browse evidence, builders and game files on GitHub. The chain icon next to the search field copies a link to the query.
- [High Sierra](http://127.0.0.1:4178/world/trips/high-sierra/) links Sequoia, Kings Canyon, Yosemite Valley and Tioga Pass. Compare the [opening through Tunnel Log](http://127.0.0.1:4178/world/courses/sequ/#explore-views) with the [route through the grove](http://127.0.0.1:4178/world/courses/sequ/#route-study). Choose a time in [Camera movement in the film](http://127.0.0.1:4178/graphics/quality/#sierra-camera-motion) to open the 4K recording on that frame.
- [Pacific Passage](http://127.0.0.1:4178/world/trips/pacific-passage/) crosses the North Cascades, two steel bridges and Admiralty Inlet. Compare [the two views of Diablo Dam](http://127.0.0.1:4178/world/courses/diab/#explore-views) and follow the [ferry](http://127.0.0.1:4178/world/trips/pacific-passage/#crossing-admiralty-inlet) from Coupeville to Port Townsend.
- [Canyon Country](http://127.0.0.1:4178/world/trips/canyon-country/#stops) climbs from the San Juan to Natural Bridges. Try [the two sides of Cedar Mesa](http://127.0.0.1:4178/world/trips/canyon-country/#two-sides-of-the-climb), [Rim camp at first light](http://127.0.0.1:4178/world/courses/goos/#rim-camp) and [three bridge profiles](http://127.0.0.1:4178/world/courses/nabr/#three-spans-at-the-same-scale).
- [The Grand Staircase](http://127.0.0.1:4178/world/trips/grand-staircase/#stops) follows four Utah races. Visit [Slickrock camp at sunrise](http://127.0.0.1:4178/world/courses/lcyn/#slickrock-camp) or [find the other karts at the Fold](http://127.0.0.1:4178/world/courses/burr/#two-turns-below).
- [California Dreamin’](http://127.0.0.1:4178/world/trips/california-dreamin/#stops) follows four local races down the coast. Compare the aerial and elevation maps, open the [crossing at Bixby Creek](http://127.0.0.1:4178/world/courses/psur/#crossing-bixby-creek) or see [both levels of the highway at Leo Carrillo](http://127.0.0.1:4178/world/courses/leoc/#one-crossing-two-levels). Search by landmarks such as Sequit Point or by the park, road or course name.
- [Grand Canyon Country](http://127.0.0.1:4178/world/trips/grand-canyon-country/) pairs each stop with its Arizona park. Switch the itinerary from the game map to satellite imagery or elevation. At [Sunset Crater](http://127.0.0.1:4178/world/courses/sucr/#the-lap-beside-loop-road), follow the short lap and the long drive through the same bend. At the [South Rim](http://127.0.0.1:4178/world/courses/grca/#across-the-line), watch the camera leave the kart at the finish.
- [Far West Texas](http://127.0.0.1:4178/world/trips/far-west-texas/) opens the four Big Bend races and the untimed drive between the canyons. Choose **Aerial** or **Elevation** on the itinerary. At [Sotol Vista](http://127.0.0.1:4178/world/courses/ross/#the-far-rim), compare the notch at the edge of the park with the view from Santa Elena. Select a stop for its race, Explore paths, camera positions and three local route studies.
- [Island Time](http://127.0.0.1:4178/world/trips/island-time/) opens four races on Hawaiʻi Island. Each page includes Explore starts, a ground and track comparison, two alternative lines and paired photographs. Switch the [race map](http://127.0.0.1:4178/world/courses/akak/#profile) between a straight-down game view and satellite imagery at the same scale. Follow a bend on the map to see the nearest race photo, or step through the photos to see each position marked on the road. Open [Explore paths](http://127.0.0.1:4178/world/courses/havo/#explore-paths) and move along a guide to save a link to that position. Expand **Game camera** beneath a pair to find the view on a map and open the nearest start.
- [Blue Ridge Run](http://127.0.0.1:4178/world/trips/blue-ridge-run/) has four local races and four Explore destinations. Open a stop for its course, the in-game camera views at each arrival and the original field study. Expand **Explore starts** and select a name to open its photograph. Escape returns to the same name in the list. Within the study choose either line, switch between the aerial and relief, select a location or move along the profile. The link by the location name preserves the line, distance and map settings.
- Select a chapter name to open its illustrated overview. The arrow beside it opens or closes its contents without changing the page. The chapter name above an article takes you back to its overview.
- Search with ⌘ K, Ctrl K or /. Try a driver, a place, a stamp, an item or a page number. A match inside a folded list opens that entry.
- Click a heading for its address. The link button at the top copies the current address. Enlarge an image to copy a link to that exact view. Links point to the local server.
- Inside an image, use the arrow keys, 1:1 and Escape. In the music page, select a cue to hear the score from that moment.
- On [The World](http://127.0.0.1:4178/world/), choose a map and open a pin. The [itinerary directory](http://127.0.0.1:4178/world/map/#itineraries) shows the park or landscape and state for each stop. Search for a park, state, stop or race to find its pages and Explore entries. The small link buttons save a particular point on a course, a photo comparison, an aerial detail or a rotation of Skull Rock. The address works on this Mac while the local server is running.

## Edit and verify

Edit a chapter under `game-guide/content/`. The order and counts are in `build.mjs`. The Vision, Characters and Driving & Karts use their existing articles as openers. The remaining chapters have unnumbered indexes with introductions and links in `content/chapters.mjs`. The World uses a custom map in `content/world.mjs` with additional pages in `content/places.mjs`. A page has a stable path, a title, an introduction, illustrated sections and a list of sources. Keep those sources tied to the game revision under review. The guide uses the park artwork, menu images and recordings only inside the document.

When adding a destination, [check the park and state](WORLD.md#park-and-state-labels) and register its map label in [locations.mjs](src/locations.mjs). Keep the game name and URL stable. Run the guide checks before committing.

```sh
node game-guide/build.mjs
node game-guide/verify.mjs --live
```

Refresh the open tab after a rebuild. After staging, add `--sources` to check repository links against the Git index and pinned game revisions. Run `node game-guide/verify.mjs` without a server to rebuild and check the files alone. The verifier follows page links and fragments, checks the navigation and media, and validates the saved 4K measurements. Live mode also checks local HTTP responses and media seeking. The generated site and capture workspace stay out of Git.

For browser coverage, open a fresh tab at the local site with Playwright CLI. Run `run-code --filename` on [the Mac interface](tools/check-screens.js), [the type comparisons](tools/check-type-study.js), [the icon grid](tools/check-icons.js), [all 46 course pages](tools/check-courses.js), [the atlas](tools/check-atlas.js), [the archive and field studies](tools/check-field.js) and [Far West Texas](tools/check-bend.js) in separate passes. For Washington, Utah, California or Arizona, open [High Sierra](http://127.0.0.1:4178/world/trips/high-sierra/), [Pacific Passage](http://127.0.0.1:4178/world/trips/pacific-passage/), [Canyon Country](http://127.0.0.1:4178/world/trips/canyon-country/), [The Grand Staircase](http://127.0.0.1:4178/world/trips/grand-staircase/), [California Dreamin’](http://127.0.0.1:4178/world/trips/california-dreamin/) or [Grand Canyon Country](http://127.0.0.1:4178/world/trips/grand-canyon-country/) first and run the same [trip checks](tools/check-bend.js) there. The checks use a private copy of the link text, preserve the system clipboard and test narrow layouts through 3840 × 2160.

The build reads the cast, tuning, route traces, forecast names, itinerary stops, Freestyle challenges and visitor letters from the game. Keep the original repository structure. When updating the reference, review the new game content, update the source revision in `build.mjs` and refresh the associated examples. Game sources at the foot of each page link to that revision. Fieldwork and road-trip research links track main. The builder generates the local archive from the source files. Commit the Game Guide source alongside the measurements. Keep `_site/`, review captures and private fonts local. The public edition has a separate export.

Allo Variable comes from `~/Library/Fonts/AlloVariable.ttf` or the path in `ALLO_FONT`. The local build uses a system fallback when Allo is unavailable. The licensed Allo file stays out of Git. Junicode 2 is included under the [SIL Open Font License](junicode-2/OFL.txt).

## Refresh Game icons

[The inventory](icons/catalog.csv) names each reference once. Keep the identifiers used in the game. [The index](src/icon-index.mjs) checks the Swift calls, park signs, items, portraits, photo assignments, visitor letters and stamp uses. [Example positions](icons/examples.mjs) use pixels from the upper left of a 3840 × 2160 capture. The index also locates stamps on the passport sheets. An absent system symbol is reported as missing.

On a Mac with Xcode, run `node game-guide/build.mjs --refresh-icons` after changing the drawings or text prompts. Review and commit the updated Parkbound sheet and its drawing order. The Mac generates the system preview in the ignored work directory. Other machines can build the list, game art and links from the repository. Use [the grid check](tools/check-icons.js) to exercise filtering, CSVs, link sharing and the marked screen viewer.

## Public edition

Build from the repository root with `node game-guide/build.mjs --public-out /absolute/path/to/site/dist`. Use a dedicated, empty output directory for the first export. Updates can reuse it if there are no stale files. The export only includes generated Guide pages and selected public assets. It omits the local Allo file and uses an installed face or the system fallback. The normal loopback server keeps its own copy.

Push new media to main first. [The exporter](tools/public.mjs) verifies the original captures, films, maps and artwork against the Git objects at `origin/main` and pins their public URLs to that commit. Navigation, search, game icons, generated path maps, sound clips and the 3D viewer are served by the Site. Run [the shared Guide check](tools/check-shared.js) against a preview, publish the static directory to the existing Parkbound Game Guide on ChatGPT Sites, and repeat in a signed-out browser. A push to GitHub alone does not update the Site.

## Images, sound and measurements

- `assets/` contains the selected 3840 × 2160 WebP illustrations. The Mac game supplies the environments, interface, gestures and driver models. `tools/Studio.swift` also frames the live scenes from alternate camera angles, verifies saved viewpoints against the photo assignments and checks trick outcomes through normal inputs. It uses an offscreen target and a separate, empty session.
- Original illustrations and angle studies are linked from [art](../art/README.md) and labeled separately. The Hidden Valley comparison projects the [trail](../geography/hidden-valley.geojson) onto the same coordinate system as the [race path](../geography/line.csv). The course guide draws the lines staged by [the game's route tool](../apple/Tools/stage_routes.py).
- The H.264 clips in `movies/` keep the native image size. High Sierra, Pacific Passage, Canyon Country, Rim sunrise, The Grand Staircase, Slickrock sunrise and California Dreamin’ carry stereo game sound. Grandview carries the isolated game score. The other clips are silent. Gameplay runs on a 60 fps capture timeline. The twelve gesture studies run at 30 fps. These rates describe the files, independent of the display’s live frame rate.
- The audio players read the game’s `sounds/`, `explore/` and `apple/Audio/` samples. `music/loose-gravel.m4a` is the isolated AAC export of the project’s [original trailer score](../apple/Tools/freestyle/README.md), generated from `score.py`. It is labeled as trailer music. [Grandview](http://127.0.0.1:4178/sound/music/#grandview) is a separate [in-game score](../apple/Tools/grandview/README.md). The 27-second listening example follows a 30 m/s approach to the South Rim finish. [Grandview in motion](http://127.0.0.1:4178/sound/music/#grandview-in-motion) uses the [actual remaining metres](measurements/grandview-approach.json) from Maple’s Watch run. Each sample controls 800 stereo frames at 48 kHz. The five jumps land on the first frame at 695, 515, 124, 32 and 0 metres or closer.
- [The measurement table](measurements/races-4k.json) covers all 46 races through [Parkbound 0.17.0 build 31](https://github.com/rustyameadows/national-park-racer/commit/5ea5767012b20b75900e4250ca3e5a489d4efad3) on Apple M1 Pro. A fixed-camera comparison and two passes over the same moving approach sample the upper 45% of each frame. The game’s [stability test](../apple/Tests/test-stability.py) sets the acceptance thresholds.

## Refresh the Mac screens

[The screen list](content/screens.mjs) owns the groups, entry points, state descriptions, image paths and source files. Keep the screen ID and view suffix stable for shared links. The first image supplies the preview. The screen pages use the same local files as the rest of the Guide. They sit outside the numbered chapters. To refresh just the previews, run `node game-guide/tools/screen-media.mjs` before rebuilding.

Use a matching [Mac build](../apple/README.md) and checkout for new captures. The game’s built-in checks export menu and gameplay frames. [Studio](tools/InterfaceCapture.swift) renders additional states offscreen with the game’s SwiftUI overlay and Metal renderer. Sample progress, postcards and simulated controllers make the examples repeatable. A controller picture shows the button prompts for that layout. It does not test a physical device.

From the repository root, use a fresh scratch directory for the raw 4K files. Allow several GB for the intermediate PNGs and race movie. The export uses `cwebp`. Each section can be run independently after setting the two variables.

```sh
game="${PARKBOUND_APP:-$PWD/build/Parkbound.app}/Contents/MacOS/Parkbound"
export PARKBOUND_CAPTURES="$(mktemp -d "$TMPDIR/parkbound-screens.XXXXXXXX")"

# Menus and additional native views
"$game" --menu-smoke "$PARKBOUND_CAPTURES/menus" --4k
bash game-guide/tools/studio.sh --interface
node game-guide/tools/screen-media.mjs --captures

# In-game frames shared across chapters
"$game" --menu-smoke "$PARKBOUND_CAPTURES/records" --4k --trip-bests --canyon-country
"$game" --visit-smoke "$PARKBOUND_CAPTURES/places" --4k
"$game" --flight-smoke "$PARKBOUND_CAPTURES/flight" --4k
"$game" --split-smoke "$PARKBOUND_CAPTURES/split" --4k
"$game" --race-smoke "$PARKBOUND_CAPTURES/passage" --4k --ferry-smoke
"$game" --race-smoke "$PARKBOUND_CAPTURES/canyon" --4k --stage-tour --course GRCA
"$game" --region-smoke "$PARKBOUND_CAPTURES/mesa" --4k --district GOOS --review-stops 0
"$game" --race-movie "$PARKBOUND_CAPTURES/racefilm" --4k
node game-guide/tools/screen-media.mjs --gameplay
```

Rebuild and [verify the Guide](#edit-and-verify). Inspect the full-size views, including the selected row, button names, item status and first and last grid rows. Check a marked link after resizing. Keep the WebP originals and previews in Git. Discard the temporary capture directory and the generated PNGs in `game-guide/.work/studio/interface/` after review.

## Refresh the Parkbound type comparisons

The [type study](content/type-study.mjs) defines the faces, variable axes, size adjustments and native pixel rectangles for the five screens. Current follows the Mac game’s font calls. A and B are proposals. The study uses the same art, layout and game state for each set, including the 48 mph draft at Joshua Tree. The Guide’s own text stays in Allo and Junicode.

The checked-in images are enough to read the Guide. To reproduce them, use the matching Mac build, Xcode, `cwebp` and the [Parkbound 0.218 variable fonts](https://github.com/rustyameadows/parks-font/tree/abd779946b80d508ad4a17e509a6a37d817dcef2/fonts/variable). The renderer looks in `../parks-font/fonts/variable` next to the game checkout. Set `PARKBOUND_FONTS` to use a different folder. [Core Text](tools/TypeStudy.swift) registers Trail, Sans, Postcard and both Serif faces for the capture process and checks their paths, versions and axes.

From the game repository root, build the separate Guide target and render the three sets.

```sh
bash game-guide/tools/studio.sh --type-study
node game-guide/tools/type-study.mjs
```

[The preparation script](tools/prepare-type-study.mjs) routes font calls in private copies of the Swift views. If a source call changed, check the affected role before adjusting the match. Review the 3840 × 2160 PNGs in `game-guide/.work/type-study/{current,a,b}/interface/`. Check the longest menu labels, both lines of each map stop, the digits and the letter. Export to the local Guide only after review.

```sh
node game-guide/tools/type-study.mjs --export
node game-guide/verify.mjs --live --sources
```

Both Node commands for the study accept `current`, `a` or `b` to refresh one treatment. Keep the WebPs in `assets/type-study/`. The SVG close-ups read from the same 4K images. The scratch target, its resource link, raw captures and original fonts stay out of Git.

## Refresh the itineraries and full trip records

[Personal bests](http://127.0.0.1:4178/progression/records/#full-trip-bests) shows a real four-race finish in each mode, then both times on the itinerary after loading the test save. The game, the [stop captions](../docs/road-trips/catalog.json) and the captures are from [5d8e7d7f](https://github.com/rustyameadows/national-park-racer/commit/5d8e7d7f6916f285fc5e4e2b4181e838b6d1b27d). The test runs with its own in-memory profile. It never writes to the player's save.

A stop's `caption` contains the park and state, the shorter line for narrow spaces, the local title and the box on the 754 × 486 sheet. The game and the guide use the same coordinates. Check the park against [the location index](src/locations.mjs), keep the shield positions fixed and leave room for all three connecting lines.

```sh
set -e
app="${PARKBOUND_APP:-$PWD/build/Parkbound.app}"
game="$app/Contents/MacOS/Parkbound"
capture="$(mktemp -d "$PWD/build/TripReview.XXXXXX")"
apple/Tests/RoadTripTests.sh
"$game" --menu-smoke "$capture/records" --trip-bests --4k
"$game" --menu-smoke "$capture/menus" --4k
PARKBOUND_CAPTURES="$capture" REFRESH=1 node game-guide/tools/export.mjs records
PARKBOUND_CAPTURES="$capture" REFRESH=trips node game-guide/tools/export.mjs menus
PARKBOUND_CAPTURES="$capture" REFRESH=arrivals node game-guide/tools/export.mjs menus
PARKBOUND_APP="$app" bash game-guide/tools/studio.sh --maps
node game-guide/tools/atlas.mjs
PARKBOUND_APP="$app" bash game-guide/tools/studio.sh --map-base all
node game-guide/tools/atlas.mjs --bases
```

For just the ten itinerary screens add `--itineraries` to the menu capture and skip the arrivals export.

## Refresh High Sierra

[Trip 08](http://127.0.0.1:4178/world/trips/high-sierra/#stops) has three road stages and the existing Cook’s Meadow Loop. The [High Sierra survey](../geography/fieldwork/high-sierra/README.md) records the four race lines, eight alternatives and 32 field photos with credits. The Valley race uses the coordinate frame of its [original chart](../geography/tour/charts/YOSE-line.csv). The Game Guide checks every vertex against that chart before drawing the loop on the aerial. For the two meadow views, Studio measures 421 m and 1,007 m along the projected line and aims at the Half Dome and Yosemite Falls coordinates in the [sightline survey](../geography/fieldwork/high-sierra/profiles/sightlines.json). Both use the playable walk at eye height. The photographs show the same subjects from other positions.

The [4K table](http://127.0.0.1:4178/graphics/quality/#high-sierra-at-4k) records offscreen Metal timings for all four races, 16 moving split-screen windows and 12 guide starts. [Solo races in motion](http://127.0.0.1:4178/graphics/quality/#sierra-solo-motion) keeps the first run and six repeats in order. [Split screen in motion](http://127.0.0.1:4178/graphics/quality/#sierra-split-motion) uses seven further launches for four windows in each race. Each window covers both seats. The raw timings stay in [the measurement file](measurements/high-sierra-gpu.json). Each run covers 120 frames. Compare peak time and the number of runs with a frame over 33.3 ms. A single brief stall can disappear in a median. The images cover all 51 road arrivals and 60 camera sweeps. The [Moro Rock comparison](http://127.0.0.1:4178/graphics/light/#high-sierra) uses the same summit approach from SEQU camera 07 at golden hour and at night. Each three-second film segment has a fresh race clock. The sound comes from the same game state as the picture.

The camera check follows the scenery across consecutive frames of the [film](http://127.0.0.1:4178/world/trips/high-sierra/#four-races-in-motion). Comparing two identical runs can miss a zoom that occurs on the same tick in both. The [motion table](http://127.0.0.1:4178/graphics/quality/#sierra-camera-motion) uses the H.264 copy seen in the browser. It records the file hash, verifies a four-pixel control offset in each shot and ignores the three cuts. The position and timer corners are masked. Use Python with NumPy and OpenCV and set `FFMPEG` if the decoder is outside your path. Choose a film time in the table to pause on a frame. Use the arrows to step through the recording and copy the link for a specific view. Shared frame numbers start at 1. The report and capture filenames start at 0. Save the full readings outside the site. They also include the strongest local movement by tile for frame-by-frame inspection.

For comparison, build 28 recorded two solo frames over 33.3 ms at Cook’s Meadow, peaking at 48.0 ms. The second split start peaked at 40.1 ms. In the intermediate build 29 the first Kings Canyon run recorded consecutive frames at 38.86 and 41.29 ms in solo and 54.40 and 86.90 ms in the split start. Those four samples prompted the repeated launches below. These are offscreen GPU measurements on an M1 Pro. Display timing needs a separate test.

Run from the repo root against the matching signed app. Keep the captures outside the published site and regenerate the two map layers together.

```sh
set -eo pipefail
app="${PARKBOUND_APP:-$PWD/build/Parkbound.app}"
capture="$(mktemp -d "$PWD/build/HighSierra-review.XXXXXX")"
revision="$(git rev-parse HEAD)"
pass="$capture/park"
game="$app/Contents/MacOS/Parkbound"
apple/Tests/HighSierra4K.sh "$app" "$pass"
# Keep the original timings. Each repeat uses a fresh process and the same four replays.
mkdir -p "$pass/Repeats"
for n in 1 2 3 4 5 6 ; do
  "$app/Contents/MacOS/Parkbound" --race-smoke "$pass/Repeats/$n" --profile --high-sierra --4k | tee "$pass/Repeats/$n.log"
  "$app/Contents/MacOS/Parkbound" --split-smoke "$pass/Repeats/split-$n" --profile --high-sierra --4k | tee "$pass/Repeats/split-$n.log"
done
"$game" --race-smoke "$pass/Forecast" --high-sierra --local-forecast --4k
"$game" --menu-smoke "$capture/menus" --4k
"$game" --menu-smoke "$capture/bests" --4k --high-sierra --trip-bests
python3 -B apple/Tools/ridge_cards.py "$pass/Angles" --app "$app" --high-sierra --encode-only --compare
PARKBOUND_APP="$app" bash game-guide/tools/studio.sh --build-only
studio="$PWD/game-guide/.work/Studio.app/Contents/MacOS/Studio"
mkdir -p "$pass/Plans" "$capture/races"
"$studio" "$pass/Plans" --sierra-plans --4k
"$studio" "$capture/races" --sierra-film --4k
bash game-guide/tools/movies.sh --sierra-master "$capture/races"
"$pass/review" "$capture/races" --sierra-film
cp "$capture/races/Sierra.json" game-guide/measurements/sierra-sound.json
bash game-guide/tools/movies.sh --sierra-only "$capture/races/High-Sierra.mp4"
"$pass/review" "$capture/races" --sierra-film game-guide/movies/high-sierra.mp4
python3 -B game-guide/tools/check_sierra_motion.py "$capture/races/High-Sierra.mp4" --json "$capture/master-motion.json"
python3 -B game-guide/tools/check_sierra_motion.py game-guide/movies/high-sierra.mp4 --json "$capture/browser-motion.json" --summary game-guide/measurements/sierra-camera.json
node game-guide/tools/measure-render.mjs "$pass" "$revision" --high-sierra
PARKBOUND_SIERRA="$pass" PARKBOUND_MENUS="$capture/menus" REFRESH=sierra node game-guide/tools/export.mjs menus races sierra
python3 -B game-guide/tools/local_layers.py high-sierra
# Update both layers together after a change to the itinerary map.
PARKBOUND_APP="$app" bash game-guide/tools/studio.sh --maps
node game-guide/tools/atlas.mjs
PARKBOUND_APP="$app" bash game-guide/tools/studio.sh --map-base high-sierra
node game-guide/tools/atlas.mjs --bases
node game-guide/verify.mjs
```

## Refresh Pacific Passage

[Trip 05](http://127.0.0.1:4178/world/trips/pacific-passage/) uses the [Washington field archive](../geography/fieldwork/pacific-passage/README.md) and the [game export](../web/gpu/parks/pacific_passage/README.md). The three regional maps have 51 starts and 12 guides. The fourth race keeps the original Hall of Mosses circuit. In its film the distance is measured along the lap from the timing line. The archival trail station wraps inside the lap.

The [4K timings](http://127.0.0.1:4178/graphics/quality/#pacific-passage-at-4k) cover offscreen drawing on an M1 Pro, including 16 moving split-screen sequences. The [film](movies/pacific-passage.mp4) uses a 60 Hz simulation clock. It has four 180-frame shots and the original stereo game output. The [ferry](http://127.0.0.1:4178/world/trips/pacific-passage/#crossing-admiralty-inlet) is separate from the races.

Use the signed game, matching tools and FFmpeg from the repository root. Allocate a new capture directory for each run. The final verification uses the generated site on this Mac.

```sh
set -e
app="${PARKBOUND_APP:-$PWD/build/Parkbound.app}"
capture="$(mktemp -d "$PWD/build/PacificPassage-review.XXXXXX")"
revision="$(git rev-parse HEAD)"
pass="$capture/park"
game="$app/Contents/MacOS/Parkbound"
apple/Tests/PacificPassage4K.sh "$app" "$pass"
"$game" --race-smoke "$pass/Forecast" --pacific-passage --local-forecast --4k
"$game" --menu-smoke "$capture/menus" --4k
python3 -B apple/Tools/ridge_cards.py "$pass/Angles" --app "$app" --pacific-passage --encode-only --compare
PARKBOUND_APP="$app" bash game-guide/tools/studio.sh --build-only
studio="$PWD/game-guide/.work/Studio.app/Contents/MacOS/Studio"
mkdir -p "$pass/Plans" "$capture/races"
"$studio" "$pass/Plans" --passage-plans --4k
"$studio" "$capture/races" --passage-film --4k
bash game-guide/tools/movies.sh --passage-master "$capture/races"
cp "$capture/races/Passage.json" game-guide/measurements/passage-sound.json
bash game-guide/tools/movies.sh --passage-only "$capture/races/Pacific-Passage.mp4"
"$pass/review" "$capture/races" --passage-film game-guide/movies/pacific-passage.mp4
node game-guide/tools/measure-render.mjs "$pass" "$revision" --pacific-passage
PARKBOUND_PASSAGE="$pass" PARKBOUND_MENUS="$capture/menus" REFRESH=passage node game-guide/tools/export.mjs menus races passage
python3 -B game-guide/tools/local_layers.py pacific-passage
# Update both layers together after a change to the itinerary map.
PARKBOUND_APP="$app" bash game-guide/tools/studio.sh --maps
node game-guide/tools/atlas.mjs
PARKBOUND_APP="$app" bash game-guide/tools/studio.sh --map-base pacific-passage
node game-guide/tools/atlas.mjs --bases
node game-guide/verify.mjs
```

## Refresh Canyon Country

[Trip 03](http://127.0.0.1:4178/world/trips/canyon-country/) uses scenery and films from [the game at 5d8e7d7f](https://github.com/rustyameadows/national-park-racer/commit/5d8e7d7f6916f285fc5e4e2b4181e838b6d1b27d). The [fieldwork](../geography/fieldwork/canyon-country/README.md) and [game export](../web/gpu/parks/canyon_country/README.md) supply the survey, race and camera records. The [race film](movies/canyon-country.mp4) follows the game clock across four three-second shots. [Sunrise](movies/rim-sunrise.mp4) follows the camp camera for sixteen seconds. Both are recorded offscreen with the game’s stereo effects at 3840 × 2160 on a 60 Hz timeline. The 4K frame times for the [races, split screen and guided drives](http://127.0.0.1:4178/graphics/quality/#mesa-live) were measured in the earlier live build [ecca6f6d](https://github.com/rustyameadows/national-park-racer/commit/ecca6f6dbffe17f004018858fbf787dd4b8b2be5).

Run with a matching signed app, the [film tools](tools/movies.sh), the WebP encoder and [game build dependencies](../web/gpu/parks/canyon_country/requirements.txt) from the repo root. Set `FFMPEG` if the encoder is outside your path. Allow space for the temporary 4K weather variations. The muted `--live` window requires uninterrupted focus. For an offscreen pass omit `--live` and the `measure-ridge.mjs` line. Keep the original revision on the last foreground recording. If the renderer has changed, label the recording as an earlier build and check the recorded commit explicitly. Replace it only after a new foreground run.

```sh
set -e
app="${PARKBOUND_APP:-$PWD/build/Parkbound.app}"
capture="$(mktemp -d "$PWD/build/CanyonCountry-review.XXXXXX")"
revision="$(git rev-parse HEAD)"
pass="$capture/park"
game="$app/Contents/MacOS/Parkbound"
apple/Tests/CanyonCountry4K.sh "$app" "$pass" --live
"$game" --race-smoke "$pass/Forecast" --canyon-country --local-forecast --4k
"$game" --menu-smoke "$capture/menus" --4k
python3 -B apple/Tools/ridge_cards.py "$pass/Angles" --app "$app" --canyon-country --encode-only --compare
PARKBOUND_APP="$app" bash game-guide/tools/studio.sh --build-only
studio="$PWD/game-guide/.work/Studio.app/Contents/MacOS/Studio"
mkdir -p "$pass/Plans" "$capture/races" "$capture/dawn"
"$studio" "$pass/Plans" --mesa-plans --4k
"$studio" "$capture/races" --mesa-film --4k
"$studio" "$capture/dawn" --rim-film --4k
bash game-guide/tools/movies.sh --mesa-master "$capture/races"
bash game-guide/tools/movies.sh --rim-master "$capture/dawn"
cp "$capture/races/Mesa.json" game-guide/measurements/mesa-sound.json
cp "$capture/dawn/Rim.json" game-guide/measurements/mesa-sunrise.json
bash game-guide/tools/movies.sh --mesa-only "$capture/races/Canyon-Country.mp4"
bash game-guide/tools/movies.sh --rim-only "$capture/dawn/Rim-Sunrise.mp4"
"$pass/review" "$capture/races" --mesa-film game-guide/movies/canyon-country.mp4
"$pass/review" "$capture/dawn" --rim-film game-guide/movies/rim-sunrise.mp4
node game-guide/tools/measure-render.mjs "$pass" "$revision" --canyon-country
node game-guide/tools/measure-ridge.mjs "$pass" "$revision" --canyon-country  # only after --live or --display-only
PARKBOUND_MESA="$pass" PARKBOUND_MENUS="$capture/menus" REFRESH=mesa node game-guide/tools/export.mjs menus races mesa
python3 -B game-guide/tools/mesa_sections.py
# Update both layers together after a change to the itinerary map.
PARKBOUND_APP="$app" bash game-guide/tools/studio.sh --maps
node game-guide/tools/atlas.mjs
PARKBOUND_APP="$app" bash game-guide/tools/studio.sh --map-base canyon-country
node game-guide/tools/atlas.mjs --bases
node game-guide/build.mjs
node game-guide/verify.mjs
```

To run the display pass separately, use `apple/Tests/CanyonCountry4K.sh "$app" "$capture/display" --display-only` and give that directory to `measure-ridge.mjs`. If the bridges change, compare the cross sections with the source first. Run `python3 -B game-guide/tools/mesa_sections.py --write` to update [their record](measurements/mesa-bridges.json) after accepting the geometry.

## Refresh The Grand Staircase

[Trip 04](http://127.0.0.1:4178/world/trips/grand-staircase/#stops) uses the [game at b994ab1f](https://github.com/rustyameadows/national-park-racer/commit/b994ab1f78c32491f51a4a0e06603b201849d177). The [Utah survey](../geography/fieldwork/grand-staircase/README.md) supplies the maps, grades, photo credits and sightlines. The [park build](../web/gpu/parks/staircase/README.md) describes the playable surfaces and records the road heights in [staircase-lines.json](measurements/staircase-lines.json). The [camera register](../web/gpu/parks/staircase/cameras.json) ties each angle to its arrival. Keep the original BRCA circuit and its AMPH Explore atlas distinct.

To refresh the media, start with a matching signed Release build. Run from the repository root. Keep the working files on local storage. Close other graphics jobs before profiling. The live test opens windows and needs focus throughout. It uses a temporary profile. Set `FFMPEG` to a build with libx264 if needed.

```sh
set -e
app="${PARKBOUND_APP:-$PWD/build/Parkbound.app}"
capture="$(mktemp -d "$PWD/build/Staircase-review.XXXXXX")"
revision="$(git rev-parse HEAD)"
pass="$capture/park"
game="$app/Contents/MacOS/Parkbound"
apple/Tests/GrandStaircase4K.sh "$app" "$pass" --live
"$game" --race-smoke "$pass/Forecast" --grand-staircase --local-forecast --4k
"$game" --menu-smoke "$capture/menus" --4k
python3 -B apple/Tools/ridge_cards.py "$pass/Angles" --app "$app" --grand-staircase --encode-only --compare
PARKBOUND_APP="$app" bash game-guide/tools/studio.sh --build-only
studio="$PWD/game-guide/.work/Studio.app/Contents/MacOS/Studio"
mkdir -p "$pass/Plans" "$capture/races" "$capture/dawn"
"$studio" "$pass/Plans" --staircase-plans --4k
"$studio" "$capture/races" --staircase-film --4k
"$studio" "$capture/dawn" --sunrise-film --4k
bash game-guide/tools/movies.sh --staircase-master "$capture/races"
bash game-guide/tools/movies.sh --sunrise-master "$capture/dawn"
cp "$capture/races/Staircase.json" game-guide/measurements/staircase-sound.json
cp "$capture/dawn/Sunrise.json" game-guide/measurements/staircase-sunrise.json
bash game-guide/tools/movies.sh --staircase-only "$capture/races/Grand-Staircase.mp4"
bash game-guide/tools/movies.sh --sunrise-only "$capture/dawn/Slickrock-Sunrise.mp4"
"$pass/review" "$capture/races" --staircase-film game-guide/movies/grand-staircase.mp4
"$pass/review" "$capture/dawn" --sunrise-film game-guide/movies/slickrock-sunrise.mp4
node game-guide/tools/measure-render.mjs "$pass" "$revision" --grand-staircase
node game-guide/tools/measure-ridge.mjs "$pass" "$revision" --grand-staircase
PARKBOUND_STAIRCASE="$pass" PARKBOUND_MENUS="$capture/menus" REFRESH=staircase node game-guide/tools/export.mjs menus races staircase
node game-guide/verify.mjs
```

For a separate display pass, run `apple/Tests/GrandStaircase4K.sh "$app" "$capture/display" --display-only` and use that directory for `measure-ridge.mjs`. If only the maps change, follow the California map commands below with `grand-staircase` as the base ID.

The [race film](movies/grand-staircase.mp4) cuts between four continuous three-second shots. Each uses the kart’s station and the game’s driving and ambient sounds. [Slickrock sunrise](movies/slickrock-sunrise.mp4) follows the 16-second camera move and its sound from the tent. Both are offline 4K60 captures. Read [live measurements](http://127.0.0.1:4178/graphics/quality/#staircase-live) separately for the 16-second samples of each race, split view and guide departure.

The [Burr Trail detail](http://127.0.0.1:4178/world/courses/burr/#two-turns-below) and [coordinates](measurements/staircase-fold.json) belong to the same 3840 × 2160 frame. The recorder takes the first frame with the highest count of separately visible rivals. Keep the lossless frame, positions and pixel counts together if the pack, camera or rock faces change.

## Refresh California Dreamin’

The [native 4K measurements](measurements/california-dreamin-gpu.json) and matching race frames come from [a5b34c4c](https://github.com/rustyameadows/national-park-racer/commit/a5b34c4cfaabd83e6e92aed1f68e1efa92573d55) on Apple M1 Pro. The [map and arrival labels](https://github.com/rustyameadows/national-park-racer/commit/697039477d37b13b2976870208a8aa2e01fa39bb) use the full park and state on the trip map. That update kept the same renderer and byte-identical game resources.

Use a Release app from the same game revision as the sources. The normal guide build reads the committed [map layers](../geography/fieldwork/california-dreamin/maps/layers.json), [race profiles](measurements/california-lines.json), pictures, film and measurements. To reproduce the terrain and desk cards, start with [the park build](../web/gpu/parks/california/README.md). The [World chapter](WORLD.md#california-dreamin) explains the two origins at Redwood and the two road levels at Leo Carrillo.

The [archive](http://127.0.0.1:4178/world/archive/?find=California%20Dreaming#lookup) recognises “California Dreaming” and “California Dreamin’”. In a checkout, `python3 -B geography/fieldwork/index/lookup.py "California Dreaming"` lists the four stops in trip order. Add `--files` to see the sources, menu art, maps and code.

To update the map, build the release from the same checkout, then run these commands from the repository root. The first pass records the positions of the four numbered markers. The second leaves room for the guide’s links. Check the full park name, state and course on each label.

```sh
bash game-guide/tools/studio.sh --maps
node game-guide/tools/atlas.mjs
bash game-guide/tools/studio.sh --map-base california-dreamin
node game-guide/tools/atlas.mjs --bases
```

Collect a new review from the repository root on a Metal Mac. Keep the full-size review directory on local storage. Set `FFMPEG` if the encoder with libx264 is outside the search path.

```sh
set -e
app="${PARKBOUND_APP:-$PWD/build/Parkbound.app}"
capture="$(mktemp -d)"
revision="$(git rev-parse HEAD)"
apple/Tests/California4K.sh "$app" "$capture/coast"
"$app/Contents/MacOS/Parkbound" --race-smoke "$capture/coast/Forecast" --california --local-forecast --4k
python3 -B apple/Tools/ridge_cards.py "$capture/coast/Angles" --app "$app" --california --encode-only --compare
"$app/Contents/MacOS/Parkbound" --menu-smoke "$capture/menus" --4k
PARKBOUND_APP="$app" bash game-guide/tools/studio.sh --build-only
studio="$PWD/game-guide/.work/Studio.app/Contents/MacOS/Studio"
mkdir -p "$capture/coast/Plans" "$capture/film"
"$studio" "$capture/coast/Plans" --california-plans --4k
"$studio" "$capture/film" --california-film --4k
bash game-guide/tools/movies.sh --california-master "$capture/film"
cp "$capture/film/Coast.json" game-guide/measurements/california-sound.json
"$capture/coast/review" "$capture/film" --california-film
bash game-guide/tools/movies.sh --california-only "$capture/film/California-Dreamin.mp4"
"$capture/coast/review" "$capture/film" --california-film game-guide/movies/california-dreamin.mp4
node game-guide/tools/measure-render.mjs "$capture/coast" "$revision" --california
PARKBOUND_CALIFORNIA="$capture/coast" PARKBOUND_MENUS="$capture/menus" REFRESH=california node game-guide/tools/export.mjs menus races california
node game-guide/verify.mjs
```

Each [course](http://127.0.0.1:4178/world/courses/redw/#grid-weather) has a weather comparison at the grid. Use the first frame after the eight stationary draws in `Profile` and `Forecast`. The two runs share the kart, lens, starting positions and time of day. The karts can diverge once they move.

The [movie](movies/california-dreamin.mp4) has four uninterrupted three-second takes at 3840 × 2160, 60 frames a second. The [recorder](tools/RaceSound.swift) advances the game’s [sound controls](../apple/Platform/DriveAudio.swift) from the grid. It renders the continuous engine, tire and environment loops to stereo. Each 60 Hz update covers 800 samples at 48 kHz. The [720 rows](measurements/california-sound.json) record distance along the race line in metres, engine gain, loudest tire gain, wind, running water and surf, in that order. The film shows that distance as you play or scrub each shot. A single master gain and 16 ms edge fades keep the level differences across the four shots. The native review checks the stereo timeline, cut frames, presentation times and image detail. Keep the HEVC master and raw frames local. The guide uses the H.264 copy.

The [offscreen report](measurements/california-dreamin-gpu.json) measures work on the GPU. For presentation timing, keep the screen awake, the game in front and other rendering idle. Use the same app and revision in a fresh directory. The additional table appears after all 24 live runs pass.

```sh
apple/Tests/California4K.sh "$app" "$capture/display" --display-only
node game-guide/tools/measure-ridge.mjs "$capture/display" "$revision" --california
node game-guide/verify.mjs
```

### Repeating a slow camera

The tables retain the full pass. In that run the 95th percentile reached 35.53 ms on **The two arches** (PSUR 14) and 37.15 ms on the pan at **Goat Island** (MEND 01). On the installed `69703947` build, five separate runs at 3840 × 2160 gave 19.85–20.03 ms for the guided drive (120 frames per run) and 19.09–25.68 ms for the pan (64 frames per run). These times cover GPU work only. They do not identify the cause of a delay or measure how long the image stayed on screen.

To repeat these views, leave the other rendering jobs idle. Use the same app and capture directory as above. Keep the camera before Goat Island so it starts in the same order.

```sh
python3 -c 'import json
shots = json.load(open("web/gpu/parks/california/cameras.json"))
print(json.dumps({"MEND": shots["MEND"][:2]}))' > "$capture/headlands.json"
game="$app/Contents/MacOS/Parkbound"
for pass in 1 2 3 4 5
do
  "$game" --region-smoke "$capture/arches-$pass" --district PSUR --4k --profile --review-stops 14
  "$game" --region-smoke "$capture/headlands-$pass" --district MEND --4k --profile --views-only --view-sweep --viewpoints "$capture/headlands.json"
done
```

## Refresh Grand Canyon Country

The park maps show the guide cards from [134dfa5a](https://github.com/rustyameadows/national-park-racer/commit/134dfa5a827ac3cd507d63dc645da4f65177bd39). All 16 drives were checked end to end. The reported minutes are estimates at the guide’s pace. This card update kept the same renderer and resources as the image checks.

Use the release and source commit you are measuring. Run these commands from the repository root. Start with an empty capture directory. Keep the full-sized test images, encoder intermediates and Xcode products local.

```sh
app="${PARKBOUND_APP:-$PWD/build/Parkbound.app}"
work="$PWD/game-guide/.work"
capture="$(mktemp -d)"
revision="$(git rev-parse HEAD)"
apple/Tests/GrandCanyon4K.sh "$app" "$capture/canyon" --live
python3 -B apple/Tools/ridge_cards.py "$capture/canyon/Angles" --app "$app" --grand-canyon --encode-only --compare
"$app/Contents/MacOS/Parkbound" --menu-smoke "$capture/menus" --4k
PARKBOUND_APP="$app" bash game-guide/tools/studio.sh --build-only
studio="$work/Studio.app/Contents/MacOS/Studio"
mkdir -p "$capture/canyon/Plans" "$capture/film"
"$studio" "$capture/canyon/Plans" --canyon-plans --4k
"$studio" "$capture/canyon" --canyon-lift --4k
cp "$capture/canyon/grandview-lift.json" game-guide/measurements/
"$studio" "$capture/film" --canyon-film --4k
"$capture/canyon/review" "$capture/film" --canyon-film
bash game-guide/tools/movies.sh --canyon-only "$capture/film/Grand-Canyon-Country.mp4"
"$capture/canyon/review" "$capture/film" --canyon-film game-guide/movies/grand-canyon-country.mp4
"$studio" "$capture/grandview" --grandview-film --4k
apple/Tests/GrandviewMusic.sh "$app/Contents/Resources" "$capture/grandview/Grandview.wav" "$capture/grandview/Grandview.json"
"${FFMPEG:-ffmpeg}" -v error -i "$capture/grandview/Grandview.mp4" -i "$capture/grandview/Grandview.wav" \
  -map 0:v:0 -map 1:a:0 -c:v copy -tag:v hvc1 -c:a aac -b:a 320k -movflags +faststart "$capture/grandview/Grandview-score.mp4"
"$capture/canyon/review" "$capture/grandview" --grandview-film
bash game-guide/tools/movies.sh --grandview-only "$capture/grandview/Grandview-score.mp4"
"$capture/canyon/review" "$capture/grandview" --grandview-film game-guide/movies/grandview.mp4
cp "$capture/grandview/Grandview.json" game-guide/measurements/grandview-approach.json
cp "$capture/grandview/Frame-0.png" "$capture/canyon/Approach.png"
node game-guide/tools/measure-render.mjs "$capture/canyon" "$revision" --grand-canyon
node game-guide/tools/measure-ridge.mjs "$capture/canyon" "$revision" --grand-canyon
PARKBOUND_CANYON="$capture/canyon" PARKBOUND_MENUS="$capture/menus" REFRESH=canyon node game-guide/tools/export.mjs menus races canyon
node game-guide/verify.mjs
```

The last complete [live table](http://127.0.0.1:4178/graphics/quality/#canyon-live) is from [e0c0724b](https://github.com/rustyameadows/national-park-racer/commit/e0c0724bd4d2fc702430f4cdaa1f1cc2576ed48e), before the juniper and limestone update. The Arizona [offscreen timings](measurements/grand-canyon-country-gpu.json) and [background comparisons](measurements/races-4k.json) use [516a5930](https://github.com/rustyameadows/national-park-racer/commit/516a5930abeb0157c6479c2376beaa66c091dc26).

The live table uses the display timestamps for the four races in solo and split screen and 16 guided drives. The `--live` phase opens the game. Keep the display awake and the game in front. Avoid running other graphics work during the tests. Each measurement covers about 16 seconds, including the interface. The script keeps `--frame-times` in each pacing log. The guide keeps the intervals between frames and between simulation updates in microseconds, with the absolute times removed. Its checks reproduce the percentiles, longest frame and motion error. Each strip shows the longest displayed frame in each of 64 equal time slices. The horizontal line marks 33.3 ms.

If the display locks or a presentation trace is incomplete, keep the offscreen review. On the same build with the screen unlocked, collect all 24 display runs again in a fresh folder. Use the revision of the game being timed.

```sh
display="$(mktemp -d)"
apple/Tests/GrandCanyon4K.sh "$app" "$display" --display-only
node game-guide/tools/measure-ridge.mjs "$display" "$revision" --grand-canyon
```

For both Arizona films, [UHDReview](../apple/Tests/UHDReview.swift) decodes every frame. It checks exact presentation times and compares 32,400 luma samples in the road scene between consecutive driving frames. It skips edits and leaves the finish to the camera-rise test. A change of more than four brightness levels at 1% or fewer of the samples flags a possible held frame. A passing result still needs a viewing at full size.

The uncut Grandview video keeps all 1,610 frames in order and carries the score from the master as a direct AAC copy. The browser check enforces 38 dB luma PSNR and 0.96 SSIM against every master frame, with separate PNG checks at two-second intervals, the flags and the last frame. It checks for a synchronized 48 kHz stereo track. The encoder also checks that the browser copy carries the same AAC samples as the master. The final 186 frames start at zero metres and include the camera rise and hold.

The two-pass browser encode gives more space to the moving forest and basalt at the start of the film. Each of 720 frames must stay above 38 dB luma PSNR and 0.96 SSIM against the HEVC master. Look in `.work/canyon.psnr` and `.work/canyon.ssim` for the per-frame readings. The native review also compares the two encodes to twelve uncompressed game frames. Use a build of FFmpeg with libx264 for the browser movie. Set `FFMPEG` to an absolute executable path if it is outside the search path. The [Grandview check](tools/GrandviewReview.swift) matches distant terrain across 159 pairs during the camera rise and 24 more after it settles. Each pair must pass on its own. The two film checks inspect all 720 timestamps and compare twelve frames with the native render, including the frames on either side of all three cuts. The file runs at 60 fps. The [4K timing page](http://127.0.0.1:4178/graphics/quality/#grand-canyon-country-at-4k) measures the GPU separately. [Card views](../web/gpu/parks/grand_canyon/cameras.json) come from the cold camera pass. The road, weather and ranger scenarios advance the scene clock.

To refresh the interactive itinerary map as well, run `PARKBOUND_APP="$app" bash game-guide/tools/studio.sh --maps` and `node game-guide/tools/atlas.mjs`, followed by `PARKBOUND_APP="$app" bash game-guide/tools/studio.sh --map-base all` and `node game-guide/tools/atlas.mjs --bases`. Review any changes to the other trips before committing. See [The World](WORLD.md#grand-canyon-country) for the source imagery, camera positions and distance measurements.

## Refresh Far West Texas

The park maps show the guide cards from [134dfa5a](https://github.com/rustyameadows/national-park-racer/commit/134dfa5a827ac3cd507d63dc645da4f65177bd39). All 16 drives were checked end to end. The reported minutes are estimates at the guide’s pace. This card update kept the same renderer and resources as the image checks.

Use the release and source commit you are measuring. Run these commands from the repository root. Start with an empty capture directory. Keep the full-sized test images, encoder intermediates and Xcode products local.

```sh
app="${PARKBOUND_APP:-$PWD/build/Parkbound.app}"
work="$PWD/game-guide/.work"
capture="$(mktemp -d)"
revision="$(git rev-parse HEAD)"
apple/Tests/BigBend4K.sh "$app" "$capture/texas"
python3 -B apple/Tools/ridge_cards.py "$capture/texas/Angles" --app "$app" --big-bend --encode-only --compare
"$app/Contents/MacOS/Parkbound" --menu-smoke "$capture/menus" --4k
PARKBOUND_APP="$app" bash game-guide/tools/studio.sh --build-only
studio="$work/Studio.app/Contents/MacOS/Studio"
mkdir -p "$capture/texas/Plans" "$capture/film"
"$studio" "$capture/texas/Plans" --texas-plans --4k
"$studio" "$capture/film" --texas-film --4k
"$capture/texas/review" "$capture/film" --texas-film
bash game-guide/tools/movies.sh --texas-only "$capture/film/Far-West-Texas.mp4"
"$capture/texas/review" "$capture/film" --texas-film game-guide/movies/far-west-texas.mp4
node game-guide/tools/measure-render.mjs "$capture/texas" "$revision" --big-bend
PARKBOUND_TEXAS="$capture/texas" PARKBOUND_MENUS="$capture/menus" REFRESH=texas node game-guide/tools/export.mjs menus races texas
node game-guide/verify.mjs
```

Use a build of FFmpeg with libx264 for the browser movie. Set `FFMPEG` to an absolute executable path if it is outside the search path. The two film checks inspect all 600 timestamps and compare twelve frames with the native render, including the frames on each side of all three cuts. The file runs at 60 fps. The [4K timing page](http://127.0.0.1:4178/graphics/quality/#big-bend-at-4k) measures the GPU separately. [Card views](../web/gpu/parks/big_bend/cameras.json) come from the cold camera pass. The road, weather and ranger scenarios advance the scene clock.

To refresh the interactive itinerary map as well, run `PARKBOUND_APP="$app" bash game-guide/tools/studio.sh --maps` and `node game-guide/tools/atlas.mjs`, followed by `PARKBOUND_APP="$app" bash game-guide/tools/studio.sh --map-base all` and `node game-guide/tools/atlas.mjs --bases`. Review any changes to the other trips before committing. See [The World](WORLD.md#far-west-texas) for the source imagery, camera positions and distance measurements.

## Refresh Island Time

From the repository root, start with a current signed [Mac build](../apple/README.md). These checks run offscreen. Use an empty island output directory. Keep the capture set and compiler files local.

```sh
app="${PARKBOUND_APP:-$PWD/build/Parkbound.app}"
work="$PWD/game-guide/.work"
mkdir -p "$work"
apple/Tests/IslandTime4K.sh "$app" "$work/island"
"$app/Contents/MacOS/Parkbound" --menu-smoke "$work/menus" --4k
PARKBOUND_APP="$app" bash game-guide/tools/studio.sh --build-only
"$work/Studio.app/Contents/MacOS/Studio" "$work/island/Plans" --island-plans --4k
"$work/Studio.app/Contents/MacOS/Studio" "$work/studio" --island-film --4k
"$work/island/review" "$work/studio" --island-film
bash game-guide/tools/movies.sh --island-only
"$work/island/review" "$work/studio" --island-film game-guide/movies/island-time.mp4
node game-guide/tools/measure-render.mjs "$work/island" "$(git rev-parse HEAD)" --island-time
REFRESH=1 node game-guide/tools/export.mjs island menus
REFRESH=island node game-guide/tools/export.mjs races
```

Use the exact game commit when refreshing the measurements. The [timing section](http://127.0.0.1:4178/graphics/quality/#island-time-at-4k) records offscreen Watch and split-screen drawing, every guided departure, and 53 start checks. The 22 additional pans replay both the camera and scene clock. They sample the whole frame, including moving water and the foreground. Repeat a [camera](measurements/island-views.json) by keeping its row in the matching district. Keep the [shot names](src/island-angles.mjs) in the same order. Regenerate the [game cards](../apple/Tools/ridge_cards.py) from fresh visits before reviewing a new release.

The silent Island Time film uses the racing camera at the falls, the seawall, the wet forest and Hōlei Pali. The source and the browser copy are checked against twelve native frames. Both should have 600 frames on a 60 Hz timeline. The guide reads the installed game cards from the checkout. See [The World](WORLD.md) for camera alignment and survey comparisons.

## Refresh selected media

The published files are ready to read. For a new capture, build [Parkbound for Mac](../apple/README.md) from the same game sources and use the relevant commands below from the repository root. Use an absolute path for `PARKBOUND_APP` when the bundle is elsewhere. These authoring steps use Xcode, Metal, `cwebp` and FFmpeg with libx264.

```sh
game="${PARKBOUND_APP:-$PWD/build/Parkbound.app}/Contents/MacOS/Parkbound"
work="$PWD/game-guide/.work"
mkdir -p "$work"
"$game" --menu-smoke "$work/menus" --4k
"$game" --race-smoke "$work/races" --all-courses --4k
"$game" --race-smoke "$work/weather" --all-courses --local-forecast --4k
"$game" --visit-smoke "$work/places" --4k
"$game" --flight-smoke "$work/flight" --4k
"$game" --split-smoke "$work/split" --4k
# The Blue Ridge pass needs an empty output directory. Leave its test windows
# active and finish other rendering first to measure the display cadence.
bash apple/Tests/BlueRidge4K.sh "${PARKBOUND_APP:-$PWD/build/Parkbound.app}" "$work/ridge" --live
"$game" --region-smoke "$work/utah" --utah --4k --viewpoints geography/fieldwork/cedar-mesa/cameras.json
"$game" --freestyle-smoke "$work/freestyle" --4k
"$game" --freestyle-smoke "$work/freestyle4k" --film --4k
"$game" --race-movie "$work/racefilm" --4k
"$game" --race-smoke "$work/stability" --stability --all-courses --4k
python3 -B apple/Tests/test-stability.py "$work/stability/stability.json" --4k --all-courses
```

The [4K timing section](http://127.0.0.1:4178/graphics/quality/#blue-ridge-at-4k) separates drawing cost from frames shown on screen. After the 4K pass, use `node game-guide/tools/measure-render.mjs "$work/ridge" "$(git rev-parse HEAD)"` with the exact revision of the tested game. It checks all 120 solo frame times for each race and the two-camera summaries. Solo and split cover different scenes.

The live tables use six pacing logs. Each log records the frames actually displayed. To update the table, supply the exact commit of the tested game. For a game built from the current clean checkout use `node game-guide/tools/measure-ridge.mjs "$work/ridge" "$(git rev-parse HEAD)"`. The importer checks both dimensions, every driver count and each of the guided starts. For an offscreen run, omit `--live` and keep the last measured display results. The guide labels the live race table with its earlier revision when the two sessions differ.

For the offscreen studies, compile once, then reuse the capture executable for the other views.

```sh
bash game-guide/tools/studio.sh
studio="$work/Studio.app/Contents/MacOS/Studio"
"$studio" "$work/studio" --course --4k
"$studio" "$work/studio" --photo-study --4k
"$studio" "$work/studio" --tricks --4k
"$studio" "$work/studio" --gestures --4k
"$studio" "$work/studio" --ridge-film --4k
```

Inspect the captures before replacing any published file. `tools/export.mjs` contains the exact choices for each group. Existing plates are skipped unless `REFRESH=1` is set. Use only the groups being refreshed.

```sh
REFRESH=1 node game-guide/tools/export.mjs cover studio study tricks menus races ridge weather split places utah flight freestyle racefilm
bash game-guide/tools/movies.sh
# Run both comparisons with the same 12 uncompressed source frames.
"$work/ridge/review" "$work/studio" --ridge-film
bash game-guide/tools/movies.sh --ridge-only
"$work/ridge/review" "$work/studio" --ridge-film game-guide/movies/blue-ridge.mp4
cp "$work/stability/stability.json" game-guide/measurements/races-4k.json
node game-guide/verify.mjs
```

The [trip footage](tools/RidgeFilm.swift) follows the game’s Watch camera with the full field at 60 simulation steps per second. The four cuts begin at a distance along each course. At the tunnel exit, lodge turn, viaduct and Fighting Creek, the check compares the beginning, midpoint and end of the shot to the original HUD render. Both encodes must have all 600 frames at the intended times. Use the live measurements for device performance.

Keep the app bundle, temporary PNGs, test logs, source movies and compiler cache out of the commit. The guide does not require them.
