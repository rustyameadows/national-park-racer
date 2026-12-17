# PARKBOUND in the browser

[Play on ChatGPT Sites](https://play-parkbound.rameadows.chatgpt.site/). The game uses Godot 4.5.1 Web with WebGL 2, a single-threaded WebAssembly runtime and the Compatibility renderer. The launcher fetches only the selected mode and park. A new park starts a fresh engine instance.

## Playing

- Choose **Explore** or **Guided visit** in Joshua Tree, Olympic or Yosemite. **All races** includes 12 national parks and Sunset Crater Volcano National Monument.
- Open the driver selector to choose a racer or enter **Model Studio**. Keys 1 through 8 show the whole kart, face, tire, cockpit, nose, badge, eyes and tread. V rotates the camera. Q and E cycle performances. Space replays one. H hides the interface.
- In Explore, drag or use the right stick to look around at rest or while driving. A parked view stays where you leave it. R or a click on the right stick recenters. Z or holding the right stick changes perspective. Use V or click the left stick to get out. Tab or holding X opens the free camera. M or Start opens the map. Press the controller’s View button for the browser menu.
- Full detail is the default at 720p to 1080p. High resolution renders at 1080p to 1440p. Both use the desktop geometry and materials. Performance is an explicit 540p option with reduced effects. The browser does not select it based on core count or touch input.
- From **Trip settings**, **Save park** keeps the selected park’s race, any Explore sectors and the common files on this device. Wait for the saved message before disconnecting. Storage can be evicted by the browser. Local storage holds preferences. The game has no player account, submission form or application analytics.

## Build

Use a Linux desktop checkout with Python 3, NumPy, Pillow, GNU patch, Node.js, Godot 4.5.1 stable and its matching official Web export templates. From the repository root, choose an output directory that is empty or absent.

```sh
GODOT=/path/to/godot python3 web/build.py web/dist
python3 -m http.server 8176 --bind 127.0.0.1 --directory web/dist
```

Open [localhost](http://127.0.0.1:8176/). Deploy only the contents of the generated directory to an HTTPS site. Keep the names and paths intact. Neither cross-origin isolation nor a separate asset server is required. A plain file URL cannot load the engine. The export reuses the original desktop art and world data. Do not modify the color-converted working copy by hand.

## How the port works

1. `build.py` stages the desktop project in a temporary directory, adapts the shader color space with `pigments.py`, applies `compatibility.patch` without fuzzy matching and copies `overlay/`. No desktop assets are rewritten. The same model builders, driver performances, full cast, simulation, tire probes, items, real routes and vegetation are used.
2. `terrainpack.py` keeps the survey grid for every course. Shared grid indices and spatial batches keep draw distances manageable. `meshcodec.py` stores each grid axis once, encodes elevation bits by row and groups like bytes. Surface normals and colors use the web pack’s quantized format. The original off-road contacts and half-metre path channels remain independent of rendering distance. Explore fetches finer surface shading in 16 spatial sectors. Ground geometry is available before sector shading arrives.
3. `check.cjs` runs the real `ui/survey.js` decoder over every geometry file. It verifies each decoded block against the encoder’s reference SHA-256, including tile coordinates, heights and packed surface attributes. `build.py` checks pack hashes, required files, compressed stream headers and ZIP integrity.
4. `bundle.py` connects the engine loader and splits files at 4 MiB. Each piece is content-addressed, validated after loading and cached locally. `run.js` limits concurrency and retries individual failed transfers. The service worker keeps the shell, uses network-first navigation and stamps interdependent scripts to avoid mixing versions on upgrade.
5. `linear.py` patches the embedded GLSL text in the pinned Web template so the sun and indirect light combine in linear space before display conversion. The builder verifies the expected source boundaries. The studio samples both shadow-casting lights from the same atlas and combines them before tone mapping. The two-split studio shader estimates caster distance so an object casts a sharper shadow where it touches the floor. It assumes the two shadowed directionals occupy the last two slots of the Godot 4.5.1 light buffer. The four-split outdoor light integrates 12 samples from the shadow map along each view ray in forest daylight. Recheck these adaptations whenever changing engine versions.
6. The shared camera resolves 4× MSAA into a texture before glow and speed effects. The WebGL passes add local occlusion and wet pavement reflections, which differ from the built-in Forward+ passes. Rain, spray and snow use coverage adjusted for display-space blending. The loader draws temporary samples of dust, wheel tracks, items and light combinations before the race clock starts. Explore renders three additional camera directions behind the loading screen, restoring the original transform before handoff. Disabled headlamps are removed from the active light list so movement cannot trigger unused shader variants. Fixed-step suspension and contact sampling are independent of how often the browser draws the character pose.

## Verification

Use Node.js with `playwright-core` and Chromium. Set `CHROMIUM` to a custom executable if needed. From `web/`, with the server running, the following commands save reports and screenshots under `qa/`. Set `URL` to a hosted origin with its trailing slash for deployment checks.

```sh
node smoke.cjs JOTR/drive OLYM/guided YOSE
node smoke.cjs offline
node smoke.cjs touch
node screens.cjs
node pad.cjs
node camera.cjs
node stream.cjs
node roam.cjs JOTR OLYM YOSE
node audit.cjs
node audit.cjs cast
W=1920 H=1080 QUALITY=high node bench.cjs JOTR JOTR/race/2/2 OLYM OLYM/race/8/1 YOSE YOSE/race
W=1920 H=1080 QUALITY=high FINISH=1 node bench.cjs JOTR/race/10
```

The full visual sweep captures 180 driver angles and detail views, three studio screens, 42 Explore views and 65 race conditions. Use `node audit.cjs studio`, `node audit.cjs visits` or `node audit.cjs JOTR OLYM` for individual sets. The extra cast sweep selects every driver in the launcher, then captures their chase camera in all three Explore parks, their driver’s view in Joshua Tree and one starting grid per driver across the 12 national parks. Set `DRIVER_ID` to a number from 0 through 11 to check one driver. The starting-grid checks freeze at the first controllable frame. The stream test intercepts two transfers in its own browser and inserts one corrupted local cache entry. It verifies retry, hash validation, sector changes and a cached revisit. The free-roam test saves a postcard, compares it to the live view, travels using the field map and checks the sector cache. It tries a few other locations inside a map square if the first is wet, too steep or blocked. Photos and screenshots stay in the test directory.

The timing run samples browser frame intervals while driving and looking around. It reports load time separately. With `FINISH=1` it enables Auto Drive through the simulated controller, times an entire race without taking screenshots during play, waits for results, restarts the race and returns to the park menu. Set `LIMIT` in seconds for a slower course. The last command uses Scout at Joshua Tree. GPU, driver, device temperature, display rate, memory pressure and network conditions affect the results. Automated controller and touch checks use emulated inputs. Verify physical devices separately.
