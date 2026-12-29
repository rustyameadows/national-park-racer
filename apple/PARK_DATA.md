# Park data coverage · Mac 0.17.0

## Districts in this build

These districts use a regional atlas. The [asset lock](../web/gpu/asset-lock.json) identifies the shared input for this checkout. Each row counts the starts and guided drives in Explore. The distance is the sum of guide lengths, so a road travelled in both directions counts twice.

| District | Code | Starts | Guides | Samples | Guide km | Race km |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Cedar Mesa and Valley of the Gods | VOGS | 10 | 10 | 192,375 | 80.79 | — |
| Amboy Crater | AMBO | 12 | 4 | 6,613 | 2.78 | 4.32 |
| Kelso Dunes | KELS | 11 | 3 | 13,948 | 5.86 | 3.25 |
| Artists Drive in Death Valley | ARTD | 10 | 8 | 60,804 | 25.53 | 14.08 |
| Skyline Drive | SHEN | 9 | 3 | 45,284 | 19.02 | 6.77 |
| Peaks of Otter | ABBT | 8 | 2 | 12,619 | 5.30 | 1.47 per lap |
| Linn Cove | LINN | 7 | 2 | 17,200 | 7.22 | 3.75 |
| Great Smoky Mountains | SMKY | 14 | 5 | 63,646 | 26.73 | GRSM · 1.40 per lap |
| ʻAkaka Falls | AKAK | 11 | 3 | 26,161 | 10.99 | 0.71 per lap |
| Hilo Bay | HILO | 13 | 4 | 8,309 | 3.49 | 1.04 per lap |
| Hawaiʻi Volcanoes | HAVO | 15 | 5 | 135,661 | 56.97 | 8.72 |
| Chain of Craters Road | COCR | 14 | 4 | 174,190 | 73.16 | 14.61 |
| Redwood National and State Parks | BALD | 15 | 4 | 43,517 | 18.28 | 1.39 per lap · REDW |
| Mendocino Headlands State Park | MEND | 15 | 4 | 23,167 | 9.73 | 2.82 per lap |
| Highway 1 and Point Sur State Historic Park | PSUR | 18 | 4 | 66,302 | 27.85 | 10.40 |
| Leo Carrillo State Park | LEOC | 18 | 4 | 46,777 | 19.65 | 8.24 |
| Walnut Canyon | WACA | 15 | 4 | 30,086 | 12.63 | 4.46 |
| Sunset Crater Volcano | BONI | 15 | 4 | 169,397 | 71.15 | 1.09 per lap (SUCR) |
| Wupatki | WUPA | 15 | 4 | 180,969 | 76.00 | 8.70 |
| Grand Canyon South Rim | GRCA | 15 | 4 | 133,544 | 56.09 | 7.83 |
| Boquillas Canyon | BOQU | 15 | 4 | 353,362 | 148.41 | 5.50 |
| Chisos Basin | CHIS | 15 | 4 | 167,743 | 70.45 | 6.28 |
| Ross Maxwell Scenic Drive | ROSS | 15 | 4 | 133,246 | 55.96 | 7.82 |
| Santa Elena Canyon | ELEN | 15 | 4 | 560,569 | 235.44 | 7.95 |
| Goosenecks State Park | GOOS | 17 | 4 | 68,811 | 28.90 | 4.25 |
| Valley of the Gods | VALL | 17 | 4 | 71,497 | 30.03 | 14.78 |
| Moki Dugway | MOKI | 17 | 4 | 70,520 | 29.62 | 5.14 |
| Natural Bridges National Monument | NABR | 17 | 4 | 69,074 | 29.01 | 9.10 |
| Diablo Lake · Ross Lake NRA | DIAB | 17 | 4 | 50,540 | 21.22 | 7.14 |
| Deception Pass State Park | DECP | 17 | 4 | 40,959 | 17.20 | 6.37 |
| Ebey’s Landing National Historical Reserve | EBEY | 17 | 4 | 45,574 | 19.14 | 6.89 per lap |
| Sequoia National Park | SEQU | 17 | 4 | 77,022 | 32.35 | 8.28 |
| Kings Canyon National Park | KICA | 17 | 4 | 79,509 | 33.39 | 11.77 |
| Tioga Pass · Yosemite National Park | TIOG | 17 | 4 | 88,731 | 37.27 | 15.83 |

## 0.17 release coverage

[The Mac audit](Tools/check_coverage.py) reports 81 source catalogues. The app stages 28 intact and 47 with selected fields. Six wider regional catalogues remain outside the app, the region, kit and stands for each of Yosemite Valley and Olympic. Cook’s Meadow and Hall of Mosses retain their existing local races and walks. Tioga Pass streams its own district. Launching the valley does not open Tioga Road.

Of 17,730 distinct packed pages, the native reader references 8,960 pages (2,220,520,969 of 2,477,272,782 bytes). All staged pages match and there are no orphaned files. The source page count also includes original race, atlas and guide data that the Mac reads as converted files. [Staging](Tools/stage_ridge.py) and the [audit](Tools/check_coverage.py) verify these separately. The optional `--require-full` check requires all source pages and verbatim catalogues, so it still fails.

Run after building the signed Release app in a clean checkout.

```sh
python3 -B apple/Tools/check_coverage.py --source HEAD --require-clean \
  --require-joshua-tree --require-utah --require-mojave --require-canyon-country \
  --require-blue-ridge --require-island-time --require-big-bend --require-grand-canyon \
  --require-california --require-grand-staircase --require-pacific-passage --require-high-sierra
```

## High Sierra

Trip 08 keeps Cook’s Meadow in Yosemite Valley as its third race. The other three stops each add a 16 km square, 13 free starts, four drives and ten walking arrivals. Distances in the guide column include repeated road in the reverse direction. The climb up Tioga ends inside Yosemite. The road down to Tioga Lake continues into Inyo National Forest in Explore.

See the [source archive](../geography/fieldwork/high-sierra/README.md), [three stage profiles](../game-guide/measurements/sierra-lines.json) and [generator](../web/gpu/parks/high_sierra/README.md). Ground and race rendering share their bridge heights. The log opening, local jumps, chase camera and Watch use the same trunk position. Distinct contacts under the arch keep an airborne kart below the ceiling.

## Pacific Passage

See the [Washington source register](../geography/fieldwork/pacific-passage/README.md) and [game measurements](../game-guide/measurements/passage-lines.json). Three new 16 km squares each contain 13 free starts and four guided drives. Fifteen of those free starts have a separate walking position. The dam and the two island spans have independent deck heights over the water. Wide mountain views use a 32 m grid with 1/8 m vertical steps. Check the fit with [the field verifier](../web/gpu/parks/pacific_passage/verify.py). The [ferry](World/Passage.swift) belongs to the final passage from EBEY to the original Olympic map. It takes no time from either player’s record.

## Canyon Country

The [San Juan County survey](../geography/fieldwork/canyon-country/README.md) extends the original Cedar Mesa frame in EPSG:26912. Four local stages use [measured road profiles](../game-guide/measurements/country-lines.json) on one Explore landscape. Separate starts, letters, photographs and stamps distinguish the four entrances. The San Juan channel follows the summer aerial coverage. The bridges use lidar profiles across the crowns, cross-sections fitted to published dimensions and a second walking surface under the rock.

[Build and verify](../web/gpu/parks/canyon_country/README.md) covers the 6,723 two-metre terrain tiles, 30 roads and paths, 40 foot starts, 16 guides and both sunrise sequences. [CountrySurveys.bin](Assets/CountrySurveys.bin) supplies the four terrain previews at the desk. Check the signed app with `--require-canyon-country`.

## The Grand Staircase

The [Utah archive](../geography/fieldwork/grand-staircase/README.md) covers two frames in EPSG:26912. BRCA retains the three-lap Navajo Loop. AMPH contains the Bryce Amphitheater walks and rim roads. HOGB, LCYN and BURR share 26 roads and paths from Scenic Byway 12 to Strike Valley. The same canyon floor, bridges and gravel contacts serve Explore and the timed stages. The 87.37 km trip between them is an untimed guide.

[Build and verify](../web/gpu/parks/staircase/README.md) covers the terrain, 16 drives, 39 paired walking starts and 72 cameras. The [desk surveys](Assets/StaircaseSurveys.bin) hold both scales of each route. The [bundle audit](Tools/check_coverage.py) accepts `--require-grand-staircase`.

## California Dreamin’

[The four coast surveys](../geography/fieldwork/california-dreamin/README.md) cover separate districts. BALD pairs a new Bald Hills and Redwood Creek visit with the original REDW lap. MEND closes Heeser Drive around the village. PSUR takes the road past two concrete arches to Point Sur. LEOC uses both levels at the Pacific Coast Highway bridge.

[Build and verify](../web/gpu/parks/california/README.md) covers 3,182 two-metre inserts, 50 roads and paths, 16 guides and three openings in coastal rock. The preview atlas is [CaliforniaSurveys.bin](Assets/CaliforniaSurveys.bin). Run [the bundle audit](Tools/check_coverage.py) with `--require-california` to check the release.

## Grand Canyon Country

[The Arizona survey](../geography/fieldwork/grand-canyon-country/README.md) supplies three terrain regions. WACA follows the entrance through the forest. BONI and WUPA share 55.6 km of Loop Road and the same contacts in both directions. The Sunset Crater race still loads the original SUCR lap. GRCA follows Desert View Drive to the turn for Grandview Point, with a separate Explore road east to the Watchtower.

[Build and verify](../web/gpu/parks/grand_canyon/README.md) describes the 3,374 two-metre inserts, 16 m regional relief and 32 m skyline. Run [the audit](Tools/check_coverage.py) with `--require-grand-canyon` for the cards, guides, timing data, audio and previews. Each of the four stops has 15 freestyle stamps, four photo briefs and five Lost & Found returns.

## Far West Texas

[Big Bend National Park](../geography/fieldwork/big-bend/README.md) has four local stages in one regional landscape. Each entrance uses the same 43 roads and paths, river, ridge contacts and 32 m horizon. The 60 arrivals include 16 guided routes. The two canyon departures share 254,368 positions in reverse order. Timing begins at a local grid. The 106.83 km through drive stays in Explore.

[The production notes](../web/gpu/parks/big_bend/README.md) describe the west bridge deck, east tunnel, sparse relief, camera bearings and release measurements. Use `--require-big-bend` with [the Mac audit](Tools/check_coverage.py) to match the decoded timing, guide files, survey, 64 views and environmental clips. Each district has its own atlas header, return desk, five cases, 15 stamp locations and four photo briefs.

## Island Time

The four entries add 53 arrivals, 16 guides and 344,321 guide samples across three landscape builds. [Hawaiʻi Volcanoes](../web/gpu/bundles/HAVO-ridge.json) and [Chain of Craters](../web/gpu/bundles/COCR-ridge.json) share their terrain, scenery, road contacts, regional horizon and ranger window. Their through guides include 39.19 km each, once in each direction. They have separate races, arrivals and journals. The two entrances do not create a fifth timed connection.

The [survey archive](../geography/fieldwork/island-time/README.md) records the public data, credits and terrain dates. The [build notes](../web/gpu/parks/island_time/README.md) explain the designed shelf at the falls, the reconstructed Mokuʻola crossing, the local one-metre relief surfaces and the through drive. The Mac renderer uses the same fitted ground and cliff geometry as movement and camera clearance. The map survey binary is separate from the driveable surface. Each 4K destination card comes from the native scene.

Use `--require-island-time` on [the coverage check](Tools/check_coverage.py) and [compare the release](../web/gpu/parks/island_time/verify.py) with the measured plans. The total native subset changes whenever the shared assets change.

## Blue Ridge Run

[Field evidence](../geography/fieldwork/blue-ridge/README.md) · [Play limits and rebuild](../web/gpu/parks/blue_ridge/README.md) · [Mac 4K review](README.md#checking-blue-ridge-at-4k)

The four stops add 38 starts and 12 guides covering 58.27 km. Their 138,749 samples include overlapping stretches. Each stop has its own atlas, terrain viewer, photo locations, ranger desk, journal and Freestyle passport. Old race and Explore selections retain their indexes. Skyline Drive and Linn Cove are open stages. Abbott Lake and Fighting Creek run for three laps. The latter keeps the original GRSM record, grid and forest. SMKY supplies the new untimed Sugarlands, Roaring Fork and Cades Cove visits. Change valleys at an atlas pin.

The four [ridge catalogues](../web/gpu/bundles/README.md) store a shared terrain surface for the three new races and their Explore visits. Six local terrain grids sit inside larger relief maps. The native game draws a tunnel, raised and banked spans, a reflective lake and streams over these grids. [RidgeGround](World/RidgeGround.swift) treats the road and earth separately at bridges. The [relief viewer](Platform/RoadSurveyView.swift) exaggerates relief for legibility. Use its station readout for route distances. Do not infer road grades from the view angle.

## Mojave Madness

Open the trip with **M** at the desk. Choose an itinerary stop, then press **Y** for Explore, **X** for a solo race or **Return** to inspect the terrain and elevation profile. The race desk includes all three stages for local split screen. The two drivers can be kilometres apart. Each camera streams its own nearby ground and keeps its own wheel marks, shadows and image history.

See the [Mojave field record](../geography/fieldwork/mojave/README.md) for survey sources and coverage. Death Valley covers Artists Drive and the associated valley approaches. The Valley Floor start is below sea level. Its saved elevation, map labels and photo recall use the district’s own vertical datum. At Amboy, check both the deck and the wash below each highway bridge. At Kelso, compare glare and sand ripples on either side of a crest. The [Mac checks](README.md#checking-amboy-kelso-and-death-valley-at-4k) cover all three districts.

## Cedar Mesa and Valley of the Gods

The [Cedar Mesa field record](../geography/fieldwork/cedar-mesa/README.md) documents the coordinate system, source surveys, dated sign lettering and the limits of the height field. Ten guided paths share 192,375 samples across 80.79 km of driving, including overlapping segments and opposite directions. The native atlas has five named landmarks. The original district keeps its own journal, ten starts and return points. Trip 03 uses the expanded Canyon Country landscape above.

On arrival the Metal renderer loads the far skyline and all 14 detailed landmarks alongside the first ground patch. It keeps those meshes resident so driving through a terrain boundary cannot swap a cliff or a fin for a different silhouette. Large meshes are split into sections for visibility checks. [CedarMesa.h](Renderer/CedarMesa.h) adapts the sandstone, atmosphere, road material, survey masks, optical clouds and plant shading from the shared Cedar shader. The terrain heights use a 1,500 m vertical origin. Do not apply the Joshua Tree inserts or their edge blending here.

The Mac renderer uses two-sample coverage on supported hardware. It blends the 1 m, 4 m and 8 m surfaces into their parent triangles relative to each camera. A separate height adjustment keeps the change from detailed to regional surveys tied to that camera, even when the worker moves its origin by 64 m. The same transforms apply to cast shadows. A separate render record places distant procedural vegetation over the authored cuts. The shared terrain, instances, roads and colliders still come from the source runtime. See [the 4K checks](README.md#checking-utah-at-4k).

From the apple directory, run `Tests/Utah.sh .build/DerivedData/Build/Products/Release/Parkbound.app/Contents/Resources/bundles --drives` to exercise every guide end to end. Use the game’s `--region-smoke <output> --utah --4k --viewpoints ../geography/fieldwork/cedar-mesa/cameras.json` for driver-height and reference-angle captures. Use `--window-smoke --utah --4k` for a live menu, guide, camera and controller handoff check. The coverage tables below describe the dated baselines.

## Joshua Tree

**Joshua Tree Explore now streams the wider park offline.** The Mac app includes all five Joshua Tree Explore catalogues. The regional terrain connects Hidden Valley with Skull Rock and Jumbo Rocks, using the original placements, road masks and survey grids. The atlas contains 25 starts, 517 campsite approaches and 650 corrected map lines. Nine regional drives use 61,463 samples. Skull Rock supplies a tenth guide from its own catalogue.

**The scope is still narrower than the source game.** Olympic and Yosemite retain their local walks at Hall of Mosses and Cook’s Meadow. Their regional catalogues are available to the offline tests only. The 13 original circuits keep their existing race staging, including the separate Joshua Tree race. Metal uses its own drawing and shading code. Matching terrain or actor buffers does not imply identical lighting, foliage, level of detail, camera output or collision behavior everywhere.

## 0.7 map and Explore additions

The US map, ten illustrated regional itineraries, activity screens, replay, photo metadata and visitor cases use the same playable terrain as 0.6. The new [map data](Tools/roadmap/README.md) is for planning and browsing. A trip preview cannot load an unshipped park. [The task board](../docs/road-trips/README.md) tracks research and implementation separately from playable coverage.

## 0.6 release audit

The signed 0.6 app used the asset lock at `origin/main` commit `611e07dc89d5e5877f0cfa395893320db63be119`. The lock comparison with `5ffd296f` found no changes to the source catalogues, runtime, rig or gameplay packs. The increase over 0.5 came from the Mac build including another 1,288 distinct packed pages and 104,899,984 bytes.

| Measure | Result |
|---|---:|
| Source catalogues | 28 |
| Complete / projected subset / absent | 9 / 13 / 6 |
| Distinct source pages | 12,554 · 818,747,577 bytes |
| Verified in the Mac app | 3,883 · 572,063,688 bytes |
| Accounted for by the static reader inventory | 3,883 · 572,063,688 bytes |
| Staged pages outside that inventory / orphan page files | 0 / 0 |
| Five complete Joshua Tree Explore catalogues, deduplicated | 2,056 · 248,230,545 bytes |
| Missing from all staged catalogues | 8,671 · 246,683,889 bytes |
| Missing Olympic and Yosemite regional pages | 2,730 · 203,837,392 bytes |
| Missing race pages | 5,941 · 42,846,497 bytes |

This covers **30.9% of distinct packed pages and 69.9% of packed bytes**. A shared page counts once in these totals. JSON, gameplay packs, art, audio, native pose tracks and application code fall outside the denominator. The audit separately matched all 35 shared derivatives and regenerated all five Joshua Tree files byte for byte. The full release audit decoded the source, checked all staged page hashes and found no orphan pages.

## Build and reproduce the audit

The Release target is Apple silicon on macOS 15 or later. Use full Xcode with Swift 6, the Metal toolchain and C++20 support. The data tools need Python 3.11+, Node.js 22.7+ and a local esbuild executable. Put Node and esbuild on the build path or set `ESBUILD` to the bundler executable. Use the same esbuild version when reproducing a staged script, since different bundler versions can emit different bytes. Regenerating the Xcode project needs XcodeGen 2.40+.

The installed game uses the system JavaScriptCore framework and Metal. Keep the hardened runtime’s [JIT entitlement](Parkbound.entitlements) when signing to preserve worker performance. The app needs no Node, esbuild, Godot, browser, network connection or local server to stream the bundled terrain.

Run from the repository root after fetching the source revision and bringing its locked assets into the checkout. Keep the Linux terrain export, catalogues, new pages, support packs, runtime modules and [asset lock](../web/gpu/asset-lock.json) together. The same export feeds both builds.

```sh
python3 -B web/gpu/assetio.py verify --tracked
apple/Tools/setup.sh
apple/Tools/build.sh
python3 -B apple/Tools/check_coverage.py --require-joshua-tree --require-utah --source origin/main --since 5ffd296f \
  --require-clean --json apple/.build/coverage.json
```

[The audit](Tools/check_coverage.py) defaults to the Release product from `build.sh`. It also accepts a positional path to an app, its `Contents/Resources` directory or its `bundles` directory. Use `--repo` for another source checkout. For the exact 0.6 baseline, omit `--require-utah` and replace `origin/main` with the source commit above. The 0.6 fingerprints are pinned below.

- World `de51dbc848ec366b1f866a0b717ea01d5b5bbce54fd566616a410254104eae5c`
- Combined `a1793ebf67634a9dcf7f6377780a2bd246b623d88b63785b7946c4e4d0cd4dbe`

The full audit recomputes both fingerprints, compares each projected catalogue, verifies every staged page’s path, length and SHA-256, and checks `Contents/Resources/ParkData.json`. The `--since` comparison reads the older lock without changing the checkout. Review runtime changes even when page counts stay constant. A changed source lock or stale derivative calls for reviewing the source and rebuilding the product.

The `--require-joshua-tree` check requires the five complete Explore catalogues and independently rebuilds `JOTR-atlas.json`, `JOTR-guides.bin`, `JOTR-contacts.json`, `JOTR-lod.json` and `region-worker.js` in a temporary directory. The `--require-clean` check rejects orphan files. The stricter `--require-full` check still fails on the missing regions and reduced race catalogues.

## Runtime and verification

[Atlas staging](Tools/stage_atlas.mjs) reads the production [world sampler](../web/gpu/build/world-sample.mjs). [The worker bundler](Tools/bundle_region.py) packages the original terrain and planting modules with a [local bridge](Tools/region_bridge.js). It also extracts the stone and canopy contact profiles and the level-of-detail cutoffs for all 341 Joshua Tree mesh names. Prototype order comes from the original JSON inside JavaScriptCore, so actor IDs keep the source order.

[RegionWorker](World/RegionWorker.swift) runs the terrain builder on a serial queue. [ParkContent](World/ParkContent.swift) verifies and unpacks local pages. The worker keeps at most 23 selected survey pages, snaps the focus to a 64 m grid and returns owned buffers. Positions use east and south metres from the park origin. Heights use the survey datum, with the Skull Rock scene rebased at `[10320, 46, 1800]`. The packed terrain vertices and culling boxes include the original 1.62 scale. Placements and wheel contacts stay in metres.

[RegionStream](Renderer/RegionStream.swift) publishes a completed patch and its [contact grid](World/RegionContact.swift) together. It can retain a spare and the parked kart’s patch during flight. [RegionDraws](Renderer/RegionDraws.swift) uploads the terrain and rebatches the placed objects. [SkullRockGround](World/SkullRockGround.swift) selects between the two permanent surveys and regional support, including the Intersection Rock insert. A skyline grid alone never qualifies as a landing surface.

### Run the reference comparisons

The first three commands read the complete source checkout. Unset `PARKBOUND_GPU` if it points at a reduced app bundle. The contact, atlas and Metal checks use the built Release app.

```sh
apple/Tests/test-regions.sh
apple/Tests/test-region-worker.sh
REGION_ALL_STARTS=1 apple/Tests/test-region-worker.sh JOTR
apple/Tests/test-region-contacts.sh
apple/Tests/test-guide-handoff.sh
apple/Tests/test-atlas.sh
game=apple/.build/DerivedData/Build/Products/Release/Parkbound.app/Contents/MacOS/Parkbound
"$game" --region-smoke apple/.build/region-frames
"$game" --region-smoke apple/.build/region-east --east
```

- **Terrain decoding.** The [Swift grid test](Tests/test-regions.sh) matched the [production decoder](Tests/RegionReference.mjs) for 3,933 grids across the three source parks. These cover 3,515 local grids at 8 m, 400 intermediate grids at 32 m, three whole-region ridge grids at 128 m and 15 inset or skyline surveys. It checked 19,665 interpolated heights, 7,394 shared edges and three walk boundaries. One native test run peaked at 78 MiB.
- **Terrain generation and placements.** The [JavaScriptCore test](Tests/RegionWorkerTests.swift) compared raw output with the [Node reference](Tests/RegionWorkerReference.mjs) by SHA-256. All 247 buffers matched across 20 patches covering Joshua Tree, Olympic and Yosemite. The expanded Joshua Tree run covered every named start, neighboring cells and a return visit. All 392 buffers matched across 32 patches. Checks include terrain vertices, heights, surface types, road masks, intersection data, distant lighting, actor records in order, collision records, occlusion and skyline overrides. The test also checks prototype names, patch centers and surface ownership.
- **Worker cost.** One expanded run took 620 ms for the first patch and a median 182 ms for subsequent patches. Peak resident memory was 800 MiB for that standalone process. These are uncapped sequential builds including long-distance jumps, with the JIT entitlement enabled. They exclude Metal uploads, gameplay and display frame time.
- **Contact.** The [contact verifier](Tests/test-region-contacts.sh) takes an optional path to staged bundles. Its [reference probes](Tests/ContactReference.mjs) sample all 25 starts and 11 extra seam or structure locations, excluding points owned by the original walk. In both coordinate systems, all 25 starts worked on foot and by kart. All 15,270 comparisons passed for surface type, elevation, wheel support from below and above, and lateral push. The maximum numeric difference was 6.46 × 10⁻¹¹ m.
- **Streaming.** The Hidden Valley to Skull Rock guide covered 35,012 samples over 14,704.282 m. All 920 overlap probes kept the same height across patch changes. Three crossings between local and streamed terrain passed on foot and in free flight with a maximum seam difference of 0.1313 mm. The flight test waited at a missing sheet, resumed after loading and restored the parked kart’s ground.
- **Atlas.** [The navigation verifier](Tests/test-atlas.sh) uses the shipping session code and the [staged atlas](World/ParkAtlas.swift). The native reader loaded 650 corrected lines, 25 starts, 517 unique roadside arrivals, 61,463 regional drive samples and a detailed elevation tile. In the full navigation pass, all 25 starts worked from both origins, all 517 sites passed on foot and by kart with correct pins, and each guide reached its endpoint. The pass used 357 real terrain patches. A separate controller simulation reached Jumbo Rocks site 14 from both origins by panning and zooming, selecting the table and then accepting the approach. For a short run, pass the staged `bundles` path followed by `--quick`.
- **Guide controls.** [The moving handoff test](Tests/test-guide-handoff.sh) verifies that the kart retains its speed, velocity, clock and wheel travel on takeover. All nine regional drives passed rejoining at speed, jump takeover, wrong-way rejection and release at the endpoint. A live window test also checks the guide, free camera, campsite selection and numbered views with keyboard events.
- **Metal.** [The regional smoke test](Parkbound/RegionVerification.swift) checks all 25 starts, kart movement, four campsite arrivals and undo, then writes captures for review. The `--east` run uses Skull Rock as the scene origin. Separate Metal API validation runs from the Hidden Valley and Skull Rock origins each passed 25 starts, four campsite visits and undo across 33 terrain publications. Add `--film` for a clip. Review the frames separately for seams, signs, missing objects, visible level changes and lighting differences.

## Coverage matrix

The counts below are distinct within each catalogue, so rows can overlap. A detail tile is a spatial record that may reference multiple packed pages. **Reader** is the static inventory in `check_coverage.py`. For the three regional Joshua Tree catalogues it counts every nested block. It cannot establish that a session decoded every block or issued every Metal draw.

| Catalogue | Source pages | Staged | Reader | Staged bytes | Detail tiles staged / source |
|---|---:|---:|---:|---:|---:|
| `ACAD` | 707 | 54 | 54 | 17,304,149 | 16/661 |
| `BRCA` | 162 | 57 | 57 | 25,436,204 | 16/111 |
| `GRSM` | 661 | 34 | 34 | 15,767,928 | 8/627 |
| `JOTR` | 136 | 55 | 55 | 34,887,584 | 10/74 |
| `JOTR-kit` | 33 | 33 | 33 | 21,921,177 | — |
| `JOTR-region` | 1,228 | 1,228 | 1,228 | 82,811,264 | — |
| `JOTR-skull` | 541 | 541 | 541 | 96,064,719 | 242/242 |
| `JOTR-stands` | 30 | 30 | 30 | 2,470,616 | — |
| `JOTR-walk` | 226 | 226 | 226 | 46,584,191 | 147/147 |
| `LAVO` | 684 | 41 | 41 | 14,675,660 | 10/646 |
| `MORA` | 638 | 31 | 31 | 11,609,924 | 6/605 |
| `OLYM` | 642 | 28 | 28 | 13,628,020 | 4/608 |
| `OLYM-kit` | 21 | 0 | 0 | 0 | — |
| `OLYM-region` | 1,606 | 0 | 0 | 0 | — |
| `OLYM-stands` | 23 | 0 | 0 | 0 | — |
| `OLYM-walk` | 671 | 671 | 671 | 39,757,461 | 608/608 |
| `REDW` | 653 | 34 | 34 | 16,358,189 | 7/618 |
| `ROMO` | 643 | 33 | 33 | 12,957,239 | 6/608 |
| `SUCR` | 638 | 29 | 29 | 12,608,525 | 5/605 |
| `WHSA` | 641 | 32 | 32 | 8,251,497 | 8/608 |
| `YELL` | 651 | 34 | 34 | 12,214,709 | 8/617 |
| `YOSE` | 641 | 33 | 33 | 11,926,831 | 8/608 |
| `YOSE-kit` | 11 | 0 | 0 | 0 | — |
| `YOSE-region` | 1,042 | 0 | 0 | 0 | — |
| `YOSE-stands` | 29 | 0 | 0 | 0 | — |
| `YOSE-walk` | 664 | 664 | 664 | 28,997,473 | 608/608 |
| `cast` | 84 | 84 | 84 | 33,935,158 | — |
| `textures` | 10 | 10 | 10 | 13,915,610 | — |

### Local surveys, races and shared data

- [ExploreLandscape](Renderer/ExploreLandscape.swift) and [ExploreDraws](Renderer/ExploreDraws.swift) handle the 1,363 original walk detail tiles and all 242 Skull Rock detail tiles. The canonical Skull Rock catalogue at this revision contains 1,605 rock groups and 541 distinct pages. Its SHA-256 is `c9b9cdb16b87deaba869a1af682c93196854cf11c2be55da253e085ccf62f581`. The older 243-tile version has different contact, terrain, sign and guided-drive data.
- [Race staging](Tools/stage_races.py) retains 112 of 6,996 detail tiles by intersecting road bounds expanded by 15 game units. [RaceLandscape](Renderer/RaceLandscape.swift) also receives each course’s base mesh, instances, lighting, exposure and distant terrain. The plain `JOTR` row is the race, separate from the five `JOTR-*` Explore rows.
- [Driver geometry](Geometry/ParkGeometry.swift), [coat](Renderer/Coat.swift) and [DriveAssets](Parkbound/Drive.swift) cover the cast and common material pages. The source rig verifier checks 468 part transforms and 185 shape weights. Native animation uses separately sampled poses and motion curves.
- [The gameplay index](../web/gpu/support/index.json) covers 23 packs in 28 files totaling 33,290,931 bytes. The audit matches 15 native routes against the 13 `play` ZIPs, including both Joshua Tree branches. The eleven regional `profile.dat` files are not copied intact. Compare the values used in race rules and check the separate `gauge` pack against the native display.
- [Explore staging](Tools/stage_explore.py) converts three sets of `floor`, `landing` and `field` packs into 18 files. The checks cover ground, ordered solids, trail lines, finds, shorelines and lookout mappings. Two shared PNGs bring the total to 35 derivatives including the routes. The solid conversion shares the staging parser, so contact tests remain necessary.

## Remaining parity work

1. **Exercise the moving world.** Trace page IDs through decoding, contact and Metal draws. Test reverse travel, fast flight, rapid destination changes, failed loads, eviction and offline returns. Record peak memory, patch latency and missed frames in the signed app. Check that the previous playable surface survives a failed replacement.
2. **Compare the visible Joshua Tree scene.** At matched positions, compare plant roots, granite occlusion, signs, painted road edges, campsite furniture, shadows and object visibility with the [production runtime](../web/gpu/runtime/). Inspect the Hidden Valley insert’s −2 m to 16 m blend, the Skull Rock lip, underfoot draw groups and the introductory and full guide timing. Check individual picnic-table contacts and compare campsite headings separately from label positions.
3. **Extend regional Explore to Olympic and Yosemite.** Ship the six missing catalogues and port their materials, atlas, placements and contact rules. Olympic has 1,461 regional cells and 74 kit models. Yosemite has 943 cells and 80 models. Verify shoreline and bridge handling, waterfalls, Wawona Tunnel’s two elevations, giant trees and distant relief. Keep local driving and walking support independent of background detail.
4. **Finish race and cast comparisons.** Select distant race detail within a measured memory budget. Cover coarse-to-fine transitions, crown visibility, both split cameras, all 13 course traces and both alternate lines. Compare wheel transforms, driver reactions and sampled poses at matching times.
5. **Require evidence for full coverage.** Record the source commit, both fingerprints, fixed-step input, driver, camera, light, weather and resolution with each reference. Account for every omitted or transformed data family. Require a clean full audit plus separate gameplay and image comparisons before claiming parity.

### Benchmark stops

Use the [inspection guide](../web/gpu/inspection.md) and [shared-world test](../web/gpu/tests/shared-world.cjs) to generate the same input points for both implementations. The coordinates below are regional metres east and south, before local rebasing.

The [production atlas](../web/gpu/build/world-sample.mjs) has 52 named starts in total. The Mac app stages Joshua Tree’s 25. The Olympic reference contains 12 starts, five guides and 2,228 lines. Yosemite adds 15 starts, seven guides and 4,872 lines.

Use each campsite’s arrival for vehicle placement and its label for the map pin. For example, Jumbo Rocks site 14 has label `(9841.75, 2511.48)` and approach hint `(9852.93, 2447.95)`. The projected arrival is `(9853.828088, 2436.911679)` with heading `−2.981014` radians, about 75.5 m from the label.

| Case | Reference point or selection | Required comparison |
|---|---|---|
| Skull Rock face | JOTR (10326.54, 1775.43) | Landmark silhouette, wheel probes from below and above, rock cap, ledge, camera boom and foot clearance |
| Jumbo Rocks | JOTR (9799, 2427.3), campsite IDs 14, 75, 118 and 122 | Site label, separate arrival and heading, roadway alignment, tents, tables, services and map strokes |
| Northern steps | JOTR (10135.27, 2326.13), heading 0.75 | Step and obstruction tests, correct approach, no vertical snapping |
| Other campground details | Stage (10067.81, 2424.15), bay (9718.19, 2461.77), cap (9932.73, 2530.68) | Distinct mesh, painted ground, elevation and side collision |
| Original walks | Hidden Valley, Hall of Mosses, Cook’s Meadow | Walk/drive/flight handoff, boards, bridges, shorelines, five lookouts per trail, pickup and return |
| Distant regional sites | OLYM (33090.7, −11571.2), YOSE (1513.6, 1671.47) | Hurricane Ridge and Glacier Point, vegetation, horizon, roads, landing and page boundaries |

For the exact 12-stop comparison, select Joshua Tree waypoint IDs 1, 20 and 23 (Skull Rock, Jumbo Rocks, Cottonwood Campground), Olympic 1 and 5 (Hurricane Ridge, Mora Road), Yosemite 10 and 12 (Wawona Tunnel, Mariposa Grove), the four numbered Jumbo campsites above and the northern steps. The face, stage, bay, cap, original walks and Glacier Point provide additional coverage.

Run [skull-data.mjs](../web/gpu/tests/skull-data.mjs), [trail-data.mjs](../web/gpu/tests/trail-data.mjs) and [terrain.mjs](../web/gpu/tests/terrain.mjs) on the reference checkout. Mirror the 12 live locations and their 5 × 5 sample grids from `shared-world.cjs`, using 12.12 m east and 10.52 m south spacing. Check layer ownership first. Require byte equality for copied arrays and exact categorical IDs, counts and ordering. For translated floating-point geometry, record maximum and percentile errors in metres, adopt fixture-specific tolerances before review and investigate outliers. Compare matched daylight, weather, rear-view, launch, landing and free-flight captures at the same lens, sun and position. Record unavailable locations as failing coverage until their native layers ship.
