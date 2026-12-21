# PARKBOUND in the browser

The source build uses PARKBOUND’s [WebGPU renderer](gpu/README.md) for all 16 races, single and split screen, Explore, guided drives and Model Studio. Godot 4.5.1 Web runs the simulation, navigation, audio and HUD. WebGL 2 is the compatibility renderer for the original trail areas, races and studio. The [public game](https://play-parkbound.rameadows.chatgpt.site/) is an earlier release.

The launcher fetches the selected park and mode. The map streams surrounding terrain as you move. Entering a different park starts a fresh game instance.

## Playing the local build

- **Amboy Crater**, **Kelso Dunes** and **Death Valley** each offer one [point-to-point race](gpu/parks/mojave/README.md) plus a continuous Explore map. **Valley of the Gods** includes Moki Dugway in Explore. These four destinations need WebGPU.
- For a short drive, open Explore at **High Crest**, open the map and choose **Dunes Trailhead**. Start its guided drive and take over with the throttle at the end of the timber fence.

- Select **Hidden Valley** in Joshua Tree to open the starting point picker. Try **Hidden Valley to Skull Rock** for a continuous 14.7 km journey on Park Boulevard. Choose **Explore** for free driving or a guided option where available. **M** opens the park map, **T** there returns to the local trail guide, and **O** in the world saves a postcard. Try the [flagship routes](gpu/README.md#where-to-start). **All races** includes 12 national parks and Sunset Crater Volcano National Monument.
- Tap the radio in free roam, press **L** or hold **D-pad down** to see [Lost & Found](../geography/explore/lost-found.md). Drive through any glowing finds and return a whole bag at the ranger station. New finds replace the ones you leave behind. The browser saves a small per-park journal in local storage. Changing browser or origin starts a separate collection. A browser that blocks storage still allows play for the current visit.
- Open the driver selector to choose a racer or enter **Model Studio**. Keys 1 through 8 show the whole kart, face, tire, cockpit, nose, badge, eyes and tread. V rotates the camera. Q and E cycle performances. Space replays one. H hides the interface.
- The [driving controls](../README.md#driving-in-race-and-explore) use A for gas, B to brake or reverse, and the left stick to steer. In Explore, tap either shoulder, Space or the touch Jump button to [hop](../README.md#hops-and-drops-in-free-drive). Hold and release for a higher jump. Tap again in midair for a trick. Hold D-pad up for the free camera. ZL, ZR and Y boost in both driving modes. Xbox uses LT and RT. PlayStation uses L2 and R2, Cross for gas, Circle for brake and Triangle for face-button boost. Each tap spends one Race charge. Explore has unlimited boost. In Explore, holding boost also accelerates from rest. Brake to cancel. Race retains R / RB for drift and L / LB for items.
- Choose **Trip settings → Race format** for Full Race, Boosts Only or Driving Only. All three have five automatic gears and drafting. Direct links accept `?park=joshua-tree&race=full`, `?park=joshua-tree&race=boosts` and `?park=joshua-tree&race=driving`. A link selects a format without changing the saved preference. Explore is independent.
- Hold R / RB or Space into a bend and release at **DRIFT 1**, **2** or **3** for a kick in Full Race or Boosts Only. The kick works even with a full bank. Keep the gas down to build speed through fifth.
- Keep A or Auto gas down at speed on the road to refill in Full Race or Boosts Only. An empty meter earns one charge in 5.5 seconds after a burst. Another takes 8 seconds and the last takes 12. Release and pull the trigger again to use a saved charge.
- In Full Race, drive through a mystery pin to reveal your item. Each lane returns in 0.15 seconds. The draw favors defensive items up front and recovery tools further back. Press L / LB or E to use the item. You can carry a spare Sunburst with a full meter.
- In **Trip settings**, choose a fifth or twelfth place grid start and optional **Auto gas**. Auto gas can also be changed while paused. It leaves steering, braking, drifting and items under player control.
- Orbit the driver a full 360° and tilt with the right stick, a drag or the arrow keys. Your chosen angle stays with the driver through turns. Click the right stick (R3) or press R to return behind the kart. Hold X to glance behind. D-pad up or Z changes the view. D-pad down or G controls auto drive or the guide. View / − or M opens the map. Start / +, Esc or P opens the browser pause menu. In Explore, use V or click the left stick to get out. Tab or holding LB opens the free camera.
- Select **Connect controller** or open `?setup=controller` to pair a device. If your browser already sees a pad, its name opens the live tester. To see the picker even with a pad attached, use `?setup=controller&choose=1`.
- Full detail is the default at 720p to 1080p. High resolution renders at 1080p to 1440p. Both use the desktop geometry and materials. Performance is an explicit 540p option with reduced effects. The browser does not select it based on core count or touch input.
- From **Trip settings**, **Save park** keeps the selected park’s race, any Explore sectors and the common files on this device. Wait for the saved message before disconnecting. Storage can be evicted by the browser. Local storage holds preferences. The game has no player account, submission form or application analytics.

## Two players on one screen

1. Pick a destination with a race and select **2P race**. Use **All races** for the full list. The race uses the same weather, format, rivals and starting row as the solo race. The two players start fifth and sixth, or twelfth and eleventh on the back row.
2. Press the indicated join button on one controller, then the other. On a Switch or Xbox controller, use **A**. On PlayStation, use **Cross**. The first to join drives on the left in gold, the second on the right in mint. One player can choose **Use keyboard** on either side. Touch driving is for one player.
3. Choose a different racer on each side with the stick or D-pad. Press **+**, **Menu** or **Options** to start. Each player can turn on **Auto gas** separately. Both use the usual driving controls. The right stick orbits just that player's kart. Click it to center the camera. D-pad up changes height and down toggles Auto Drive.
4. Either player can pause. If a controller disconnects, press the join button again on the replacement controller, then resume. The other driver keeps their seat. Use **Leave park** to exit if both pads go away.
5. Both players race to the stage finish or complete three laps on a circuit. The first finisher moves out of traffic while the other continues. Compare places, times and your gap at the line. Circuits also show best laps. Press the join button again for a rematch.

Both cameras see the same 12 karts and the same pickups. Two Godot viewports share one world, simulation and soundtrack. Each camera has its own steering input, orbit, HUD, lights and view-facing effects. Device assignments stay in memory for the race and rematches, including when the two controllers have the same name. The browser remembers the selected drivers on this device. There is no online matchmaking. Explore, Guided visit and Model Studio keep their single-player controls.

## Controllers

Connect a USB data cable or pair a supported controller in the device’s Bluetooth settings. With the game tab focused, press and release a face button. The page uses the browser’s Gamepad API. It has no Bluetooth scanner or device permission dialog. Some browsers identify a wireless receiver by its emulated controller. Nintendo [supports Switch 2 Pro on Switch 2](https://en-americas-support.nintendo.com/app/answers/detail/a_id/68224/). A separate adapter or the local Linux Hub can supply a compatible gamepad.

In **Controls → Test controller**, press the two triggers separately. Move the right stick in a circle. It should move only the right marker. **Layout** changes the illustration and prompts. Select the drawing in the connection guide or the controller test to see the front, top and back. The enlarged test view shows physical presses, including the trigger on the opposite side when you look at the back. **Check A and B** can correct an adapter’s input order after explicit confirmation. **Customize buttons** previews a swap before applying it to the menus, Race and Explore. Restore defaults there to clear custom bindings, stick choices and calibration. Settings are local to the browser, origin and controller profile. They contain no hardware IDs. With storage blocked, changes last for the current visit.

**Layout and troubleshooting** offers alternate camera axes, manual rear-trigger setup for unmapped pads and the pairing guide. If the active pad disconnects, the game pauses. Release the wake-up button before confirming resume or choose keyboard and touch. The controller pictures and licensing notes are in [controller credits](controller-art.md).

## Build

See [building the renderer](gpu/README.md#building-the-renderer) for the full toolchain, map sources and optional caches. From the repository root, choose an output directory that is empty or absent.

```sh
GODOT=/path/to/godot python3 web/build.py web/dist
python3 -m http.server 8176 --bind 127.0.0.1 --directory web/dist
```

Open [localhost](http://127.0.0.1:8176/). Deploy only the contents of the generated directory to an HTTPS site. Keep the names and paths intact. Neither cross-origin isolation nor a separate asset server is required. A plain file URL cannot load the engine. The export reuses the original desktop art and world data. Do not modify the color-converted working copy by hand.

### Linux Game Controller Hub

For the local Hub on Linux, run `python3 web/play_local.py web/dist` and open [the loopback preview](http://127.0.0.1:8196/?park=joshua-tree). Tap a face button and open **Controls → Test controller**. ZL and ZR should light separately, with the camera dot still.

The Hub sends printed A, B, X and Y as slots 0, 1, 2 and 3. Standard browser Switch pads use B, A, Y and X. The web adapter normalizes this order once before Godot sees the input. The Hub uses axes 3 and 4 for the camera, 2 and 5 for ZL and ZR.

Chromium can leave both trigger axes at zero when the digital switches skip the midpoint. The launcher enables a local fallback for that specific virtual pad. During play and the controller check it reads the two trigger positions and sends their current state to the focused game over a same-origin stream. Closing the page, switching away or disconnecting the controller stops the stream. It saves no input history. Static web exports use the browser’s normal Gamepad API without this launcher.

**Optional motion jump in the Linux build.** Go to Controls → Test controller to turn motion on, hold still, then try a short upward flick. Test mode counts gestures without driving. In Explore a flick is one tap, including the trick when airborne. A held shoulder owns the charge. The browser remembers the switch per pad family, without storing device IDs or motion samples. Motion pauses on focus loss, disconnects, maps, tours and menus. Race does not subscribe.

The local launcher reads a paired controller through [SDL3 gamepad sensing](https://wiki.libsdl.org/SDL3/SDL_GamepadHasSensor) if available. It does not pair devices. An ambiguous set of pads of the same type is rejected. The Switch 2 Pro Hub can instead call `GameFlick.update(event.accel)` after `games.update` while game output is enabled and `close()` when disabled. Use the standalone `parkbound_flick.py` in this directory. It only sends three fixed status words to an opted-in listener under the same user's private runtime directory. The browser gets no raw readings. Test offline with `python3 -B -m unittest test_motion test_local` here and `node flick.cjs path/to/game` on a WebGPU machine. Regular web hosting and the native Godot project retain button controls.

The keepsakes on the park cards use the journal’s drawing code. If that artwork changes, rebuild its sheet from the repository root in a graphical Godot session, then run the normal web build.

```sh
godot --path . --script web/patch_sheet.gd -- "$PWD/web/ui/art/patches.png"
```

## WebGPU and compatibility

The [renderer guide](gpu/README.md) explains the live scene, the driver rigs, terrain paging, GPU recovery and checks. The production build prepares both renderers. The following steps cover the Godot export and the WebGL 2 compatibility pipeline.

1. `build.py` stages the desktop project in a temporary directory, adapts the shader color space with `pigments.py`, applies `compatibility.patch` and `gpu/game.patch` and copies `overlay/`. No desktop assets are rewritten. The same model builders, driver performances, full cast, simulation, tire probes, items, real routes and vegetation are used.
2. `terrainpack.py` keeps the survey grid for every course. Shared grid indices and spatial batches keep draw distances manageable. `meshcodec.py` stores each grid axis once, encodes elevation bits by row and groups like bytes. Surface normals and colors use the web pack’s quantized format. The original off-road contacts and half-metre path channels remain independent of rendering distance. Explore fetches finer surface shading in 16 spatial sectors. Ground geometry is available before sector shading arrives.
3. `check.cjs` runs the real `ui/survey.js` decoder over every geometry file. It verifies each decoded block against the encoder’s reference SHA-256, including tile coordinates, heights and packed surface attributes. `build.py` checks pack hashes, required files, compressed stream headers and ZIP integrity.
4. `bundle.py` connects the engine loader and splits files at 4 MiB. Each piece is content-addressed, validated after loading and cached locally. `run.js` limits concurrency and retries individual failed transfers. The service worker keeps the shell, uses network-first navigation and stamps interdependent scripts to avoid mixing versions on upgrade.
5. `linear.py` patches the embedded GLSL text in the pinned Web template so the sun and indirect light combine in linear space before display conversion. The builder verifies the expected source boundaries. The studio samples both shadow-casting lights from the same atlas and combines them before tone mapping. The two-split studio shader estimates caster distance so an object casts a sharper shadow where it touches the floor. It assumes the two shadowed directionals occupy the last two slots of the Godot 4.5.1 light buffer. The four-split outdoor light integrates 12 samples from the shadow map along each view ray in forest daylight. Recheck these adaptations whenever changing engine versions.
6. The shared camera resolves 4× MSAA into a texture before glow and speed effects. The WebGL passes add local occlusion and wet pavement reflections, which differ from the built-in Forward+ passes. Rain, spray and snow use coverage adjusted for display-space blending. The loader draws temporary samples of dust, wheel tracks, items and light combinations before the race clock starts. Explore renders three additional camera directions behind the loading screen, restoring the original transform before handoff. Disabled headlamps are removed from the active light list so movement cannot trigger unused shader variants. Fixed-step suspension and contact sampling are independent of how often the browser draws the character pose.

## Verification

Run the [WebGPU release checks](gpu/README.md#checking-a-build) first. They include off-trail streaming, device loss and the flagship routes. Tests for the original WebGL 2 path can request `?renderer=gl`. Hardware checks should set `PARKBOUND_TEST_GPU=1` when using a test with renderer assertions.

Use Node.js with `playwright-core` and Chromium. The optional Firefox pass uses the matching Playwright Firefox build. Set `CHROMIUM` to a custom executable if needed. From `web/`, with the server running, the following commands save reports and screenshots under `qa/`. Set `URL` to a hosted origin with its trailing slash for deployment checks.

```sh
export URL=http://127.0.0.1:8176/
node smoke.cjs JOTR/drive OLYM/guided YOSE
for park in JOTR OLYM YOSE; do L=offline-$park node smoke.cjs offline "$park"; done
node smoke.cjs touch
node screens.cjs
node pad.cjs
node input-order.cjs
node controller-setup.cjs
FF=1 node controller-setup.cjs
node controller-recovery.cjs
node controls.cjs race drive
node airtime.cjs
node racing.cjs nintendo hub standard
L=pair-hub node split.cjs full joshua-tree
L=pair-twins node split.cjs boosts olympic same
L=pair-driving node split.cjs driving bryce-canyon
node momentum.cjs driving boosts full
node drift.cjs
node mystery.cjs back front
python3 -B test_local.py
node hub.cjs dist
L=controls-hub node controls.cjs drive/hub race/hub
L=controls-detect node controls.cjs drive/detect
TAG=OLYM L=controls-switch node controls.cjs race/nintendo drive/nintendo
TAG=YOSE L=controls-linux node controls.cjs race/linux drive/linux
for park in JOTR OLYM YOSE; do TAG=$park L=camera-$park node camera.cjs; done
node stream.cjs
node roam.cjs JOTR OLYM YOSE
node lost-found.cjs
node lost-upgrade.cjs
node audit.cjs
node audit.cjs cast
node studio.cjs
W=1920 H=1080 QUALITY=high node bench.cjs JOTR JOTR/race/2/2 OLYM OLYM/race/8/1 YOSE YOSE/race
L=finish W=1920 H=1080 QUALITY=high FINISH=1 node bench.cjs JOTR/race/10
```

The Switch test in `racing.cjs` holds ZL during a refill, checks the rendered charge and pulls again to spend it. It repeats with ZR and Auto gas.

The drift test checks that Rally is the default, then uses Friendly and Boosts Only to isolate a left turn at Joshua Tree. It drives with an emulated Switch pad and reads the drift marks, kick and stored charge from rendered frames. The momentum test reads the rendered gear bars during launch. It checks settings, guide text, restart, touch controls and the 844 × 390 phone layout. The [race balance tests](../tests/Racing.md) drive the shared Godot simulation without rendering.

The input-order test needs only Node. It checks every picture choice against the raw button order, including the Linux Hub. The setup tests cover connection, pairing instructions, remapping, trigger calibration, blocked browser APIs, touch and offline drawings. The recovery test starts at the same Joshua Tree position for W, B and A, compares direction, then tests loss and reconnection in Explore and Race. Browser tests simulate controller input. Physical pairing remains a separate hardware check.

The controls test uses virtual gamepads with the real browser build. It compares rendered frames after orbiting, looking back, releasing X, recentering and pushing the left stick forward. The hub test starts with the two triggers at zero, tests both camera axes independently and checks that the view holds while steering. It also checks maps, pause, driving and reverse. This does not measure physical stick wear, feel or vibration.

The airtime test drives all three parks through the exported game using keyboard input and virtual Switch and standard gamepads. It tries to step out during a hop, then checks that walking and driving are available after landing.

The Lost & Found browser test uses a clean context per park. It drives to a first return, collects a mixed bag of six, reloads, turns everything in, then earns another patch without a restart. It checks requests, radio settings, shelf order, best delivery and the earned park-card art in local storage. The defaults are keyboard in Joshua Tree, a virtual controller in Olympic and emulated touch in Yosemite. Set `CONTROL=keyboard`, `CONTROL=touch` or `CONTROL=pad` to try one input across all three parks.

The upgrade test opens saved examples from the older Lost & Found, including an unfinished bag, a muted park and a replay with all patches. It checks that returns still work and the parks stay separate.

Each offline check saves one park in a fresh profile and disconnects from the network before Explore, the guided visit, a race and Model Studio. It requires zero requests for game data while offline.

The full visual sweep captures 180 driver angles and detail views, three studio screens, 42 Explore views and 65 race conditions. Use `node audit.cjs studio`, `node audit.cjs visits` or `node audit.cjs JOTR OLYM` for individual sets. The extra cast sweep selects every driver in the launcher, then captures their chase camera in all three Explore parks, their driver’s view in Joshua Tree and one starting grid per driver across the 12 national parks. Set `DRIVER_ID` to a number from 0 through 11 to check one driver. The starting-grid checks freeze at the first controllable frame. The stream test intercepts two transfers in its own browser and inserts one corrupted local cache entry. It verifies retry, hash validation, sector changes and a cached revisit. The free-roam test saves a postcard, compares it to the live view, travels using the field map and checks the sector cache. It tries a few other locations inside a map square if the first is wet, too steep or blocked. Photos and screenshots stay in the test directory.

The timing run samples browser frame intervals while driving and looking around. It reports load time separately. With `FINISH=1` it enables Auto Drive through the simulated controller, times an entire race without taking screenshots during play, waits for results, restarts the race and returns to the park menu. Set `LIMIT` in seconds for a slower course. The last command uses Scout at Joshua Tree. Check `data.links` in the report for WebGL programs linked during the timed run. Times are in milliseconds from the start of the measurement. The Joshua Tree test covers the shortcut wind, which previously compiled shaders on the first lap. GPU, driver, device temperature, display rate, memory pressure and network conditions affect the results. Automated controller and touch checks use emulated inputs. Verify physical devices separately.

The studio check switches through all 12 drivers in one session, triggers a different performance each time and returns to the park menu on a new driver. It records the time to confirm each selection separately from the frame rate during playback. With Playwright's Firefox installed, run `BROWSER=firefox HEADED=1 node studio.cjs` on a display with WebGL 2. The two browsers write to separate folders. Run timing checks one at a time, with the browser in the foreground. The race benchmark also checks the park name, driver and loaded artwork after exiting a full race.

### Comparing a release to desktop

For the full comparison, run the three browser captures below from `web/` at their default resolution, with an imported desktop project and a working GPU. The desktop run needs a display with room for a 1280 × 720 window. It uses Godot’s Forward+ renderer, a silent audio driver and the real scenes. Keep the window at its initial size. Allow about 2 GB for local reports and uncompressed sets of PNG files. The browser and desktop checks can take several minutes each.

```sh
export URL=https://play-parkbound.rameadows.chatgpt.site/
node audit.cjs
node audit.cjs cast
node roam.cjs JOTR OLYM YOSE
godot --path .. --rendering-method forward_plus --resolution 1280x720 --disable-vsync --audio-driver Dummy --script res://tests/browser_reference.gd
python3 compare.py
```

The browser writes separate reports in `qa/audit`, `qa/cast` and `qa/roam`. The desktop pass uses the successful field map clicks recorded by the browser and verifies the distance from the park origin. Its output goes to `qa/desktop`. To repeat part of that pass, append `-- overview`, `-- cast` or `-- field` to the Godot command. The above commands omit custom output variables so all four sets use the same directory.

The comparison checks 395 desktop and browser pairs, including 180 studio views, 60 playable driver views, 65 starting grids, 39 Explore and tour views and 51 field map views. It verifies that each of the 36 driver and park combinations in chase view matches that driver’s desktop silhouette more closely than any other. Look at the original PNGs listed in `qa/comparison.json` before judging a lighting change. The score compares 8 × 8 brightness patterns at a reduced size to help find discrepancies. A moving branch, rain, a different HUD hint or a small difference in camera bearing can change the score.
