# Shared driving and contact data

These are the original game bytes selected by `supportFiles` in [run.js](../../ui/run.js). The compiled engine and application code are built separately. The [26 entries](index.json) keep the original filenames, payload lengths, SHA-256 digests and, when a pack spans several files, the ordered part descriptors from the game.

| Entry | Meaning | Producer |
|---|---|---|
| `gauge` | Common compass data | [bundle.py](../../bundle.py) |
| `AMBOplay`, `KELSplay`, `ARTDplay` | Open race line, grid, finish, runoff, timing and pickup rows | [desert_stage.py](../parks/mojave/desert_stage.py) |
| `PARKplay` | The driving line for the original 13 circuits, including the Joshua Tree paths | [bundle.py](../../bundle.py) |
| `PARKfield` | Local surface, road, wet-ground, Lost & Found and support metadata | [contactpack.py](../../contactpack.py) |
| `PARKlanding` and `PARKfloor` | Fast starting-area contact plus the full original Explore level's wheel and obstacle data | [contactpack.py](../../contactpack.py) and [floor.cjs](../build/floor.cjs) |

Replace `PARK` with the four-letter code, for example `JOTRlanding`. For an entry with a fourth element concatenate its parts in the listed order. Validate each part and the final payload. `read_support` in [assetio.py](../assetio.py) implements the operation. Gauge, play and field payloads are ZIP archives. The two contact payloads use [meshcodec](../../meshcodec.py). These are separate from the [render buffers](../bundles/README.md).

The original Explore level, the regional terrain worker and the detailed Skull Rock site each supply different parts of a drive. Keep [the regional support queries](../runtime/region.js) paired with [their actual surfaces](../bundles/). A home-level collision package alone cannot describe a landing at Skull Rock. All coordinates and access are for the game.
