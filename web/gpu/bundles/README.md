# Shared PARKBOUND world and driver assets

**Use these files as a set.** This directory contains the generated game content, including the detailed Skull Rock layer. All files are ordinary Git objects. A standard checkout includes the binary pages. No Linux build, Git LFS, external download, remote storage key or live game server is required to read them.

[Version fingerprint](../asset-lock.json) · [Driver transforms](../rig.json) · [Play surfaces](../support/README.md) · [Placement and shaders](../runtime/) · [Inspect the playable world](../inspection.md) · [Region reader](../../../geography/regions/README.md) · [Source designs](../../../art/README.md)

From the repository root, `python3 web/gpu/assetio.py verify` checks all catalogues, every referenced page and support file, the 468 assembled driver and kart parts, the 185 shape weights and the paired runtime. It prints **World** and **Full asset set** fingerprints. Compare the Git commit and both fingerprints across machines. This verification only needs Python 3.11 or later. Add `--game /path/to/game` to compare a separate export against the checkout. The world fingerprint includes shared rendering and placement code. A lighting-only change can therefore move it too.

## Which pieces make up a park?

| Layer | Joshua Tree | Olympic | Yosemite |
|---|---|---|---|
| Whole regional terrain, routes, land cover, overview and horizon | [JOTR-region](JOTR-region.json) | [OLYM-region](OLYM-region.json) | [YOSE-region](YOSE-region.json) |
| Authored original Explore level and its edge | [Hidden Valley](JOTR-walk.json) | [Hoh](OLYM-walk.json) | [Cook’s Meadow](YOSE-walk.json) |
| Detailed landmark area | [Skull Rock and Jumbo Rocks](JOTR-skull.json) | See kit and stands | See kit and stands |
| Model library, materials, contacts and survey insets | [JOTR-kit](JOTR-kit.json) | [OLYM-kit](OLYM-kit.json) | [YOSE-kit](YOSE-kit.json) |
| Local vegetation measurements and shore geometry | [JOTR-stands](JOTR-stands.json) | [OLYM-stands](OLYM-stands.json) | [YOSE-stands](YOSE-stands.json) |
| Race | [JOTR](JOTR.json) | [OLYM](OLYM.json) | [YOSE](YOSE.json) |

**Valley of the Gods and Moki Dugway** are one streamed Explore district. Use [VOGS-region](VOGS-region.json) for paths, grades and terrain, [VOGS-kit](VOGS-kit.json) for the 1 m sheets, rock shells and props, [VOGS-stands](VOGS-stands.json) for their placement and [VOGS-walk](VOGS-walk.json) for coordinate scale, lighting and the journal reference. Start with the [field notes and coordinate convention](../../../geography/fieldwork/cedar-mesa/README.md). There is no resident race mesh here.

**The California desert** adds three [surveyed districts](../parks/mojave/README.md). Each uses five catalogues. Start at [Amboy](AMBO-region.json), [Kelso](KELS-region.json) or [Artists Drive](ARTD-region.json). The companion race and walk files share a terrain envelope and differ in grade, start, finish and dressing. Use the matching kit, stands, [Play archive](../support/README.md) and [placement code](../runtime/mojave-forms.js). The [sample exporter](../inspection.md#the-desert-districts) reads either mode outside the browser.

**Island Time** has [ʻAkaka Falls](AKAK-ridge.json), [Hilo Bay](HILO-ridge.json), [Hawaiʻi Volcanoes](HAVO-ridge.json) and [Chain of Craters Road](COCR-ridge.json). Each catalogue contains one race and the corresponding Explore starts. Keep the shared pages between the volcano entrances. [Rebuild instructions](../parks/island_time/README.md) include the source map and race comparison. The Mac build reads these catalogues. The web race picker remains unchanged.

**Blue Ridge Run** uses one catalogue per destination. [Skyline Drive](SHEN-ridge.json), [Abbott Lake](ABBT-ridge.json) and [Linn Cove](LINN-ridge.json) each include a timed race and Explore. The [Smokies](SMKY-ridge.json) supply the Sugarlands, Roaring Fork and Cades Cove visits. Preserve the existing [Fighting Creek circuit](GRSM.json) alongside them. The [construction notes](../parks/blue_ridge/README.md) cover source frames, deck heights, independent start areas and the signed Mac reader.

The other race-only courses are [Acadia](ACAD.json), [Bryce Canyon](BRCA.json), [Lassen Volcanic](LAVO.json), [Mount Rainier](MORA.json), [Redwood](REDW.json), [Rocky Mountain](ROMO.json), [Sunset Crater Volcano](SUCR.json), [White Sands](WHSA.json) and [Yellowstone](YELL.json).

**Skull Rock has two coordinate frames.** The Joshua Tree datum is E 576500, N 3764100, H 1270 m. The detailed site's local origin in the region is `[10320,46,1800]`, or E 586820, N 3762300, H 1316 m. Its footprint starts at regional X 9264, Z 1480 and spans 1344 m east by 1216 m south. Read [formation.js](../runtime/formation.js) for the 0.5 m bed, the separate 0.25 m rock-top grid, detailed draws, visibility and edge. [stone-contacts.js](../runtime/stone-contacts.js) handles contact. Preserve openings under rock and the ground below them. Rendering only the 8 m regional survey here loses the hand-built trail and formations.

[Extract the entire detailed insert](../inspection.md#the-complete-skull-rock-and-jumbo-rocks-insert) to compare decoded buffers, map paths, poses and contact fields against a port. Use `JOTR-region` from the same commit for the surrounding surveyed terrain, the 25 matched campground roads and the 124 labels and separate approaches. The archive includes both. Use the post-correction atlas for navigation.

**Placement also matters.** Use [the terrain worker](../runtime/contours.js), [roads and hand corrections](../runtime/land.js), [plant and prop placement](../runtime/understory.js), [arrival drawings](../runtime/arrivals.js), [boulder transforms](../runtime/boulevard.js), [campgrounds](../runtime/campgrounds.js) and [map IDs](../runtime/camp-index.js) from this same checkout. The meshes alone contain no decision about where a particular tree or site belongs. The runtime computes grade, applies the adjustments, and places the correct instances.

## Read a buffer

[assetio.py](../assetio.py) is the reference Python decoder. The web equivalents are [io.js](../runtime/io.js) and [unpack.js](../runtime/unpack.js). Run this example at the repository root with NumPy available.

```python
import sys
sys.path.insert(0, "web/gpu")
from assetio import catalogue, read_block

cast = catalogue("cast")
maple = cast["drivers"][0]
vertices = read_block(maple["files"]["vb"])
assert len(vertices) % 32 == 0
skull = catalogue("JOTR-skull")
bed = read_block(skull["files"]["bed"])
assert len(bed) == 2689 * 2433 * 2
```

Each buffer has a byte size and an ordered list of `[relative path, byte offset, rows, bytes per row, gzip size, SHA-256]`. Verify the packed bytes, then decompress, undo optional `steps` differences independently in each byte plane modulo 256, and interleave the planes at the requested offset. Use unsigned mask bits. Offsets and vertex strides are bytes. Each chunk restarts its predictors. Several catalogues reference the same file. Resolve every path beside the catalogue, including paths deeply nested inside a draw page.

## Put the driver together

- [cast.json](cast.json) records the twelve drivers, their meshes, tire IDs, grip dimensions, faces and moving coats. [rig.json](../rig.json) supplies the initial assembled pose exported from the same Godot actors. Use [the original art](../../../art/key-art/README.md) to review the result. [textures.json](textures.json), [icons](icons.png) and [the sky](sunrise.png) are shared.
- A cast vertex has float32 XYZ at byte 0, three signed normal bytes at 12, RGBA at 16, two floats at 20 and unsigned 16-bit material and global actor IDs at 28 and 30. The alpha byte on the cast is baked occlusion. Its index buffer uses unsigned 32-bit entries. Read the declared index width for each other mesh family.
- Each part's `matrix` is already in driver space. It consists of three rows of four floats, translation last in each row. For animation use the alternative hierarchy of `joints` and compose each `local` transform once. Never multiply the assembled matrix by the parent a second time. The part index inside a driver is `actor - start`. Driver ID, start offset and starting-grid position are separate.
- `weights` begins at the driver's global `weightStart`. Each morphable part has a global `firstWeight` and channels in source order. Read [the cast packer](../build/cast.py) for the eight-float delta records, packed UV fields and glass range. Keep nonuniform scale when transforming tires. Use [rolling.js](../runtime/rolling.js) for contact, [groom.wgsl](../runtime/groom.wgsl) for deformation and [coat.wgsl](../runtime/coat.wgsl) for fibers. For subsequent poses, the authoritative behavior is [Maple](../../../maple.gd) with [the acting system](../../../racer_acting.gd).
