# Parkbound game bible

A local illustrated reference to the game. The twelve chapters cover sixty numbered pages. The World adds an unnumbered [atlas](WORLD.md) with a page for every itinerary, race and proposed stop. The reference follows the Mac game in this checkout, including the compact controller layout.

## Read it

From the repository root, use Node.js 20 or newer and Python 3.9 or newer. No package installation, running game, cloud service or account is required.

```sh
node bible/serve.mjs
```

Open [the book](http://127.0.0.1:4178/). The server listens on IPv4 loopback and serves only `bible/_site`. Set `PORT` to use a different local port. Stop it with Control-C.

- [Researching a place](http://127.0.0.1:4178/world/field-guide/) follows the [agent field guide](../docs/road-trips/field-guide.md). [Search the park archive](http://127.0.0.1:4178/world/archive/) by place, landmark, source ID, photographer or campsite. For example, [Jumbo Rocks 14](http://127.0.0.1:4178/world/archive/?find=Jumbo%20Rocks%2014#lookup) shows the label, kart arrival and matching survey and photo records for that site. Open a place to browse evidence, builders and game files on GitHub. The chain icon next to the search field copies a link to the query.
- [Far West Texas](http://127.0.0.1:4178/world/trips/far-west-texas/) opens the four Big Bend races and the untimed drive between the canyons. Choose **Aerial** or **Elevation** on the itinerary. At [Sotol Vista](http://127.0.0.1:4178/world/courses/ross/#the-far-rim), compare the notch at the edge of the park with the view from Santa Elena. Select a stop for its race, Explore paths, camera positions and three local route studies.
- [Island Time](http://127.0.0.1:4178/world/trips/island-time/) opens four races on Hawaiʻi Island. Each page includes Explore starts, a ground and track comparison, two alternative lines and paired photographs. Switch the [race map](http://127.0.0.1:4178/world/courses/akak/#profile) between a straight-down game view and satellite imagery at the same scale. Follow a bend on the map to see the nearest race photo, or step through the photos to see each position marked on the road. Open [Explore paths](http://127.0.0.1:4178/world/courses/havo/#explore-paths) and move along a guide to save a link to that position. Expand **Game camera** beneath a pair to find the view on a map and open the nearest start.
- [Blue Ridge Run](http://127.0.0.1:4178/world/trips/blue-ridge-run/) has four local races and four Explore destinations. Open a stop for its course, the in-game camera views at each arrival and the original field study. Expand **Explore starts** and select a name to open its photograph. Escape returns to the same name in the list. Within the study choose either line, switch between the aerial and relief, select a location or move along the profile. The link by the location name preserves the line, distance and map settings.
- Select a chapter name to open its illustrated overview. The arrow beside it opens or closes its contents without changing the page. The chapter name above an article takes you back to its overview.
- Search with ⌘ K, Ctrl K or /. Try a driver, a place, a stamp, an item or a page number. A match inside a folded list opens that entry.
- Click a heading for its address. The link button at the top copies the current address. Enlarge an image to copy a link to that exact view. Links point to the local server.
- Inside an image, use the arrow keys, 1:1 and Escape. In the music page, select a cue to hear the score from that moment.
- On [The World](http://127.0.0.1:4178/world/), choose a map and open a pin. The [itinerary directory](http://127.0.0.1:4178/world/map/#itineraries) shows the park or landscape and state for each stop. Search for a park, state, stop or race to find its pages and Explore entries. The small link buttons save a particular point on a course, a photo comparison, an aerial detail or a rotation of Skull Rock. The address works on this Mac while the local server is running.

## Edit and verify

Edit a chapter under `bible/content/`. The order and counts are in `build.mjs`. The Vision, Characters and Driving & Karts use their existing articles as openers. The remaining chapters have unnumbered indexes with introductions and links in `content/chapters.mjs`. The World uses a custom map in `content/world.mjs` with additional pages in `content/places.mjs`. A page has a stable path, a title, an introduction, illustrated sections and a list of sources. Keep those sources tied to the game revision under review. The guide uses the park artwork, menu images and recordings only inside the document.

When adding a destination, [check the park and state](WORLD.md#park-and-state-labels) and register its map label in [locations.mjs](src/locations.mjs). Keep the game name and URL stable. Run the book checks before committing.

```sh
node bible/build.mjs
node bible/verify.mjs --live
```

Refresh the open tab after a rebuild. After staging, add `--sources` to check repository links against the Git index and pinned game revisions. Run `node bible/verify.mjs` without a server to rebuild and check the files alone. The verifier follows page links and fragments, checks the navigation and media, and validates the saved 4K measurements. Live mode also checks local HTTP responses and media seeking. The generated site and capture workspace stay out of Git.

For browser coverage, open a fresh tab at the local site with Playwright CLI. Run `run-code --filename` on [the atlas](tools/check-atlas.js), [the archive and field studies](tools/check-field.js) and [Far West Texas](tools/check-bend.js) in separate passes. The checks use a private copy of the link text, preserve the system clipboard and test narrow layouts through 3840 × 2160.

The build reads the cast, tuning, route traces, forecast names, itinerary stops, Freestyle challenges and visitor letters from the game. Keep the original repository structure. When updating the reference, review the new game content, update the source revision in `build.mjs` and refresh the associated examples. Game sources at the foot of each page link to that revision. Fieldwork and road-trip research links track main. The builder generates the local archive from the source files. Commit the bible source alongside the measurements. Keep `_site/`, review captures and private fonts local. There is no deployment step.

Allo Variable comes from `~/Library/Fonts/AlloVariable.ttf` or the path in `ALLO_FONT`. The local build uses a system fallback when Allo is unavailable. The licensed Allo file stays out of Git. Junicode 2 is included under the [SIL Open Font License](junicode-2/OFL.txt).

## Images, sound and measurements

- `assets/` contains the selected 3840 × 2160 WebP illustrations. The Mac game supplies the environments, interface, gestures and driver models. `tools/Studio.swift` also frames the live scenes from alternate camera angles, verifies saved viewpoints against the photo assignments and checks trick outcomes through normal inputs. It uses an offscreen target and a separate, empty session.
- Original illustrations and angle studies are linked from [art](../art/README.md) and labeled separately. The Hidden Valley comparison projects the [trail](../geography/hidden-valley.geojson) onto the same coordinate system as the [race path](../geography/line.csv). The course guide draws the lines staged by [the game's route tool](../apple/Tools/stage_routes.py).
- The silent H.264 clips in `movies/` keep the native image size. Gameplay runs on a 60 fps capture timeline. The twelve gesture studies run at 30 fps. These rates describe the files, independent of the display’s live frame rate.
- The audio players read the game’s `sounds/`, `explore/` and `apple/Audio/` samples. `music/loose-gravel.m4a` is the isolated AAC export of the project’s [original trailer score](../apple/Tools/freestyle/README.md), generated from `score.py`. It is labeled as trailer music.
- [The measurement table](measurements/races-4k.json) comes from Parkbound 0.12.0 at [be21755e](https://github.com/rustyameadows/national-park-racer/commit/be21755e6d0b1d1618454a2f75f8c3e9585d8522) on Apple M1 Pro. A fixed-camera comparison and two passes over the same moving approach sample the upper 45% of each frame. The game’s [stability test](../apple/Tests/test-stability.py) sets the acceptance thresholds.

## Refresh Far West Texas

Use the release and source commit you are measuring. Run these commands from the repository root. Start with an empty capture directory. Keep the full-sized test images, encoder intermediates and Xcode products local.

```sh
app="${PARKBOUND_APP:-$PWD/build/Parkbound.app}"
work="$PWD/bible/.work"
capture="$(mktemp -d)"
revision="$(git rev-parse HEAD)"
apple/Tests/BigBend4K.sh "$app" "$capture/texas"
python3 -B apple/Tools/ridge_cards.py "$capture/texas/Angles" --app "$app" --big-bend --encode-only --compare
"$app/Contents/MacOS/Parkbound" --menu-smoke "$capture/menus" --4k
PARKBOUND_APP="$app" bash bible/tools/studio.sh --build-only
studio="$work/Studio.app/Contents/MacOS/Studio"
mkdir -p "$capture/texas/Plans" "$capture/film"
"$studio" "$capture/texas/Plans" --texas-plans --4k
"$studio" "$capture/film" --texas-film --4k
"$capture/texas/review" "$capture/film" --texas-film
bash bible/tools/movies.sh --texas-only "$capture/film/Far-West-Texas.mp4"
"$capture/texas/review" "$capture/film" --texas-film bible/movies/far-west-texas.mp4
node bible/tools/measure-render.mjs "$capture/texas" "$revision" --big-bend
PARKBOUND_TEXAS="$capture/texas" PARKBOUND_MENUS="$capture/menus" REFRESH=texas node bible/tools/export.mjs menus races texas
node bible/verify.mjs
```

Use a build of FFmpeg with libx264 for the browser movie. Set `FFMPEG` to an absolute executable path if it is outside the search path. The two film checks inspect all 600 timestamps and compare twelve frames with the native render, including the frames on each side of all three cuts. The file runs at 60 fps. The [4K timing page](http://127.0.0.1:4178/graphics/quality/#big-bend-at-4k) measures the GPU separately. [Card views](../web/gpu/parks/big_bend/cameras.json) come from the cold camera pass. The road, weather and ranger scenarios advance the scene clock.

To refresh the interactive itinerary map as well, run `PARKBOUND_APP="$app" bash bible/tools/studio.sh --maps` and `node bible/tools/atlas.mjs`, followed by `PARKBOUND_APP="$app" bash bible/tools/studio.sh --map-base all` and `node bible/tools/atlas.mjs --bases`. Review any changes to the other trips before committing. See [The World](WORLD.md#far-west-texas) for the source imagery, camera positions and distance measurements.

## Refresh Island Time

From the repository root, start with a current signed [Mac build](../apple/README.md). These checks run offscreen. Use an empty island output directory. Keep the capture set and compiler files local.

```sh
app="${PARKBOUND_APP:-$PWD/build/Parkbound.app}"
work="$PWD/bible/.work"
mkdir -p "$work"
apple/Tests/IslandTime4K.sh "$app" "$work/island"
"$app/Contents/MacOS/Parkbound" --menu-smoke "$work/menus" --4k
PARKBOUND_APP="$app" bash bible/tools/studio.sh --build-only
"$work/Studio.app/Contents/MacOS/Studio" "$work/island/Plans" --island-plans --4k
"$work/Studio.app/Contents/MacOS/Studio" "$work/studio" --island-film --4k
"$work/island/review" "$work/studio" --island-film
bash bible/tools/movies.sh --island-only
"$work/island/review" "$work/studio" --island-film bible/movies/island-time.mp4
node bible/tools/measure-render.mjs "$work/island" "$(git rev-parse HEAD)" --island-time
REFRESH=1 node bible/tools/export.mjs island menus
REFRESH=island node bible/tools/export.mjs races
```

Use the exact game commit when refreshing the measurements. The [timing section](http://127.0.0.1:4178/graphics/quality/#island-time-at-4k) records offscreen Watch and split-screen drawing, every guided departure, and 53 start checks. The 22 additional pans replay both the camera and scene clock. They sample the whole frame, including moving water and the foreground. Repeat a [camera](measurements/island-views.json) by keeping its row in the matching district. Keep the [shot names](src/island-angles.mjs) in the same order. Regenerate the [game cards](../apple/Tools/ridge_cards.py) from fresh visits before reviewing a new release.

The silent Island Time film uses the racing camera at the falls, the seawall, the wet forest and Hōlei Pali. The source and the browser copy are checked against twelve native frames. Both should have 600 frames on a 60 Hz timeline. The book reads the installed game cards from the checkout. See [The World](WORLD.md) for camera alignment and survey comparisons.

## Refresh selected media

The published files are ready to read. For a new capture, build [Parkbound for Mac](../apple/README.md) from the same game sources and use the relevant commands below from the repository root. Use an absolute path for `PARKBOUND_APP` when the bundle is elsewhere. These authoring steps use Xcode, Metal, `cwebp` and FFmpeg with libx264.

```sh
game="${PARKBOUND_APP:-$PWD/build/Parkbound.app}/Contents/MacOS/Parkbound"
work="$PWD/bible/.work"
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

The [4K timing section](http://127.0.0.1:4178/graphics/quality/#blue-ridge-at-4k) separates drawing cost from frames shown on screen. After the 4K pass, use `node bible/tools/measure-render.mjs "$work/ridge" "$(git rev-parse HEAD)"` with the exact revision of the tested game. It checks all 120 solo frame times for each race and the two-camera summaries. Solo and split cover different scenes.

The live tables use six pacing logs. Each log records the frames actually displayed. To update the table, supply the exact commit of the tested game. For a game built from the current clean checkout use `node bible/tools/measure-ridge.mjs "$work/ridge" "$(git rev-parse HEAD)"`. The importer checks both dimensions, every driver count and each of the guided starts. For an offscreen run, omit `--live` and keep the last measured display results. The book labels the live race table with its earlier revision when the two sessions differ.

For the offscreen studies, compile once, then reuse the capture executable for the other views.

```sh
bash bible/tools/studio.sh
studio="$work/Studio.app/Contents/MacOS/Studio"
"$studio" "$work/studio" --course --4k
"$studio" "$work/studio" --photo-study --4k
"$studio" "$work/studio" --tricks --4k
"$studio" "$work/studio" --gestures --4k
"$studio" "$work/studio" --ridge-film --4k
```

Inspect the captures before replacing any published file. `tools/export.mjs` contains the exact choices for each group. Existing plates are skipped unless `REFRESH=1` is set. Use only the groups being refreshed.

```sh
REFRESH=1 node bible/tools/export.mjs cover studio study tricks menus races ridge weather split places utah flight freestyle racefilm
bash bible/tools/movies.sh
# Run both comparisons with the same 12 uncompressed source frames.
"$work/ridge/review" "$work/studio" --ridge-film
bash bible/tools/movies.sh --ridge-only
"$work/ridge/review" "$work/studio" --ridge-film bible/movies/blue-ridge.mp4
cp "$work/stability/stability.json" bible/measurements/races-4k.json
node bible/verify.mjs
```

The [trip footage](tools/RidgeFilm.swift) follows the game’s Watch camera with the full field at 60 simulation steps per second. The four cuts begin at a distance along each course. At the tunnel exit, lodge turn, viaduct and Fighting Creek, the check compares the beginning, midpoint and end of the shot to the original HUD render. Both encodes must have all 600 frames at the intended times. Use the live measurements for device performance.

Keep the app bundle, temporary PNGs, test logs, source movies and compiler cache out of the commit. The book does not require them.
