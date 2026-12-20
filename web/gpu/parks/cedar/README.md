# Build the Cedar Mesa survey

[Source register, interpretation and coordinate frame](../../../../geography/fieldwork/cedar-mesa/README.md)

**For the game and native ports, use the committed VOGS files.** Run `node web/gpu/tests/cedar.mjs web/gpu/bundles` from the repository root to test the ten guides, the contact patches, grade, skyline and 437 shared edges without a GPU. Set `PARKBOUND_GPU_CACHE` to the absolute path of web/gpu/bundles for a web release with the same geometry.

## Reconstructing the district

The following is for editors who need to change the geometry. Use a separate build directory with space for the elevation inputs, sparse aerials, close surfaces and mesh caches. Dependencies include Python 3.11 or later, NumPy, SciPy, Pillow, scikit-image, fast-simplification, system GDAL and PROJ and a C++17 compiler with OpenMP. The game itself has no live GIS connection.

```sh
repo="$(git rev-parse --show-toplevel)"
gpu="$repo/web/gpu"
src="$gpu/parks/cedar"
export PYTHONPATH="$gpu/parks:$gpu/build:$repo/geography/tour/terrain:$PYTHONPATH"
export PARKBOUND_ROOT="$repo"
mkdir -p "$build"
cd "$build" || exit
python3 "$src/measure.py" --acquire
python3 "$src/basin_pack.py"
python3 "$src/terraces.py"
python3 "$src/brush_data.py"
python3 "$src/outcrops.py"
python3 "$src/shelves.py"
python3 "$src/check_shelves.py"
python3 "$src/vista.py"
python3 "$src/talus.py"
python3 "$src/landscape.py"
python3 "$gpu/parks/stone_relief.py" field/VOGS/flake.png
g++ -O3 -std=c++17 -ffast-math -fopenmp "$src/clouds.cpp" -o clouds
./clouds 4608 field/VOGS/cumulus.bin
python3 "$src/country_kit.py"
node "$gpu/tests/cedar.mjs" renderer
```

Set `build` to an empty, absolute directory before running. The acquisition step uses the pinned SHA-256 and byte ranges. An upstream file change requires a reviewed update of the register. Run measure.py without the switch to use an existing cache.

## Changing a view

* **Roads** go through alignment.py. Preserve direction, decimetre quantization and the grade at each connection in basin_pack.py. Rebuild all dependent surfaces after changing a road.
* **Accuracy near the kart** comes from the 839 overlapping 1 m sheets. Each sheet has a 512 m core, 44 m skirt on every side and a last shared sample. Decode the signed 16-bit row deltas and divide by 14. Terrain outside this set has 8, 32 and 128 m levels. The physics and visible deck use the same grade.
* **Rocks** use outcrops.py for the twelve formations, shelves.py for the road cut and rim, vista.py for the far horizon and talus.py for clasts. Check both the near shell and the one seen at a distance. A tiny summit lost between samples changes the view even several kilometres away.
* **The kit** contains the dated road lettering, geometry, optical cloud weights and soil materials. Run country_kit.py last. The `--pack` option reuses an existing model library when only the terrain changed. The individual generator pages live in renderer/pages. Stage only the referenced pages using the [asset procedure](../../../../docs/assets.md) with a complete game directory.
* **Play** the ascent, summit and red valley after checking the source. The route regression accepts `TAG=VOGS` and `dugway`, `gods` or any other trip key from [mesa.js](../../runtime/mesa.js). It drives the shipping game and tests giving the guide back the wheel.
