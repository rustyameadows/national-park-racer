# PARKBOUND · Mac completion plan

The target is a native, offline game on Apple silicon. Keep the current Metal renderer throughout. Compare the desktop rules and timing with the Linux game, and use the local WebGPU game for the newer world, split screen and controller features. The old Mac drive is the visual regression baseline for Skull Rock. A course postcard is a menu asset. Only a drive through that course counts as playable.

## What you can play in 0.5

The Mac branch includes the Linux terrain revision at [611e07dc](https://github.com/rustyameadows/national-park-racer/commit/611e07dc). The [park data plan](PARK_DATA.md) separates what the app ships, what the native readers can decode and what is playable in Metal. Its benchmark stops and coverage checks define the remaining regional work.

- **Free camera** works from a kart or on foot at every local trailhead. Press Tab or hold D-pad up. Aim, set a pin, save a clean postcard, return to the original spot or land on a checked surface. Try the cockpit, 19 alternate arrivals, 15 lookouts, five guide loops, travel undo and all 124 Jumbo Rocks campsite approaches.
- **Linux controls** carry across keyboard, mouse and controller driving, camera motion, pedal thresholds, reverse, manual steering, takeover and shortcuts. Keyboard-only split play also has a second set of keys. The speedometer stays in mph.

- **Race** has 12 drivers, 13 courses, the two Joshua Tree branches, three laps, three difficulty settings and three rule sets. Full race has seven items. Watch supports takeover. Time trial runs solo. Gauge speeds are in mph.
- **Split screen** puts two players and ten AI rivals on one shared clock. Each side has its own driver, controller, auto gas, camera, items and finish time. Two gamepads, a shared keyboard and mixed play are supported. Gold is P1, mint is P2. A dropped pad pauses the race. Confirm the device labels in the lobby and use the swap action if needed.
- **Explore** has five entries. Skull Rock and Jumbo Rocks share the expanded Joshua Tree terrain and a 2.75 km loop. Hidden Valley, Hall of Mosses and Cook’s Meadow carry 594 Lost & Found locations across three parks. Bring finds to the ranger station to fill requests, earn stamps and collect patches. Each park has a persistent journal and backup. Maps support pins, direction guidance, travel to approaches and changing parks.
- **Conditions** include day, golden hour and night. Fair, local weather, rain and snow are available in setup or pause. Local forecasts include mist, steam, leaf fall and blowing mineral particles. Damp ground, frost and grit affect handling.
- **Acting** uses the original performance tracks for all 12 racers. Wheel motion, steering, driver reactions and fur update on the GPU. In Model Studio, cycle through 24 gestures with Q / E and replay with Space. Six gestures include both recorded sides. The rest use the available performance. A finish camera shows each human driver before the results.

## What has been checked

A 420-frame orbit comparison matched the reference camera. Checks cover 1,280 combinations of stick and pedal inputs, 40 scenic intervals across 13 circuits and all 19 alternate arrivals on foot and in a kart. Flight tests cover five starts, taking off, pinning, safe landing, returning, photograph capture and held inputs across transitions. On all three original walks the Metal renderer switches between detail tiles and their coarser replacements using one distance decision per survey zone.

Two mutable Apple Game Controller profiles exercised opposite steering, pedals, drift, readiness, device reordering, disconnect and reconnect. A live Metal window exercised shared-keyboard acceleration, pause, resize, maps, weather and studio controls. Both finish orders passed in seeded races at 30 and 120 Hz. Metal replays cover the 13 courses, each local forecast, the five trailheads, separate split views and both players’ times. Isolated journals were reopened after pickups and deliveries in all three parks. Animation tests cover 288 driver and cue pairs.

## What comes next

1. **Keep pace with Linux exports.** Continue to publish the normal WebGPU catalogues, content-addressed pages, gameplay packs and lock on main. Compare each revision with the last tested Mac build. Review changes to terrain algorithms and runtime rules as well as changed bytes. Keep a working build available through every transition.
2. **Stream the three regions.** The offline native test now matches all 3,933 exported height grids and 19,665 sample queries against the production code. Move that data path into the game, then compare coordinate conversions with the production sampler. Add background loading and bounded caches. Keep the near ground, collision, map and lighting on the same revision. First cross a real sector boundary from Skull Rock toward the rest of Joshua Tree, then test Olympic and Yosemite. Check the 52 named starts, 22 regional guide records and 517 campsite anchors separately from the existing local destinations.
3. **Validate with two physical controllers.** Run paired Xbox, DualSense and Nintendo layouts, identical pads, vibration, USB and Bluetooth reconnects. Check simultaneous held inputs, swap, focus loss, sleep and keyboard fallback. Tune frame pacing on the heaviest two-player grids. The replay’s 60 fps encoding is independent of the display frame rate.
4. **Compare feel with Linux.** Replay matched steering, braking, drift, traction and item input traces. Compare order, lap clocks, recovery, reverse behavior, terrain audio, driver acting and lighting. Tune visibility in the heaviest weather. Test all weather and time combinations from both seats.
5. **Prepare wider release.** Check the offline archive and preference migration on another Mac, then review controller calibration, accessible controls, fullscreen, localization and audio output changes. Public distribution still needs Developer ID signing and notarization.

## Milestones and acceptance tests

| Milestone | What the player gets | How we decide it’s ready |
| --- | --- | --- |
| 1 · From launch to replay | The original art, a game desk, driver and course selection, trip settings, controls, pausing, map, results and restart. All essential paths work with a controller, mouse or keyboard. | Start with a clean profile. Pick a different driver and course. Pause, open controls, resume, finish, replay and choose a different course without touching a keyboard. Repeat after sleep, focus loss and disconnect. |
| 2 · The racing field | All 13 authored courses, 12 karts, three laps, Watch and takeover, difficulty and grid choice, timing, places, handling, drift and boost. Load tracks on demand and retain the original Explore detail. | Run a full grid to the flag at each park. Verify spline joins, wrong-way and finish logic, landing, overtake order, starting gaps, off-road recovery and AI at both grid starts. Compare player input recordings with the Linux build. |
| 3 · Racing depth | Driving only, Boosts only and Full race. Match model-specific tuning, jumps, shortcuts, drafting, clean passes, item pins, pickups, targeting, defense, scoring and tactile/audio cues. | Port the cases in tests/Passing.md and the web racing, drift, airtime, momentum and mystery suites. Replay at 30, 60 and 120 Hz and check finish order, lap times and item event traces. |
| 4 · Rendering and character parity | Track-specific light and ground detail, weather, night, precipitation and spray. Driver acting, steering, eye lines, 24 reactions and eight Model Studio inspection cameras. | Compare fixed-camera captures of each driver and park in motion and at rest. Inspect tires, contacts, silhouettes, underfur, eyes, signs and sky. Verify frame pacing under a full grid and with rapid camera changes. |
| 5 · The parks | Extend Skull Rock through Jumbo Rocks, stream Joshua Tree, Olympic and Yosemite, restore the 52 regional starts, maps, guide routes, camps, Lost & Found, walking, free camera, travel, journal and postcards. | Drive Hidden Valley to Skull Rock and back, then visit Mora Road and Wawona Tunnel. Cross tile seams at speed. Verify pins, return points, guided takeover, saves and recovery with missing content. |
| 6 · Two seats | Local 2P race with independent joining, driver choices, auto gas, device ownership, HUDs and cameras, one shared simulation and ten rivals. | Test two pads and keyboard plus pad. Unplug either mid-drift. Check both perspectives against one clock and one set of standings. Measure GPU time and memory on split view. |
| 7 · Mac release | Native fullscreen and windowed play, saved preferences, controller calibration and rumble, localization-ready labels, accessible controls, audio routing and an offline signed archive. | Validate Xbox, DualSense and Switch hardware, small displays, Retina, external monitors and audio changes. Run Metal validation, a long play session, a clean unpack on a second Mac and a save migration. Developer ID signing and notarization precede public distribution. |

## How the work fits together

- Keep one session owner on the main actor. Route keyboard, mouse and Game Controller events into the same actions. Require a fresh press after a transition and neutral pedals after a disconnect. Only the active session consumes driving actions.
- Keep simulation ticks independent of UI and render rate. Keep route data immutable. Compare deterministic recordings before moving stabilized rules into the shared C++ core for the other Apple targets.
- Decode pages and assemble scenes away from the display loop. Verify content hashes during staging. Keep GPU uploads limited to the current park and active roster. Budget separately for scenery, close driver, distant rivals, shadows and history.
- Use in-game captures for visual reviews. Record load time, memory high-water mark and frame-time percentiles with the device, resolution, driver, course and revision. Target 60 frames per second on the test Mac. Prefer a lower configurable render size to changes to the art.
- Each handoff includes an offline build, actual playable paths, known gaps and reproducible checks. Hardware-only results require a real device. See README.md for the current build’s scope.

## Next playtest

1. In Explore, use V or L3 to step out. Hold D-pad up or press Tab, fly over the valley, pin a safe spot and land. Undo the trip, then return to the kart. At Jumbo Rocks, select campsite 14, check the roadside arrival and walk over to its marker.
2. Start Split screen with two controllers, swap the seats and choose separate drivers. Enable auto gas on just one side and run a full race. Disconnect one pad during a drift and confirm that the other seat stays assigned.
3. Repeat with one controller and a keyboard. Try night rain and a snowy race, then confirm separate times when each driver wins. Check both sides for readable speed, items and camera clearance.
4. Explore each ranger trail, return a requested find and reopen the app to check stamps. Set a pin in Jumbo Rocks, follow the guide toward Skull Rock and verify the map and scenery as you drive.
5. Repeat at the minimum window size and fullscreen. Record hardware, resolution, park, settings and any missed input or frame stalls.
