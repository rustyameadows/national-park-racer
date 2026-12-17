# PARKBOUND in a browser

The desktop project is the source for the web game. The builder copies it to a temporary directory, applies the WebGL 2 changes there, bakes the models and scenery and runs Godot's single-threaded Web export. The desktop export and import settings stay intact. Keep `.gdignore` here so Godot skips the browser tools.

## Build

Use a complete checkout, Godot 4.5.1 with its matching official Web export templates, GNU patch and Python 3.11+ with NumPy and Pillow. Tested with NumPy 2.4.6 and Pillow 12.3.0. From this directory run

```sh
GODOT=/path/to/godot python3 build.py
python3 -m http.server 8176 --bind 127.0.0.1 --directory dist
```

Open [the local game](http://localhost:8176/). To avoid overwriting a previous build, give the script a fresh directory such as `python3 build.py dist/test2` and serve that directory instead. The default game source is the parent directory. Set `PARKBOUND_ROOT` to build from another checkout.

Deploy only the generated files at the root of an HTTPS origin. Keep the paths and bytes unchanged. The launcher verifies SHA-256 and unpacks the precompressed engine and data itself. Serve the `.bin` files as binary data and avoid an HTML fallback for missing assets. Serve `sw.js` and launcher files with revalidation. Fingerprinted data can be cached for longer. A fresh browser needs network access. Saving a park relies on available browser storage and a service worker.

## Where to make changes

- `compatibility.patch` modifies existing desktop scripts and shaders. GNU patch will fail if changed lines no longer fit. Reconcile the affected hunks with the updated desktop sources before shipping.
- `overlay/` holds complete replacements or new files for web export, menus, player input, terrain streaming and driver rendering. The physics and race logic still come from the game.
- `cars/dump.gd` and `cars/bake.py` capture each desktop driver at opponent detail and simplify it into articulated body, driver, head, left and right wheel groups plus a rigid distant model.
- `terrainpack.py` preserves ground and contact data for the three Explore maps and separates surface detail into 16 sectors per park. Race geometry uses a smaller fixed mesh. `repack.py` processes texture, lighting and horizon files.
- `art.py` builds menu art from the game's postcards and driver portraits. The builder includes the geography references, Godot notices and Lato license from the checkout.
- `ui/` contains the editable launcher, touch controls and runtime loader. `bundle.py` creates the content-addressed packs and integrates the engine loader. Recheck its hook when changing Godot versions. `worker.js` and `swbuild.py` handle the offline shell. `build.py` verifies the generated manifest and all 12 driver files.

## Smoke tests

Use a local Node installation with `playwright-core` and its Chromium browser. Set `CHROMIUM` to a custom executable if needed. With the local server running, run each of these from this directory. The tests write screenshots under `qa/`.

```sh
node smoke.cjs JOTR/drive OLYM/drive YOSE/drive JOTR/guided OLYM/guided YOSE/guided
node smoke.cjs JOTR OLYM YOSE BRCA ROMO WHSA GRSM YELL ACAD REDW MORA LAVO SUCR
node smoke.cjs touch
node smoke.cjs offline
```

Set `URL` to a deployed game origin with a trailing slash to run the same checks there. Test a physical mobile browser separately. Chromium touch emulation cannot confirm device performance or audio behavior.
