# Where PARKBOUND keeps the work

**For two people building the same park, share the commit and the World hash.** The Git commit pins the entire project. The World hash covers the regional and local terrain, race courses, contacts, support packs and the code that places things. The full asset hash adds the cast, rig and texture library. A shader change can affect both hashes even when the elevation samples stay identical. [asset-lock.json](../web/gpu/asset-lock.json) also gives per-catalogue and per-runtime-file fingerprints.

Run `python3 -B web/gpu/assetio.py verify --tracked` at the repository root with Python 3.11 or later. This checks every page, gameplay pack, rig and art master. It catches a new file that works locally but never got staged, even inside an ignored directory. In an extracted source archive without Git, omit `--tracked` and check the artwork separately with `(cd art && sha256sum -c SHA256SUMS)`.

## Asset index

| What you need | Files to keep together |
| --- | --- |
| Visual targets | [12 original driver and kart images and two race props](../art/key-art/README.md), [angle sheets and close studies](../art/studies/), [standards](../art/README.md), [early directions](../art/direction/README.md), [PNG checksums](../art/SHA256SUMS) |
| Cast in motion | [Maple and rig construction](../maple.gd), the root `trail_*.gd` and `camp_*.gd` files, [acting](../racer_acting.gd), [treads](../tread.gd), [cast packer](../web/gpu/build/cast.py), [mesh catalogue](../web/gpu/bundles/cast.json) and [joint hierarchy](../web/gpu/rig.json) |
| Courses and terrain | [Course data](../atlas/), [original Explore areas](../explore/), [geography](../geography/), [field studies and source register](../geography/fieldwork/README.md), [park construction](../web/gpu/parks/), [terrain process](park-terrain.md) |
| World the game draws | [All GPU catalogues and binary pages](../web/gpu/bundles/README.md), [runtime placement and shading](../web/gpu/runtime/), [contact and gameplay packs](../web/gpu/support/README.md), [grid reader](../geography/regions/README.md), [offline mesh, atlas and patch exports](../web/gpu/inspection.md) |
| Cedar Mesa, Moki Dugway and Valley of the Gods | [Registered sources](../geography/fieldwork/cedar-mesa/README.md), [construction and checks](../web/gpu/parks/cedar/README.md), [compiled survey](../web/gpu/bundles/VOGS-region.json) |
| Amboy, Kelso and Artists Drive | [Field studies](../geography/fieldwork/mojave/README.md), [build, coordinates and route choices](../web/gpu/parks/mojave/README.md), [capture cameras](../web/gpu/parks/mojave/lenses.json), [shipped start cards](../web/ui/art/places/) |
| Pacific Passage · Washington | [Public measurements and references](../geography/fieldwork/pacific-passage/README.md) · [deck surveys](../geography/fieldwork/pacific-passage/data/spans.json) · [licensed photographs](../geography/fieldwork/pacific-passage/plates/README.md) · [Terrain, buildings and ferry](../web/gpu/parks/pacific_passage/README.md) · [atlas](../apple/Assets/PassageSurveys.bin) · [game profiles](../bible/measurements/passage-lines.json) · [4K review](../apple/Tests/PacificPassage4K.sh) |
| Canyon Country · Utah | [Public data, lidar profiles and photographs](../geography/fieldwork/canyon-country/README.md), [four races and shared Explore terrain](../web/gpu/parks/canyon_country/README.md), [desk relief](../apple/Assets/CountrySurveys.bin), [timed lines](../bible/measurements/country-lines.json) and [camera register](../web/gpu/parks/canyon_country/cameras.json). Keep the original VOGS bookmarks separate. |
| The Grand Staircase · Utah | [Field archive, sources and rights](../geography/fieldwork/grand-staircase/README.md), [courses and visits](../web/gpu/parks/staircase/README.md), [desk relief](../apple/Assets/StaircaseSurveys.bin), [timed lines](../bible/measurements/staircase-lines.json) and [72 cameras](../web/gpu/parks/staircase/cameras.json). BRCA retains Navajo Loop and AMPH adds the rim. HOGB, LCYN and BURR share the eastern field. |
| California Dreamin’ · California | [Field archive and credits](../geography/fieldwork/california-dreamin/README.md), [courses and visits](../web/gpu/parks/california/README.md), [desk survey](../apple/Assets/CaliforniaSurveys.bin), [measured race profiles](../bible/measurements/california-lines.json), [camera positions](../web/gpu/parks/california/cameras.json), [four races at 4K](../bible/movies/california-dreamin.mp4) and [reproduction steps](../bible/README.md#refresh-california-dreamin). REDW retains the grove lap and BALD holds the road, creek and walking visits. |
| Grand Canyon Country · Arizona | [Public data, imagery and licences](../geography/fieldwork/grand-canyon-country/README.md), [course and Explore build](../web/gpu/parks/grand_canyon/README.md), [viewpoints](../web/gpu/parks/grand_canyon/cameras.json), [four route previews](../apple/Assets/ArizonaSurveys.bin), [finish music](../apple/Tools/grandview/README.md) and [measured elevations](../bible/measurements/canyon-lines.json). Sunset Crater retains SUCR and adds BONI for Explore. Check [4K presentations](../bible/measurements/grand-canyon-country-4k.json) separately from the [Grandview camera rise](../bible/measurements/grandview-lift.json). |
| Big Bend · Far West Texas | [Source archive](../geography/fieldwork/big-bend/README.md), [image register](../geography/fieldwork/big-bend/imagery/register.json), [photo rights](../geography/fieldwork/big-bend/data/photos.json), [generator and checks](../web/gpu/parks/big_bend/README.md), [64 camera records](../web/gpu/parks/big_bend/cameras.json), [terrain maps](../apple/Assets/BigBendSurveys.bin) and [game elevations](../bible/measurements/bend-lines.json). All four stages share one park. |
| Island Time | [Survey archive](../geography/fieldwork/island-time/README.md), [source rights and credits](../geography/fieldwork/island-time/data/register.json), [photo register](../geography/fieldwork/island-time/data/photos.json), [rebuild and measurements](../web/gpu/parks/island_time/README.md), [card cameras](../web/gpu/parks/island_time/cameras.json), [terrain maps](../apple/Assets/IslandTimeSurveys.bin) and [sound generator](../apple/Tools/island_ambience.py). The two volcano entrances share a landscape. |
| Blue Ridge Run | [Survey archive and use terms](../geography/fieldwork/blue-ridge/README.md), [routes, coordinates and reproducible export](../web/gpu/parks/blue_ridge/README.md), [camera register](../web/gpu/parks/blue_ridge/cameras.json), [Mac staging](../apple/Tools/stage_ridge.py), [water sounds](../apple/Tools/ridge_ambience.py) and [4K review](../apple/Tests/BlueRidge4K.sh) |
| Skull Rock and Jumbo Rocks | [Source geometry](../web/gpu/parks/skull/), [photo register](../geography/fieldwork/joshua-tree/skull-rock/album.csv), [matched views](../geography/fieldwork/joshua-tree/skull-rock/views.csv), [detail catalogue](../web/gpu/bundles/JOTR-skull.json), [full insert reader](../web/gpu/inspection.md#the-complete-skull-rock-and-jumbo-rocks-insert), [camp survey](../geography/fieldwork/joshua-tree/camps/jumbo.md), [local transform](../web/gpu/runtime/formation.js), [contacts](../web/gpu/runtime/stone-contacts.js) and the rest of JOTR |
| Surfaces and lighting | [Original material studies](../Texture-prompts.md), [materials](../materials/), [light maps](../lighting/), root textures, `.dat` and `.gdshader` files, [GPU materials](../web/gpu/build/materials.py), [texture catalogue](../web/gpu/bundles/textures.json) and the WGSL files in runtime |
| Identity and interface | [Controller originals and encoder](../art/controllers/README.md), [identity and share art](../art/identity/README.md), [UI images and type](../web/ui/art/), [paddock](../paddock/), [postcards](../postcards/) and root fonts with [license](../Lato-licence.txt) |
| Sound | [Score source](../score.py), [music](../music.gd), [sound library](../sounds/), [wind](../wind.gd) and [carved.wav](../carved.wav) |
| Behavior | Root Godot project and scripts including [races](../race.gd), [collisions](../collisions.gd) and [drivers](../pilots.gd), [web overlay](../web/overlay/), [GPU integration](../web/gpu/game.patch), [UI](../web/ui/), [game checks](../tests/) and [renderer checks](../web/gpu/tests/) |
| Direction | [Original game concept](research/PARKBOUND-Game-Concept-and-Play-Bible.md) and [native Apple rebuild brief](apple-rebuild.md) |

## How the archive grew

These are points in history. Use the current tree to take a complete copy. The original assembly commits predate the shared binary archive.

| Revisions | What they introduced |
| --- | --- |
| `06ea4fff`, `9ffcbc7e`, `ec0278ea` | Concept reference, 13 circuits and first Explore areas |
| `cc5c2354`, `a0b65653`, `5f4d369c` | Travel karts, reactions and controller illustrations |
| `81bd7344`, `45192a52`, `7f6fc533` | Live WebGPU, three regions with Skull Rock, matching physics |
| `53054fa0`, `71b79be2`, `65e5afaf`, `1b052a99` | Eyes, rear assemblies, animated coats, muzzles and eyelids |
| `4dd2af11`, `51988b05`, `78d04809`, `9bf4c226` | Explore air controls, racing passes, campsite map and Cottonwood groups |
| `45156afc`, `c3a8f6fe` | Original key art, supporting studies, controller sources and identity |
| `15fea2f3` through `36c2e74f` | GPU archive including `3de90e63` for Skull Rock and `f10b35db` for support and pose data |
| `cbaec483`, `f6dba7dc`, `c70a10ad` | Pinned regional surveys, evidence register and portable world readers |

Use `git log --follow -- path/to/file` to see a specific change. New pages have content-based names. Follow the referring JSON catalogue to find the prior version. Git retains the replaced bytes under the old revision.

## Scope

The repository includes source, recipes, curated evidence, original authorized art and assets required by the game, including generated data used by other platforms. The [field register](../geography/fieldwork/README.md) identifies external imagery and survey sources. Remote providers can change them. Preserve measurements, credits and durable links when using new evidence. Keep project-owned work that would otherwise be lost.

Replaceable SDKs, build folders, downloaded survey caches, playtest ZIPs, captures, review videos, throwaway variants and test logs stay outside this tree. The user's personal controller hub is a separate application. The game-side [motion reader](../web/motion.py) and [flick logic](../web/parkbound_flick.py) live here. Keep credentials, device profiles and private downloads out of this public repository.
