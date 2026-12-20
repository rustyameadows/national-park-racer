# The common regional survey

[World catalogue index](../../web/gpu/bundles/README.md) · [Export an actual patch](../../web/gpu/inspection.md) · [Original three trail areas](../explore/README.md) · [Survey licences and sources](../../web/gpu/parks/sources.md)

The reference version of each map lives **once** in [the game bundles](../../web/gpu/bundles/). Read the `-region` and `-stands` catalogues with [survey.py](survey.py) and NumPy to inspect the same decoded grids that ship with the game. The overview, horizon, higher resolution terrain, route vectors, local tree plots and shoreline all come from Git. The individual downloads used during surveying are upstream sources and can change.

## Inspect the survey at Skull Rock

From the repository root, with Python 3.11+ and NumPy installed, try this.

```python
import sys
sys.path.insert(0, "geography/regions")
from survey import Survey

park = Survey("JOTR")
x, z = 10320, 1800
assert park.tile_id(x, z) == 620
(x0, z0), elevation, cover, trees = park.tile(x, z)
assert (x0, z0) == (8460, 580)
assert elevation.shape == cover.shape == (257, 257)
assert trees.shape == (129, 129)
print(park.meta["epsg"], park.meta["utm"], elevation.min(), elevation.max())
```

- Use X east, Z south, elevations in metres. Samples use `[south_row, east_column]`. The northwest corner of the 2,048 m tile is `(x0, z0)`. There is a shared sample on the far edge. The survey spacings are 8 m for elevation and land cover and 16 m for the density lattice. Source resolution and game spacing differ.
- `park.tile(x, z, "horizon")` reads an intermediate 8,192 m tile at 32 m spacing. `park.overview()` reads the full rectangle at 128 m. The tile dictionaries are sparse. A missing key outside coverage is not an empty desert.
- `park.vectors()` gives integer pairs. For routes, read `(kind, count)` then `(name_id, 0)` then `count` X,Z differences in decimetres. Accumulate from zero for each line and look up `park.meta["names"][name_id]`. See [the packer](../../web/gpu/parks/pack.py) and [the terrain loader](../../web/gpu/runtime/land.js) for the two vector formats.
- `park.plots()` gives each vegetation sample site's coordinates, name, coverage mask and peaks as encoded. [Stands](../../web/gpu/parks/stands.py) documents their extraction. `python3 geography/regions/survey.py` decodes every intermediate and detail tile for all three parks.

This reads the base survey. To draw or drive the actual landscape, apply the runtime terrain and placement logic and the local high-detail inserts. In particular, use [the separate Skull Rock catalogue](../../web/gpu/bundles/JOTR-skull.json) and [its integration](../../web/gpu/runtime/formation.js). The same coordinate can have a road, ground, an overhang and a playable rock top. A DEM alone does not tell you which layer the wheels touch.

## Rebuild without silently changing maps

[The release builder](../../web/gpu/build/release.py) defaults to the versioned surveys. It invokes `pack.py --snapshot` in the build workspace after exporting the local scenes. This regenerates their edge data and Jumbo Rocks markers from the current sources. It checks the projected coordinates and grid specification before re-encoding. In the first comparison all six catalogues and 3,958 distinct pages matched the field build byte for byte.

For a deliberate new survey, keep the previous build available, unset `PARKBOUND_GPU_CACHE` and choose one of the two overrides described in [the build notes](../../web/gpu/README.md). Review the changed footprints and place names, visit the joins, check the driving surfaces and replace the reviewed catalogues and pages together. Record a new [fingerprint](../../web/gpu/asset-lock.json) only after reviewing the difference. A gameplay adjustment should have no side effect on unrelated parks.
