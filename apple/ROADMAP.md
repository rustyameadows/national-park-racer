# PARKBOUND · Mac completion plan

The target is a native, offline game on Apple silicon. Keep the current Metal renderer throughout. Compare the desktop rules and timing with the Linux game, and use the local WebGPU game for the newer world, split screen and controller features. The old Mac drive is the visual regression baseline for Skull Rock. A course postcard is a menu asset. Only a drive through that course counts as playable.

## What you can play in 0.3

The native build now opens at the game desk. All 12 drivers can race all 13 courses, including the two Joshua Tree branches. Race has 11 AI opponents, three laps, three difficulties and three rule sets. All seven items have pickup, AI and use logic. Watch allows a live takeover. Time trial runs solo. The local Skull Rock drive and eight Model Studio angles use the same selected driver.

The controller path includes the desk, setup, map, pause, options, live input test, item guide, results and replay. Keyboard and mouse remain available. One extended controller is supported. Xbox, PlayStation and Nintendo layouts still require hands-on verification. The software checks use Apple’s mutable controller snapshot.

## What comes next

1. **Finish single-player feel.** Compare identical steering, brake, shoulder and trigger traces beside Linux. Run an entire race on physical pads. Tune the assisted steering, contact and suspension. Add reverse and edge recovery. Check frame pacing in a 12-kart pack before committing to a graphics preset.
2. **Make the world respond.** Restore night, weather and acting, including wet road response, tire spray, pilot gestures and the full Model Studio inspection controls. Freeze matched views at every park before tuning materials.
3. **Open the parks.** Verify the first streaming boundary north of Skull Rock, then complete one guided trip end to end. Reuse the tested path for Olympic and Yosemite. Expand the map, journal and on-foot systems alongside the routes.
4. **Ship local multiplayer and distribution.** Stabilize two device owners and one shared race clock before adding the second render view. Test independent joining and reconnection, then check the clean installed game on a second Mac.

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

## First follow-up tests with a player

1. From the desk select a racer other than Maple. Run a three-lap race. During the last lap, leave the app, reconnect a pad and resume. Verify the chosen kart, no stuck gas and exactly one finish.
2. Change grid and rivals. Watch the opening, take control and try a pass on the inside. Check the running order on the map and the post-race standings.
3. Return to Skull Rock with the same driver. Orbit, jump and land, find the trail on the map, and compare the fur and wheel shadows against the preceding Mac build.
4. Repeat at the smallest window size. Note any hard-to-read text, clipped controls, prompts that show the wrong button or steps that require a mouse.
