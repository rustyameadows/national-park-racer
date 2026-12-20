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

**Skull Rock has its own geometry.** Draw [the detailed catalogue](bundles/JOTR-skull.json) as well as the regional patch. Its origin is `[10320,46,1800]`. Use `files.draws` to resolve the base draws and 243 detail groups in the original study. Select the closest available representation once per set. The place would look bare if you drew the regional ground and its surrounding trees alone. [Five photo studies](../../geography/fieldwork/joshua-tree/skull-rock/views.csv) give locations, lenses and attribution.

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

`node web/gpu/tests/trail-data.mjs` verifies all three trail exports against the independent [browser decoder](../ui/survey.js). [shared-world.cjs](tests/shared-world.cjs) compares the export with the running WebGPU game using the normal browser-test environment. It checks all 52 arrivals, then compares the masks, vertices, actor arrays, blockers, colliders and 25 surface samples per location at Skull Rock, Jumbo Rocks, Cottonwood, Hurricane Ridge, Mora Road, Wawona Tunnel and Mariposa Grove. These are reference checks for a port. They do not certify another renderer or device.
