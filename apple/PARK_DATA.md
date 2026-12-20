# Park data coverage and the route to parity

**The largest gap is regional Explore.** The native build has the detailed Skull Rock and Jumbo Rocks insert and the three original walking areas. From the nine regional catalogues it keeps the coarse Joshua Tree ridge grid and the Jumbo Rocks campground metadata. A free camera can reveal the missing terrain and placements beyond these local areas.

This audit uses main `611e07dc` and a clean staging run of the Mac 0.5 scripts. Run the check against each shipping product as well. The numbers below measure packed data only. Game behavior and visual fidelity require separate comparisons.

| Measure | Result |
|---|---:|
| Source catalogues | 28 |
| Identical / projected subset / absent | 6 / 14 / 8 |
| Distinct source pages | 12,554 · 818,747,577 bytes |
| Referenced by the native catalogues and verified | 2,595 · 467,163,704 bytes |
| Reachable through current Swift readers | 2,595 · 467,163,704 bytes |
| Staged with no identified reader | 0 · 0 bytes |
| Missing from all native catalogues | 9,959 · 351,583,873 bytes |
| Missing regional pages after shared-page deduplication | 4,018 · 308,737,376 bytes |
| Missing race pages after shared-page deduplication | 5,941 · 42,846,497 bytes |

The product references 20.7% of the distinct packed pages and 57.1% of the packed bytes. Chunks vary sharply in size. Shared pages count once in those totals, even when present in many catalogues. JSON metadata, gameplay packs, art, sounds, native pose tracks and application code are outside the page denominator.

## Keeping terrain development moving on Linux

Keep authoring and exporting terrain on Linux with the current pipeline. Publish the catalogues together with all newly referenced pages, shared gameplay data, runtime changes and the matching asset lock. The Mac build follows paths in the catalogues and verifies each referenced page. It does not need a second Apple export. New file formats, shader logic, placement rules, contact semantics and new geography outside the active areas still need native work.

After bringing a new main revision into the Mac branch, build and use the last tested Mac commit as the comparison point. The comparison reads its lock directly from Git. It does not switch branches, rewrite locks or modify the source data. On this update it detected changes in the Skull Rock, regional Joshua Tree and Joshua Tree kit catalogues even though the latter two kept the same page counts. The product contains Skull Rock in full, a portion of the region and none of the separate kit. Review all changed runtime files even if their associated assets retained the same layout.

```sh
python3 -B web/gpu/assetio.py verify --tracked
apple/Tests/test-regions.sh
apple/Tools/build.sh
python3 -B apple/Tools/check_coverage.py --source origin/main --since 4d44ff18 --require-clean --json apple/.build/coverage.json
```

Fetch main first. The source check compares the local data with the full lock at the fetched commit. The report records that commit and the prior revision. The product records the source world, combined revision and staged page count in `Contents/Resources/ParkData.json`. The check validates those fields against the source and verifies the staged files separately. A matching source revision alone cannot establish feature parity.

### Regional decoder result

At `611e07dc` the [offline Swift test](Tests/test-regions.sh) matched the [production JavaScript decoder and sampler](Tests/RegionReference.mjs) for all 3,933 height grids. These include 3,515 local grids, 400 intermediate grids, three entire-region ridge grids and 15 inset or skyline grids. The test compared decoded height and terrain channels, 19,665 interpolated height queries, 7,394 shared edges and the three walk boundaries. One local run peaked at 78 MiB resident memory for the native test process. The separate production terrain test also passed for all three parks.

Run the script with Node 22.7 or newer and Xcode against the source checkout. It operates on one grid at a time with the same packed-page reader the app uses. The offline result establishes compatibility with the terrain format. The current game does not yet stream those regional heights for wheels, footsteps, landings or Metal draws. Its in-game scope is shown below.

## Reproduce the check

Use Python 3.11 or newer from the repository root. Pass a built app, its `Contents/Resources` folder, or the `bundles` directory. The default points at the Release product created by `apple/Tools/build.sh`.

```sh
python3 -B apple/Tools/check_coverage.py --require-clean \
  --world de51dbc848ec366b1f866a0b717ea01d5b5bbce54fd566616a410254104eae5c \
  --json apple/.build/coverage.json
```

The default run recomputes both [source fingerprints](../web/gpu/asset-lock.json) with [assetio.py](../web/gpu/assetio.py). It validates the intended projection of each manifest, checks every referenced product page's path, length and full SHA-256 against main, and compares the converted play data to the original packs. The combined fingerprint for this baseline is `a1793ebf67634a9dcf7f6377780a2bd246b623d88b63785b7946c4e4d0cd4dbe`. Pass `--repo` to choose a different checkout and `--quick` only for iteration. Quick mode skips independent verification of the entire source tree.

A passing check establishes that the intended subset was assembled correctly. `--require-clean` also rejects orphan pages from incremental packaging. `--require-full` is an intentionally failing gap check at this milestone. Update the projection and native reader inventory as each new layer ships. The JSON includes missing pages, unreferenced files, unread pages, per-catalogue counts and hashes. Do not regenerate the lock to silence a mismatch.

**Skull Rock regression.** The canonical catalogue digest at this revision is `c9b9cdb16b87deaba869a1af682c93196854cf11c2be55da253e085ccf62f581`. The pre-merge product's `029dc147…` had 243 detail tiles and different ground, contact, geometry, guide and sign pages. The audit rejected that product. Clean staging reproduces 242 tiles, 1,605 rock groups and 541 distinct referenced pages. Verify both the digest and the playing surface before using a prior capture for comparison.

## Coverage matrix

Each row counts distinct packed pages within that catalogue. The reader column is a static inventory of reachable file fields in the native loaders. It cannot prove that each page was drawn, every record was interpreted or a given session used every asset. Detail tiles are the separate spatial records in the catalogue's `pages` list. One tile can reference several packed pages, including shared ones.

| Catalogue | Source pages | Staged | Reader | Staged bytes | Detail tiles staged / source |
|---|---:|---:|---:|---:|---:|
| `ACAD` | 707 | 54 | 54 | 17,304,149 | 16/661 |
| `BRCA` | 162 | 57 | 57 | 25,436,204 | 16/111 |
| `GRSM` | 661 | 34 | 34 | 15,767,928 | 8/627 |
| `JOTR` | 136 | 55 | 55 | 34,887,584 | 10/74 |
| `JOTR-kit` | 33 | 0 | 0 | 0 | — |
| `JOTR-region` | 1,228 | 1 | 1 | 681,651 | — |
| `JOTR-skull` | 541 | 541 | 541 | 96,064,719 | 242/242 |
| `JOTR-stands` | 30 | 0 | 0 | 0 | — |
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

### What the native game reads

- [Driver geometry](Geometry/ParkGeometry.swift), [coat](Renderer/Coat.swift) and [DriveAssets](Parkbound/Drive.swift) can reach all cast and common material pages. The source rig verifier checks 468 parts and 185 shape weights. Native driving uses separately sampled poses and motion curves. A matching page count does not establish pose-by-pose equivalence.
- [Race staging](Tools/stage_races.py) and [RaceLandscape](Renderer/RaceLandscape.swift) select 112 of 6,996 fine terrain tiles by intersecting road bounds expanded by 15 game units. Each race keeps its base mesh, instances, light, exposure and coarse distant terrain. The 13 routes are playable without loading every distant tile.
- [ExploreLandscape](Renderer/ExploreLandscape.swift) loads all 1,363 original walk detail tiles and all 242 Skull Rock detail tiles when their local destination opens. [ExploreDraws](Renderer/ExploreDraws.swift) selects draws separately. The walk catalogues include additional metadata such as `underfoot` draw groups that still need a semantic comparison with the browser. [SkullRockGround](World/SkullRockGround.swift) reads the bed, surface, lookup, caps, map strokes, `tour`, `pace` and the introductory `look` and `slow` path. Its campground reader uses the 124 labels, 25 road strokes and 124 approach hints embedded in the region JSON. [Horizon](Renderer/Horizon.swift) uses the 128 m ridge grid for scenery alone.
- [The gameplay index](../web/gpu/support/index.json) covers 23 packs in 28 files, totaling 33,290,931 bytes. The audit matches 15 native route files against the 13 `play` ZIPs, including both Joshua Tree branches. The eleven regional `profile.dat` files are not copied intact. Check the values embedded in race rules separately. The `gauge` pack is not staged as a native compass resource.
- [Explore staging](Tools/stage_explore.py) translates nine packs, three sets of `floor`, `landing` and `field`, into 18 derivatives. For each walk the audit checks ground, ordered solids, trail line, finds, shoreline and lookout/mapping data. It also checks the two shared PNGs. Matching these 35 files verifies conversion against the selected inputs. The obstacle conversion shares the staging parser, so independent contact probes below are still required.

## Delivery order and acceptance checks

1. **Pin the source and keep a clean product.** Record commit, both hashes, camera, driver, fixed-step input log, weather, light and resolution with every reference capture. Start each release from an empty resource destination. Fail the build on a changed source lock, bad gzip extent, unknown reference, stale file, missing derivative or orphan page. Preserve the old playable generation on a failed update.
2. **Close the local data gap first.** Compare the Skull Rock introductory and full guided paths against the original trajectories and timing. Compare all decoded buffers with [skull-data.py](../web/gpu/build/skull-data.py) and [trail-data.py](../web/gpu/build/trail-data.py). Verify the local origin `[10320, 46, 1800]`, scaled and unscaled axes, complete bed and type grids, lookup, rock tops, named roads, deck profiles, GPS pairs, terrain triangles, solids, shallow water, viewpoints and the ranger. Test the 25 campground strokes and verify each map label against its separate arrival position.
3. **Move the verified regional decoder into the live game with bounded streaming.** Integrate the original `region`, `kit` and `stands` data for Joshua Tree, then Olympic and Yosemite. They include 1,111, 1,461 and 943 regional cells and 341, 74 and 80 kit models respectively. Preserve source ordering, double-precision geographic coordinates and source origins. Stage the data offline or as verified versioned packs. Stream the 64 m focus grid and 2,048 m / 8,192 m coverage rings. Prioritize wheel, walker and camera support before scenery. Publish a new generation only after contact and visual data agree. Test reverse travel, flight, rapid park changes, corrupt pages, eviction and an offline revisit.
4. **Port placement as well as decoded assets.** Use [world-sample.mjs](../web/gpu/build/world-sample.mjs) and the [production runtime](../web/gpu/runtime/) as executable references. Preserve graded roads, masks and crossing overrides, inset blending, planting exclusions, actor order, campsites, signs, services and collision rules. Compare final atlas output for all 52 named starts and 517 Joshua Tree campsite label/arrival pairs. Test all 124 picnic-table contacts. Preserve the Hidden Valley cutout blend between −2 m and 16 m. Never treat a skyline height as drivable support.
5. **Finish race detail and shared data.** Replace the fixed near-road projection with a bounded visibility-driven selector when distant detail is needed. Validate coarse-to-detail replacement, original crown and underfoot draw rules, regional profiles, gauge output, the two alternate race lines and all 13 course traces. Verify the cast's pose stack, wheel transforms and driver-specific gesture samples against the same recorded times. Keep both split cameras independently culled.
6. **Prove use, then close the gate.** Add per-reader counters and page-ID traces at the native decoder, terrain worker, support query and Metal draw stages. Exercise a deterministic sweep covering every published data family and record any intentionally replaced representation with a byte or numeric equivalence fixture. Require every source page to be accounted for, a clean full-coverage audit, zero unclassified omissions, and independent passing geometry, gameplay and visual comparisons. Keep residency bounded and publish measured memory, hitch times and missed frames on the actual Mac. Shipping every page without decoding and testing it does not satisfy this gate.

### Benchmark stops

Use the [inspection guide](../web/gpu/inspection.md) and [shared-world test](../web/gpu/tests/shared-world.cjs) to generate the same input points for both implementations. The coordinates below are regional metres east and south, before local rebasing.

Running the production [atlas builder](../web/gpu/build/world-sample.mjs) at this revision yielded 25 starts, 10 guide records and 650 corrected lines in Joshua Tree, 12 starts, 5 guides and 2,228 lines in Olympic, and 15 starts, 7 guides and 4,872 lines in Yosemite. Only Joshua Tree returned campsite records, 517 in total. The Mac now projects 124 Jumbo arrival hints onto the corrected roads. Four representative approaches have independent position checks. Compare every projected lane and heading as the regional atlas lands. For example, campsite 14 has label `(9841.75, 2511.48)` and approach hint `(9852.93, 2447.95)`. Its authoritative arrival is `(9853.828088, 2436.911679)` with heading `−2.981014` radians, approximately 75.5 m from the label.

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
