# PARKBOUND · Mac completion plan

The target is a native, offline game on Apple silicon. Keep the current Metal renderer throughout. Compare the desktop rules and timing with the Linux game, and use the local WebGPU game for the newer world, split screen and controller features. The old Mac drive is the visual regression baseline for Skull Rock. A course postcard is a menu asset. Only a drive through that course counts as playable.

## Explore development plan

The [Explore notes](../docs/Parkbound-Explore.md) and [destination brief](../docs/Parkbound-Road-Trips-and-Destinations.md) describe proposals. Use [the assignment board](../docs/road-trips/README.md) to split location research, route layout, art, sound and verification. Scouting a stop does not commit a launch slot. Six Explore areas and eight cups are still a working target.

| Order | Deliverable | How to evaluate it |
| --- | --- | --- |
| 1 · In 0.7 | A quiet drive with landing gestures, bankable lines, 20 Joshua Tree discoveries, replay, free shots and quick retries. | Give someone the kart without instructions. Watch whether they find a jump, retry it, bank a line and look for another. Check the same approach at 30, 60 and 120 Hz. |
| 2 · In 0.7 | A camera album, map recall, six camera assignments in Joshua Tree, five visitor cases and a Freestyle passport. | Revisit a photo across scene origins. Take a second exposure in another light. Solve a case with the letter alone, then try the optional clues. Verify stamps, thumbnails and progress on restart. |
| 3 · Next playtest | Tune difficulty, controls and discoverability. Connect photos, case patches and driving records in a park-wide passport. | Measure unintended prompts on a calm drive and time from a missed jump to a retry with a gamepad. Check whether the passport suggests a next stop without spoiling its location. |
| 4 · Next systems | A roaming opponent, a short invitation race and a local personal ghost. | Ignoring a challenge leaves free roam unchanged. Acceptance starts a fair, reproducible race. Crossing the line keeps the player in the park. |
| 5 · Later | Camping, changing natural events, historical photo matches and opt-in shared routes. | Preserve an existing save, distinguish wildlife or subject checks from camera-only requests, and version recorded routes against terrain revisions. |

The country map currently presents the ten proposed trips and links available stops to standalone races or visits. Future cup progression needs four validated races, transitions, results and resume support per trip. Prioritize Mojave, keep both Utah routes in step with the Linux terrain work, study the South Rim reveal and evaluate Big Bend after dusk. No new playable world is part of this release.

## Reviewing the Mac build at 4K

Review the highest quality setting before handing off gameplay. Use the [4K sample and presentation checks](README.md#reviewing-picture-quality) for each rendering change. Inspect the native frame at 100% and play the encoded movie full screen. Check near detail, moving silhouettes, road edges and distant land. Include the dimensions and distinguish recorded playback from measured live performance. Use small diagnostic captures only for internal iteration.

The 0.8.1 M1 Pro test used a 3840 × 2160 Metal drawable presented in a window on the built-in display. Six-second sections of the crowded Watch starts measured 26.1 fps at Joshua Tree, 29.2 at Yosemite and 30.2 at Olympic. These are short samples. Recheck a full lap on an external 4K display. The next performance target is a consistent frame time without losing detail on the fur, plants and skyline.

In Utah the 4K shots took 21.3 ms of median GPU time for the Moki overlook, 26.6 ms for the Moki Dugway drive and 23.8 ms for Castle Butte. These exclude presentation and video encoding. Inspect gravel on switchbacks and the edges of authored ledges every time the regional mesh changes.

## Race motion checks for 0.7

The old race capture tests could pass with a sparkling background or a stuttering chase camera. [The new checks](README.md#checking-race-motion) measure subpixel instability, position interpolation and real display timing separately. Use these Apple M1 Pro readings as a comparison point. The percentages count pixels in the upper 45% of a 1440 × 900 frame whose brightness changed by more than 12 levels. The moving test compares the same instant in two runs with different sampling phases.

| Course | Parked, previous → 0.7 | Moving, previous → 0.7 | Balanced fps | Performance fps |
| --- | ---: | ---: | ---: | ---: |
| Joshua Tree | 3.32% → 0.79% | 5.09% → 1.26% | 50.9 | 57.4 |
| Yosemite | 7.36% → 1.17% | 7.22% → 1.15% | 59.7 | 60.0 |
| Olympic | 4.16% → 0.65% | 5.06% → 0.91% | 58.7 | 59.8 |

The fps columns are six-second Watch samples on the packaged build, after the countdown and one second of driving. Metal presented at 1440 × 898 in Balanced and 1120 × 699 in Performance. Joshua Tree had 39 intervals over 25 ms on Balanced and five on Performance. The next performance pass should profile the crowded opening turn and shadow refreshes. Repeat the test through a full lap and on a fixed-refresh external display. Inspect scenery that changes detail or enters the frame during a pan. Two identical runs can repeat the same visible pop.

## What you can play in 0.7

The Mac branch includes the Linux terrain revision at [611e07dc](https://github.com/rustyameadows/national-park-racer/commit/611e07dc). The [park data plan](PARK_DATA.md) separates what the app ships, what the native readers can decode and what is playable in Metal. Its benchmark stops and coverage checks define the remaining regional work.

- **Joshua Tree** now connects Hidden Valley, Skull Rock and Jumbo Rocks in one offline park. Start from any of the three trailheads and open the atlas for 25 named starts, 517 campsite approaches and 650 map lines. Nine regional drives join the existing Skull Rock guide. The atlas places the kart at a roadside approach, so the campsite marker can still be a short walk away.
- **Free camera** works from a kart or on foot. Press Tab or hold D-pad up. Fly across Joshua Tree, set a pin, save a clean postcard, return to the original spot or land on a checked surface. The camera waits for missing ground before flying farther or offering a landing.
- **Local visits** retain all five trailheads, the 2.75 km Skull Rock loop, 19 alternate arrivals on the three nature trails, 15 lookouts and travel undo. Hidden Valley, Hall of Mosses and Cook’s Meadow carry 594 Lost & Found locations. Bring finds to the ranger station to fill requests, earn stamps and collect patches. Each park has a persistent journal and backup. Olympic and Yosemite currently stop at their local surveys.
- **Linux controls** carry across keyboard, mouse and controller driving, camera motion, pedal thresholds, reverse, manual steering, takeover and shortcuts. Keyboard-only split play also has a second set of keys. The speedometer stays in mph.
- **Race** has 12 drivers, 13 courses, the two Joshua Tree branches, three laps, three difficulty settings and three rule sets. Full race has seven items. Watch supports takeover. Time trial runs solo. Gauge speeds are in mph.
- **Split screen** puts two players and ten AI rivals on one shared clock. Each side has its own driver, controller, auto gas, camera, items and finish time. Two gamepads, a shared keyboard and mixed play are supported. Gold is P1, mint is P2. A dropped pad pauses the race. Confirm the device labels in the lobby and use the swap action if needed.
- **Conditions** include day, golden hour and night. Fair, local weather, rain and snow are available in setup or pause. Local forecasts include mist, steam, leaf fall and blowing mineral particles. Damp ground, frost and grit affect handling.
- **Acting** uses the original performance tracks for all 12 racers. Wheel motion, steering, driver reactions and fur update on the GPU. In Model Studio, cycle through 24 gestures with Q / E and replay with Space. Six gestures include both recorded sides. The rest use the available performance. A finish camera shows each human driver before the results.

## What has been checked

### Joshua Tree

The [contact test](Tests/test-region-contacts.sh) runs against the built app’s terrain worker and compares it with the [source sampler](Tests/ContactReference.mjs). It uses both the park coordinates of the Hidden Valley scene and the local coordinates of the Skull Rock scene.

| Check | Result |
| --- | --- |
| Starts and ground contact | The kart and walker moved from all 25 starts in both coordinate systems. Probes at the starts and 11 additional locations produced 15,270 comparisons outside the original walk. Surface type and water checks passed. Elevation, support from below and above, and sideways collision response differed by at most 6.46 × 10⁻¹¹ m. |
| Hidden Valley to Skull Rock | The test sampled all 35,012 positions over 14,704.282 m, including 12,472.034 m between the two permanent surveys. It generated 185 patches at about 80 m intervals. All 920 overlap checks showed zero height change when the next patch took over. |
| Survey boundaries | The kart, walker and free camera crossed all three boundaries on the two guides that enter Skull Rock. The largest height difference across a boundary was 0.1313 mm. Flight paused at unavailable terrain, resumed after loading and restored the parked kart’s original ground on return. |
| Metal and live play | The [Metal test](Parkbound/RegionVerification.swift) visited all 25 starts from both scene origins. The [atlas test](Tests/test-atlas.sh) covered every campsite on foot and by kart, plus all nine regional guide endpoints. A live window check opened the atlas, flew 160 m with boost at West Entrance, returned to the parked kart and traveled to Jumbo Rocks, and switched between a moving guide and manual control without losing speed. |

The 14.7 km check follows terrain samples. A continuous round trip under player control still needs a timed run in the live game. Check visible seams, object placement and frame pacing during that run. The [coverage matrix](PARK_DATA.md#coverage-matrix) also tracks missing race detail and the six Olympic and Yosemite regional catalogues.

### Controls, races and local visits

A 420-frame orbit comparison matched the reference camera. Checks cover 1,280 combinations of stick and pedal inputs, 40 scenic intervals across 13 circuits and all 19 alternate arrivals on foot and in a kart. Flight tests cover five starts, taking off, pinning, safe landing, returning, photograph capture and held inputs across transitions. On all three original walks the Metal renderer switches between detail tiles and their coarser replacements using one distance decision per survey zone.

Two mutable Apple Game Controller profiles exercised opposite steering, pedals, drift, readiness, device reordering, disconnect and reconnect. A live Metal window exercised shared-keyboard acceleration, pause, resize, maps, weather and studio controls. Both finish orders passed in seeded races at 30 and 120 Hz. Metal replays cover the 13 courses, each local forecast, the five trailheads, separate split views and both players’ times. Isolated journals were reopened after pickups and deliveries in all three parks. Animation tests cover 288 driver and cue pairs.

## What comes next

1. **Keep pace with Linux exports.** Continue to publish the normal WebGPU catalogues, content-addressed pages, gameplay packs and lock on main. Compare each revision with the last tested Mac build. Review changes to terrain algorithms and runtime rules as well as changed bytes. Keep a working build available through every transition.
2. **Finish regional Explore.** Stress Joshua Tree’s streaming with fast flight, rapid travel, evictions and failed loads. Measure patch latency, peak memory and missed frames. Compare the Intersection Rock blend, Skull Rock edge, road paint, vegetation and campsite contacts against the source. Then bring Olympic and Yosemite into the game. The offline tests already match 3,933 source height grids and 19,665 queries across all three parks. Olympic adds 12 starts and five guides. Yosemite adds 15 starts and seven guides. Verify the full set of 52 starts and 22 guides in Metal, including shoreline and bridge contact, waterfalls and both levels of Wawona Tunnel.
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
| 5 · The parks | Keep Joshua Tree’s connected terrain and 517 campsite approaches playable while extending regional Explore to Olympic and Yosemite. Preserve the local walks, Lost & Found, journals and postcards in each park. | Drive Hidden Valley to Skull Rock and back. Repeat the [benchmark stops](PARK_DATA.md#benchmark-stops) at Mora Road, Wawona Tunnel and the other reference locations as each region arrives. Cross terrain boundaries at speed. Verify pins, return points, guided takeover, saves and recovery with missing content. |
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
4. Take the Hidden Valley to Skull Rock guide, take over at a survey boundary and drive back. Watch the road markings, tire contact, shadows and atlas position. Try a rapid change of destination during loading. Explore each ranger trail, return a requested find and reopen the app to check stamps.
5. Repeat at the minimum window size and fullscreen. Record hardware, resolution, park, settings and any missed input or frame stalls.
