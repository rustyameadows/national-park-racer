# Reading the same world outside the renderer

First check [the shared files](bundles/README.md) with `python3 web/gpu/assetio.py verify`. Use one Git revision for the catalogues, runtime, contact data and readers. The commands below create **temporary inspection data** from that checkout. Keep the generated samples out of Git. All require a new output directory. No graphics hardware, Godot installation or network connection is involved.

## A reference patch at Skull Rock

```sh
node web/gpu/build/world-sample.mjs JOTR 10326.54 1775.43 /tmp/parkbound-face
```

With Node 22.12+ this runs the production [regional page selector](runtime/region.js), [geometry worker](runtime/contours.js), [planting](runtime/understory.js) and contact queries for a stationary camera with all requested pages resident. X is east and Z is south of the park origin, in metres. Examples for other places are `JOTR 9799 2427.3` for Jumbo Rocks, `OLYM 33090.7 -11571.2` for Hurricane Ridge and `YOSE 1513.6 1671.47` for Glacier Point.

Look in `index.json`. It is written last and includes the expected World fingerprint from the checkout, tile IDs, projected origin, scale, metadata, names, sizes and digests for the emitted arrays. Verify the checkout itself to rule out stale inputs. Numeric arrays are little-endian and follow the game's typed array layout.

| Field | What to import |
|---|---|
| `sample` | Which layer owns the point. Regional and Skull Rock samples include bed height relative to the park origin, absolute altitude, surface, water, a tire probe with 22 cm step clearance and another from above. A probe is a diagnostic reading, not a simulation of the sprung kart. |
| `center`, `alt`, `type` | Patch centre snapped to the same 64 m grid as a parked player. The regional near ground is a 257 × 257 float32 grid at 1 m spacing. North is the first row. A separate byte grid stores land cover. [The triangle diagonal and special decks](runtime/land.js) matter for contact. |
| `vb`, `index`, `blocks` | Regional 32-byte vertices in scaled game units. One shared 32 × 32 quad index array, uint16. Each block gives base vertex, ring level, centre XYZ and half-extents XYZ. Use all rings for the landscape. Rebase for the camera only after translation. |
| `mask`, `junctions`, `inset`, `approach` | Road edges, water, crossings and wider terrain cues. Use [region.js](runtime/region.js), [terrain.wgsl](runtime/terrain.wgsl) and [country.wgsl](runtime/country.wgsl) as layout references. |
| `actors` | Unculled sets of 10 float32 values. Model index into `meshNames`, XYZ metres, width/height/depth factors, yaw radians, tint and a type-dependent tag. Read [Stands.update](runtime/stands.js) for the sloped log and neighbour conventions. Keep the names in file order. |
| `colliders` | Five float32 values per footprint. X, Z, radius, top above datum and a flag used for low obstacles. [Granite surfaces](runtime/stone-contacts.js), shelters and crossings have additional tests. |
| `skull-bed`, `skull-type`, `skull-lookup`, `skull-cap` | Present on a close approach. [Formation](runtime/formation.js) owns the area at X 9264–10608, Z 1480–2696. The already integrated bed is int16 in 1/128 m steps plus 46 m. The separate quarter-metre surface uses the lookup table and 64 × 64 blocks. Ignore negative lookup entries and samples below the bed. |

**Skull Rock has its own geometry.** Draw [the detailed catalogue](bundles/JOTR-skull.json) as well as the regional patch. Its origin is `[10320,46,1800]`. Use `files.draws` and `pages` to resolve the base draws and streamed detail. Select the closest available representation once per set. The place would look bare if you drew the regional ground and its surrounding trees alone. [Five photo studies](../../geography/fieldwork/joshua-tree/skull-rock/views.csv) give locations, lenses and attribution.

## The complete Skull Rock and Jumbo Rocks insert

```sh
python3 web/gpu/build/skull-data.py /tmp/parkbound-skull
```

Use Python 3.11+ and NumPy. This reads the [same catalogue](bundles/JOTR-skull.json) and expands its complete geometry, materials, signs, local light, sky, poses, trail, map and contacts into a fresh directory. `index.json` gives the expected World hash, file sizes, per-file SHA-256 digests, bounds, counts and page attributes. Its `sha256` is the canonical catalogue digest in [asset-lock.json](asset-lock.json). The plain files take roughly 336 MiB. The packed originals live in Git. Change the authored inputs and rebuild the catalogues if a placement needs editing.

| Data | How to read it |
|---|---|
| `vb.bin`, `ib.bin` | Base geometry. The [28-byte layout](runtime/main.js) is float32×3 position at 0, snorm8×4 at 12, unorm8×4 at 16, float16×2 at 20, uint16×2 at 24. Each batch declares its own 16 or 32 index bits. |
| `objects.bin` | 64-byte pose records. Three float32×4 rows with translation in W, then a float32×4 tint. The shader uses first instance + instance offset + the second vertex tag. Apply the pose in local game units. Divide by 1.62 then add (10320, 46, 1800) to obtain regional metres. |
| `draws.json` | An array of base draws, per-page draw lists and the local course. A draw stores kind, index count, first index, base vertex, first instance, instance count, XYZ centre, XYZ half-extents, near, far and rock group. First index and base vertex count elements. Kind 1 is ground, 2 granite, 4 plants, 7 grit, 5 structures and 11 glass. Use [the shader](runtime/geometry.wgsl) and [materials](runtime/boulders.wgsl) with the common textures. |
| `detail/` | Resolve each page ID against `index.pages` and its corresponding draw list. Draw a rock group once. Prefer layer 0 up close, layer 1 farther away, then the resident base. [Formation.draw](runtime/formation.js) owns visibility and ranges. The current insert has 1,605 groups in each tier and 242 streamed pages. Read the counts from the index. |
| `bed.bin`, `type.bin`, `lookup.bin`, `cap.bin` | Byte-compatible with the `skull-` arrays from the patch export. The 2689 × 2433 bed has already been integrated. X is the fast axis. Add the 46 m offset after dividing signed heights by 128. The 84 × 76 signed lookup addresses 64 × 64 rock-top blocks. A negative entry means no upper block. Use [stone-contacts.js](runtime/stone-contacts.js) for step clearance. |
| `course.json`, `tour.bin`, `pace.bin`, `look.bin`, `slow.bin` | The course is also the third entry in `draws.json`. Its local XZ paths use unscaled metres. The 25 `campIds` correspond to `camp` by index. The two packed paths contain float32 X, Z and cumulative distance, with separate float32 speeds. Map strokes and the guided drive have different sampling. |

The route passes two road crossings and follows part of the campground network. To check a match with the [field studies](../../geography/fieldwork/joshua-tree/camps/jumbo.md), compare the steps at (10135.62, 2326.00), the stage near (10067.81, 2424.15), the painted bay at (9718.19, 2461.77) and the perched cap at (9932.73, 2530.68). These coordinates are regional metres. A site label can be dozens of metres from its arrival. Use the final atlas below for both.

## The desert districts

The same tool reads Moki Dugway and the Valley of the Gods (`VOGS`) as well as Amboy Crater (`AMBO`), Kelso Dunes (`KELS`) and the Artists Drive area (`ARTD`). Supply a new output directory for each command. The [Cedar Mesa field book](../../geography/fieldwork/cedar-mesa/README.md) and [California build notes](parks/mojave/README.md) give the coordinate systems and limitations.

```sh
node web/gpu/build/world-sample.mjs VOGS 208.5 377.1 /tmp/parkbound-dugway
node web/gpu/build/world-sample.mjs AMBO 841 -1498 /tmp/parkbound-overlook
node web/gpu/build/world-sample.mjs AMBO --stage 1656 -1897 /tmp/parkbound-bristol
node web/gpu/build/world-sample.mjs KELS 102.5 917.5 /tmp/parkbound-crest
node web/gpu/build/world-sample.mjs ARTD --atlas /tmp/parkbound-artists
```

* **Explore** uses `lines` and `grades`. The three California races use `--stage` with the same local x and z. This selects `race`, `deck`, the timing widths and the race-only objects. The journal is a Float32 array of XYZ triples in game units. The California paths are open. Their recorded horizontal length is in metres.
* **Contact** uses the grade, any bridge spans, elevated support and the colliders. At Bristol Ditch, compare the deck sample against the recessed visible wash and approach. In these districts the mask's blue byte encodes extra road width in 1/24 m increments. Water coverage is zero. Use `alt` and the support functions for the final wheel height.
* **Rendering** also reads the kit skyline, surface panels and geometry, the stands records, the district shaders and the roster of names in the same revision. The sampled patch is a reference at one location. Keep the complete set of pages for streaming and the matching Play archive for timing. The [cross-check](tests/shared-world.cjs) compares contact samples and hashes the buffers from the running game.

## The final atlas

```sh
node web/gpu/build/world-sample.mjs JOTR --atlas /tmp/parkbound-joshua
```

Use `OLYM` or `YOSE` in place of `JOTR` for the other regions. The atlas option also uses Python 3.11+ for the original trail entry. Set `PYTHON` to a specific executable if needed.

- `atlas.json` contains district lines **after** the authored corrections, a name table, starts, roadside landings and guided paths. Line `xy` is a flat list of metre pairs. Kind 0 marks boundary rings. Resolve the name index against `names`. Keep polygon holes.
- The 52 named starts include the three original local entrances. Each of the 517 Joshua Tree site records has a separate label point and an arrival `[x,z,heading]`. Heading is in radians clockwise from north. Use the arrival for the kart. The map icon can be metres away.
- Normal guide `triples` are X, Z and station. `pace` carries the corresponding speed samples. Skull Rock's route is already in its own catalogue. The local walk areas also contain their original visitor trails. These are separate from the thirteen race lines.

## The three local trail areas

```sh
python3 web/gpu/build/trail-data.py JOTR /tmp/parkbound-hidden-valley
```

Use Python 3.11+ with NumPy. This opens the complete landing and floor packages for Hidden Valley, Hall of Mosses or Cook’s Meadow. These older surveys supply the local driving surfaces inside their original bounds. Import their visible `-walk` geometry too.

- `xyz.bin` contains the exact float32 XYZ contact vertices in scaled units. Use `groups` in the index for square side including any skirt, tile count and byte offset. Skip the border indicated by `skirt` when indexing terrain. Divide by the scale once. The [original ground implementation](../../explore/ground.gd) interpolates across the same diagonal as the mesh.
- `field.bin` has four bytes per sample at 0.5 m. RG holds the routes, B holds water and A the surface paint. `shoreline.bin` and `cover.bin` keep the original one-byte, 1 m channels. `relief.bin` is the 1 m RGB map. `mapping.bin` is the 5 × 5 array of signed integer geographic pairs.
- `trail.bin` and `gps.bin` keep the original float32 XYZ path and corresponding int32 GPS pairs. `streets.json` stores local paths and IDs. `spans` stores the bridge profiles and `decks` the boardwalk stations. Apply [the crossing logic](../../explore/crossings.gd) after the bare ground.
- `contacts.json` keeps the ordered solids, chips, bevelled caps and viewpoints. Spatial dictionaries use `[key,value]` pairs so vector keys and insertion order survive JSON. A repeated entry in the next 6 m cell is intentional. The ranger desk is added at runtime.
- Inside Hidden Valley, [the Intersection Rock cutout](runtime/valley.js) grades between the local surface and the regional insert. [The game patch](game.patch) describes the −2 m to 16 m blend. A regional sample inside the original walk area points to the owning catalogue instead of reporting an approximate height. Check the inset distance before combining them.

## Check the translation

Run these checks from the repository root. The first three run offline with Node 22.12+, Python 3.11+ and NumPy.

```sh
node web/gpu/tests/skull-data.mjs
node web/gpu/tests/trail-data.mjs
node web/gpu/tests/terrain.mjs web/gpu/bundles
```

- [Skull Rock](tests/skull-data.mjs) compares every decoded buffer, texture, draw and map path against the production decoder. The [original trail test](tests/trail-data.mjs) checks the three older areas against the independent [browser decoder](../ui/survey.js).
- [Terrain](tests/terrain.mjs) checks regional seams and placement, the 25 local campground strokes and their corrected atlas roads, all 124 table contacts, all campsite arrivals and the Skull Rock steps. The expected map and contact data come from the same Git revision.
- With the normal browser test environment, [shared-world.cjs](tests/shared-world.cjs) compares all 52 named starts and 517 label and arrival pairs with the running WebGPU game. It checks the complete Skull Rock contact fields and map paths, then masks, vertices, actor arrays, blockers, colliders and 25 point samples at each of 12 locations. These include the north steps and sites 14, 75, 118 and 122. Compare the native result to these same samples separately.
