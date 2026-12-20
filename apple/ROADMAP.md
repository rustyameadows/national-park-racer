# PARKBOUND · Mac completion plan

The target is a native, offline game on Apple silicon. Keep the current Metal renderer throughout. Compare the desktop rules and timing with the Linux game, and use the local WebGPU game for the newer world, split screen and controller features. The old Mac drive is the visual regression baseline for Skull Rock. A course postcard is a menu asset. Only a drive through that course counts as playable.

## What you can play in 0.4

- **Race** has 12 drivers, 13 courses, the two Joshua Tree branches, three laps, three difficulty settings and three rule sets. Full race has seven items. Watch supports takeover. Time trial runs solo. Gauge speeds are in mph.
- **Split screen** puts two players and ten AI rivals on one shared clock. Each side has its own driver, controller, auto gas, camera, items and finish time. Two gamepads, a shared keyboard and mixed play are supported. Gold is P1, mint is P2. A dropped pad pauses the race. Confirm the device labels in the lobby and use the swap action if needed.
- **Explore** has five entries. Skull Rock and Jumbo Rocks share the expanded Joshua Tree terrain and a 2.75 km loop. Hidden Valley, Hall of Mosses and Cook’s Meadow carry 594 Lost & Found locations across three parks. Bring finds to the ranger station to fill requests, earn stamps and collect patches. Each park has a persistent journal and backup. Maps support pins, direction guidance, travel to approaches and changing parks.
- **Conditions** include day, golden hour and night. Fair, local weather, rain and snow are available in setup or pause. Local forecasts include mist, steam, leaf fall and blowing mineral particles. Damp ground, frost and grit affect handling.
- **Acting** uses the original performance tracks for all 12 racers. Wheel motion, steering, driver reactions and fur update on the GPU. Use Space or the top face button in Model Studio to inspect 24 gestures. A finish camera shows each human driver before the results.

## What has been checked

Two mutable Apple Game Controller profiles exercised opposite steering, pedals, drift, readiness, device reordering, disconnect and reconnect. A live Metal window exercised shared-keyboard acceleration, pause, resize, maps, weather and studio controls. Both finish orders passed in seeded races at 30 and 120 Hz. Metal replays cover the 13 courses, each local forecast, the five trailheads, separate split views and both players’ times. Isolated journals were reopened after pickups and deliveries in all three parks. Animation tests cover 288 driver and cue pairs.

## What comes next

1. **Validate with two physical controllers.** Run paired Xbox, DualSense and Nintendo layouts, identical pads, vibration, USB and Bluetooth reconnects. Check simultaneous held inputs, swap, focus loss, sleep and keyboard fallback. Tune frame pacing on the heaviest two-player grids. The replay’s 60 fps encoding is independent of the display frame rate.
2. **Expand exploration.** Stream the larger Joshua Tree, Olympic and Yosemite regions beyond the local surveys. Add remaining starts, walking, camps, automated tours, the free camera and postcards. Test streaming seams, obstacle behavior, saved travel and guide continuity. The current trail guide leaves steering to the player.
3. **Compare feel with Linux.** Replay matched steering, braking, drift, traction and item input traces. Compare order, lap clocks, recovery, reverse behavior, terrain audio, driver acting and lighting. Tune visibility in the heaviest weather. Test all weather and time combinations from both seats.
4. **Prepare wider release.** Check the offline archive and preference migration on another Mac, then review controller calibration, accessible controls, fullscreen, localization and audio output changes. Public distribution still needs Developer ID signing and notarization.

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

1. Start Split screen with two controllers, swap the seats and choose separate drivers. Enable auto gas on just one side and run a full race. Disconnect one pad during a drift and confirm that the other seat stays assigned.
2. Repeat with one controller and a keyboard. Try night rain and a snowy race, then confirm separate times when each driver wins. Check both sides for readable speed, items and camera clearance.
3. Explore each ranger trail, return a requested find and reopen the app to check stamps. Set a pin in Jumbo Rocks, follow the guide toward Skull Rock and verify the map and scenery as you drive.
4. Repeat at the minimum window size and fullscreen. Record hardware, resolution, park, settings and any missed input or frame stalls.
