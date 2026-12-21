# PARKBOUND on Apple platforms

**Port brief for the engineer or agent on the Mac.** Build a native game around one shared simulation and a Metal renderer. Start on Apple silicon. Make the first thing someone can judge a drive through a place they know.

> **First playable milestone**
>
> Maple starts at Skull Rock. Orbit the kart, steer into a gap between real boulders, charge a jump, land on a slab, drive out toward Jumbo Rocks, cross a streaming boundary, open the map, find yourself, then return to the same patch of sand. The hat, tire tread, rock silhouette, contact shadow and handling should all survive that sequence. A paused frame and a controller in the hand are equally important.

This is an engineering proposal. Paths under `apple/` describe the proposed work. The working references in this repository are the Godot simulation, the WebGPU game, the art and the field data. No native Apple target has passed device review yet.

[Original key art](../art/key-art/README.md) · [Art review](../art/README.md) · [Park data](../web/gpu/parks/sources.md) · [Current renderer](../web/gpu/README.md) · [Overtaking tests](../tests/Passing.md)

**Content to import directly** — [World and driver bundles](../web/gpu/bundles/README.md) · [468 part transforms](../web/gpu/rig.json) · [Contact and driving data](../web/gpu/support/README.md) · [Survey reader](../geography/regions/README.md) · [Export the playable surfaces, atlas and placements](../web/gpu/inspection.md)

Pin one Git commit for the whole import. Compare both fingerprints from `python3 web/gpu/assetio.py verify` with the source checkout before investigating a visual discrepancy. Use the same revision of `web/gpu/runtime/` for placements. Start with the detailed `JOTR-skull` layer over `JOTR-region` and keep `JOTR-kit`, `JOTR-stands` and `JOTR-walk` available. Keep its local metre origin `[10320, 46, 1800]` relative to Joshua Tree.

## The direction

The product is an intricately made miniature of a real park. Keep animal racers appealing and the world specific enough that a local can recognize the next bend before the sign appears. Match the best existing game frame first. Improve materials, light and performance on top of that baseline. Hold the footprint, camera and sun fixed when comparing renders.

**Build one game with four device presentations.** My recommendation is Swift for the platform layer and Metal orchestration, C++20 for simulation and spatial queries, Metal Shading Language for GPU work, and the existing Python and Godot tools for offline content production. This keeps the hot loop testable without a window and lets all four platforms use identical driving code. Preserve the existing game while the replacement earns its way in. A competing implementation needs a measured advantage on the same assets and drive.

| Keep | Translate once | Rebuild for Apple |
|---|---|---|
| Park geography, authored placements, sculpting code, rigs, palette, race tuning, sound sources, glyph art, test scenarios | Fixed steps and event order, surface queries, pose evaluation, terrain workers, page decode, shader math, driver actions | Metal resources and command submission, window and scene lifecycle, display pacing, controller discovery, touch, focus, audio graph, saves and installed content |

A direct desktop export of the root Godot project would miss the regional terrain and custom rendering work. A web wrapper would also leave Apple TV without the required view. Apple documents that [web views are unavailable on tvOS](https://developer.apple.com/design/human-interface-guidelines/web-views). Use the current builds as references and authoring tools. The target ships native code and data.

## Ownership in the proposed tree

| Place | Owns | Boundary |
|---|---|---|
| `apple/Parkbound/` | Shared Xcode app, SwiftUI, Metal view, lifecycle, accessibility and settings | Platform-specific code stays at the edges. Use a native Mac window, a shared iPhone/iPad scene and a focus-driven tvOS presentation. |
| `apple/Core/` | Deterministic race, Explore, camera, AI, items, triggers and animation state | No display, files, operating-system input or GPU handles. One clock per session. Two local seats still advance one race. |
| `apple/World/` | Catalogues, decoding, spatial bins, terrain pages, road and rock contacts | Publish immutable, versioned views to both Core and Renderer. No file or network waits inside a tick. |
| `apple/Renderer/` | Metal resources, command encoding, shaders, lighting, groom, instances, effects and final image | Consume a snapshot. Read each camera independently. Rendering cannot alter the simulation. |
| `apple/Platform/` | Controller and touch adapters, audio, local saves, asset storage, focus and interruptions | Publish time-stamped actions by seat. Consume events once per tick, even in split screen. |
| `apple/Tools/` and `apple/Tests/` | Content conversion, recording and replay, binary fixtures, frame and device checks | Keep the extraction recipe, schema, small representative inputs and tolerances in Git. Regenerate large deliverables. |

Use a narrow C-compatible boundary or [Swift and C++ interoperability](https://www.swift.org/documentation/cxx-interop/project-build-setup/) with explicit lifetimes. A session owns its arenas. Pass handles, counts and contiguous spans across the boundary once per tick or frame. Never retain a pointer into a temporary Swift array, allocate Swift objects per triangle, or publish half of an updated scene. Check size, alignment and member offsets against the Metal structs in tests. Prefer padded vectors or explicit packed storage where the formats disagree.

## First change on the Mac

1. **Freeze one reference.** Record the source commit, park, weather, time of day, exact camera transform, frame size, driver, input sequence, seed and content digests. Capture a small test of a stationary wheel, an orbit, a launch, a landing and a transition into a neighbouring terrain cell. Include a rear view of [Maple](../art/studies/01-maple.png). Keep a tiny replay, the camera settings and source asset IDs in Git. Store diagnostic captures outside the repository.
2. **Prove the content bridge.** Build an offline converter for one real driver, one boulder and its support data, a patch of ground and the associated material inputs. Compare decoded values, bounds, axes and one wheel contact before debugging shading. Preserve the original mesh and paint. Give the car a meaningful size on the measured road.
3. **Render a real frame.** Draw Maple and the boulder together using [MTKView](https://developer.apple.com/documentation/metalkit/mtkview). Render a sun shadow, a close wheel shadow and a complete sky. Compare the same camera in neutral studio and afternoon light. Catch bad winding, color space, normals, silhouette or wrong scale here.
4. **Drive the slice.** Port the Explore rover, terrain interface, input and chase camera together. Remove replay control for play. Reuse the same evidence and actions in replay tests. Prove that a kart, shadow, camera boom and four wheel supports all agree at an overhang and a page edge.
5. **Check the architecture early.** Put the same slice on an iPhone, an iPad and an Apple TV as soon as it moves on Mac. Measure a real device before choosing minimum hardware, GPU features or an asset format that would rule one out. Use [Xcode's platform configuration](https://developer.apple.com/documentation/xcode/configuring-a-multiplatform-app-target) for shared code. Keep target-specific capabilities and signing outside shared simulation logic.

The first review should contain a short live drive, three matched comparisons, a failed-case list and measurements from each device actually tested. Keep art and handling changes in separate commits so a regression has a single cause.

## Port the real frame contract

Read [the frame writer](../web/overlay/web_scene.gd) beside [the reader](../web/gpu/runtime/index.js). Also read [the staged game changes](../web/gpu/game.patch), [web compatibility changes](../web/compatibility.patch) and [session](../web/overlay/session.gd). Important differences from desktop live in those files, especially the calls back into the regional world for movement.

- `submit()` and `Stage.draw()` are a paired reference. The leading 16 floats describe the mode and frame. The next 12 encode the camera. Twelve 16-float kart records bring this prefix to 220 floats. Studio and Explore pad unused records. Named part transforms and morph weights follow in **driver ID order**. Race slots are a separate ordering. Test a first driver other than Maple.
- A pose is three rows of four floats. Translation is at indices 3, 7 and 11. Preserve the basis scale. Convert explicitly for Metal's matrix layout. Test a rotated asymmetric object such as Scout's lamp and tripod. A frontal still can conceal a mirror error.
- The race tail includes 12 sets of 12 item values, four wheel-state values per racer and 40 possible pickup transforms per view. Additional seat data carries camera, visibility masks and pins. Explore adds the brake value and 17-float find records. Events, night and weather also travel outside the float array. Read [wheel reconstruction](../web/gpu/runtime/rolling.js).
- The browser's Base64 and JSON crossing can disappear. Replace it with typed immutable `FrameSnapshot`, `View`, `RiderPose`, `WheelSupport` and `EffectEvent` data. Keep a fixture reader until the native and reference poses agree. Reject wrong schema versions, truncated arrays and missing assets explicitly.

## Rebuild the renderer in visible increments

Start with [the actual pass order](../web/gpu/runtime/main.js), [frame bindings](../web/gpu/runtime/frame.wgsl) and [asset layouts](../web/gpu/runtime/assets.js). Give every Metal pass a label and inspect it with [Xcode GPU capture](https://developer.apple.com/documentation/xcode/capturing-a-metal-workload-in-xcode).

| Port in order | Evidence to compare |
|---|---|
| Mesh decode, instancing, material IDs, pose, projection and depth | Match silhouettes and transforms before lights. The current camera uses reversed depth, clear 0 and greater. Shadow maps clear to 1 and compare less. Preserve the different conventions. |
| Sun, sky, near contact and distant shadow | Match [light response](../web/gpu/runtime/shading.wgsl), [skylight](../web/gpu/runtime/skylight.js) and [terrain](../web/gpu/runtime/country.wgsl). Retain the warm granite, the cool blue distance and visible granular ground. Preserve the linear HDR intermediate and apply [output mapping](../web/gpu/runtime/post.wgsl) once. Establish SDR parity before experimenting with wide color. |
| Hero material and grooming | Keep [cast extraction](../web/gpu/build/cast.py), [root placement](../web/gpu/build/groom.py), [compute deformation](../web/gpu/runtime/groom.wgsl) and [strand shading](../web/gpu/runtime/coat.wgsl) together. Roots must follow deformed cheeks and fingers. Preserve the fitted muzzle, glints, whiskers, worn edges and tread from studio through race distance. |
| Terrain detail and effects | Port [stone shading](../web/gpu/runtime/boulders.wgsl), moving foliage, [wheel traces](../web/gpu/runtime/tracks.js), water, reflection, [particles](../web/gpu/runtime/particles.js) and [weather](../web/gpu/runtime/fx.wgsl). Stop, reverse, land and cross from wet rock to sand. Check where spray and dust start. |
| Second view | Share static buffers and simulation. Keep culling, viewport, per-camera effects, HUD and visibility masks distinct. Check both drivers looking at the same overtake. Drive the two cameras far apart to test memory. |

Reserve a bounded number of frames in flight. Upload into reusable buffers and retire a page only after its last GPU reader completes. Start with the existing pass boundaries. Then measure whether combining passes or transient attachments saves bandwidth on Apple GPUs. Watch texture residency, instance uploads, overdraw and frame-time spikes before reducing detail. Under load, reduce distant density, reflection frequency and internal resolution before compromising the driver's face, tires, landmark outline or controls.


## Make park data portable

For the four desert districts, take the [new reference exports](../web/gpu/inspection.md#the-desert-districts) from this exact checkout. The Utah survey uses EPSG 26912. The three California surveys each have their own origin in EPSG 26911. A desktop Godot terrain export omits these regions. Preserve the open start, finish and runoff in [the stage loader](../web/overlay/stage_route.gd). Never connect the last waypoint to the first on these races.

Treat the [release builder](../web/gpu/build/release.py), [world builder](../web/gpu/build/world.py) and [park packer](../web/gpu/parks/pack.py) as the first content compiler. The checked-in catalogues and pages are ready to import. Use the compiler when updating the shared content. A change of runtime does not justify resurveying the park, guessing coordinates or remodelling the course. Keep the same source of truth for the browser and Apple.

1. **Extract placement as well as shape.** The generated catalogues alone cannot reconstruct the world. For example, the assets used in a campsite come from [the nursery](../web/gpu/parks/nursery.py). Their arrangements, local carving, approach lanes and signs live in [the runtime](../web/gpu/runtime/), including [camp-map](../web/gpu/runtime/camp-map.js), [camp roads](../web/gpu/runtime/camp-roads.js) and [services](../web/gpu/runtime/camp-services.js). Use [the offline sampler](../web/gpu/build/world-sample.mjs) for the graded mesh, atlas, roster of instances and contact arrays. Extend the import with stable entity IDs, local bounds and material variants. Keep separate scene layers for the original walks, Skull Rock and regional placements. Keep view-dependent decisions and streaming as code. Compare the output of the existing JavaScript against the native implementation before retiring the bridge. Keep JavaScript out of the shipping native runtime.
2. **Decode the original pages first.** Start with `cast.json` and `textures.json`, then `JOTR.json` for a race, `JOTR-walk.json`, `JOTR-region.json`, `JOTR-stands.json`, `JOTR-skull.json` and `JOTR-kit.json` for the region and its more detailed areas. Each [buffer](../web/gpu/build/blocks.py) chunk is `[path, offsetBytes, rows, widthBytes, compressedBytes, sha256]`. Check packed length and full digest before decompressing gzip. Bound output to the declared range. The optional unsigned `steps[chunk]` bitmask marks byte planes to integrate with a modulo-256 running sum, restarting per plane and chunk. Transpose the planes back into rows at the destination offset. Match [unpack.js](../web/gpu/runtime/unpack.js) and [codec fixtures](../web/gpu/tests/codec.mjs) byte for byte. A common vertex is 32 bytes, with position at 0, signed normal at 12, color at 16, UV at 20 and two little-endian 16-bit IDs at 28. Other buffers have their own layouts.
3. **Preserve local space.** Keep geographic conversion in double precision. Carry the park's datum and origin with each catalogue. X is east, Z is south, Y is up. Apply game scale once at the agreed boundary. Compare a road, wheel contact and map pin at the same authored point. The [Skull Rock patch](../web/gpu/runtime/formation.js) has its own offset `(10320, 46, 1800)` inside Joshua Tree. Test its edges independently of its origin. Convert to GPU floats near the camera. Keep saved positions in stable park space.
4. **Stream visible and drivable terrain together.** Follow [region](../web/gpu/runtime/region.js), [queue](../web/gpu/runtime/build-queue.js), [terrain assembly](../web/gpu/runtime/land.js) and [stone contacts](../web/gpu/runtime/stone-contacts.js). Preserve the 64 m focus snap and the 2,048 m detail and 8,192 m broad coverage grids where used. Prioritize the next drivable area, then scenery. Terrain height, obstacle sides and reachable tops answer different questions. The highest rock above a tunnel is a bad floor for a kart underneath. Test the top, underside, side and landing.
5. **Fail safely.** Tag jobs by park, content version and generation. Discard stale completions after a map jump. Keep the current valid patch until its replacement, wheel support, camera collision and destination marker are ready. If a destination is unavailable, keep the player at a safe place and allow retry. Test a failed read, corrupt page, interrupted install, fast reverse and cancellation between parks.

Put a complete short drive in the app's base content. Make additional parks independently versioned, installable and recoverable. First prove it from local files. Then evaluate [Background Assets](https://developer.apple.com/documentation/backgroundassets) against the supported OS versions and delivery channel. Keep replaceable pages separate from user settings, progress and saves. Expect a [cache](https://developer.apple.com/documentation/foundation/url/cachesdirectory) to disappear. Explicitly test a fresh install, eviction and an offline revisit on Apple TV. Never promise a saved park until its required pages are verified.

## Preserve how it feels to drive

**Race.** Reproduce [advance](../race.gd) at **60 fixed steps per second**. Preserve the countdown, opening bank, queued boost, item tick, both seat intents, all twelve drives, contact resolution, edge recovery, nose crossings, standings and pickup collection in their original order. Resolve all crossings before awarding either seat a result. Preserve unwrapped race distance and the random stream. Carry [AI decisions](../pilots.gd) and [rounded contact hulls](../collisions.gd) together. The current half-width, half-length and radius are 0.825, 1.19 and 0.625 in simulation units. A centered impact must still matter. A faster kart with a clean offset must be able to pass. Preserve differences among Friendly, Rally and Expert, gear recovery, banked refills, drift tiers and the trailing driver's item odds.

**Explore.** Port [the rover](../explore/rover.gd) at **120 fixed steps per second**. It bounds a frame's contribution to 0.125 s and retains a residual. Latch a tap across substeps and consume a press once. Keep [airtime](../explore/airtime.gd), [recovery](../explore/return_path.gd), [lost and found](../explore/lost_found.gd), [the trail](../web/gpu/runtime/journey.js) and [map](../web/gpu/runtime/atlas.js) intact. Freeze gameplay while navigating the map. Restore the camera and prevent the selection button from accidentally accelerating the kart.

**Pose and sound.** Tie [performance](../racer_acting.gd) to accepted events, including a pass, jump, trick, landing and recovery. Interpolate the visual pose between ticks. Preserve driver-specific timing. Use the existing [sounds](../sounds/), [score source](../score.py) and [music logic](../music.gd). Send one stream of events to a native [audio engine](https://developer.apple.com/documentation/avfaudio/avaudioengine). A second camera must not double the music, an impact or a countdown. Handle [audio interruptions](https://developer.apple.com/documentation/avfaudio/handling-audio-interruptions) and reactivation without replaying stale events.

### One action map across devices

Use [Game Controller discovery](https://developer.apple.com/documentation/gamecontroller/discovering-game-controllers). Enumerate devices at activation and listen for arrivals and removals. Assign by join order, preserve seat identity through disconnect, pause safely and require an explicit rejoin when identity is ambiguous. Map the device's physical controls once and choose matching glyphs separately. Verify the **printed A goes forward on a Switch Pro** and Cross accelerates on PlayStation. Check a second controller of the same model and mixed brands. See [illustration and glyph sources](../web/controller-art.md), [button handling](../web/ui/gamepad.js) and [two-seat selection](../web/ui/duo.js).

| Action | Race | Explore |
|---|---|---|
| Left stick and right stick | Steer and orbit | Steer and orbit through 360° around the driver |
| Accelerator and brake | A and B on Nintendo | Same. Brake wins over boost throttle. |
| Both triggers, or Y on Nintendo | Spend a boost from the bank | Boost includes acceleration |
| Left and right shoulders | Use item on left, hop and drift on right | Either shoulder taps to hop, holds for up to 0.82 s to charge, releases to launch, taps again in the air for a pose |
| View and navigation | Preserve the race camera and local HUD | Keep the directional-pad shortcuts. In the map, expose pan, zoom, selection, centering and back. |

Read [motion](https://developer.apple.com/documentation/gamecontroller/gccontroller/motion) only when the controller supplies it. Account for [manual sensor activation](https://developer.apple.com/documentation/gamecontroller/gcmotion/sensorsrequiremanualactivation). Keep flick optional. Port the [gesture thresholds](../web/parkbound_flick.py) and cooldown as action logic, with no dependency on a Linux hub. An absent sensor never disables jumping. On backgrounding, clear held actions and accumulated time. Resume deliberately with neutral sticks.

## What each device must prove

| Device | First review on hardware |
|---|---|
| Mac | Resizable window, display-scale changes, mouse orbit, keyboard, one and two wireless pads. Run the whole first drive and a shared race. Profile both views. |
| iPhone | Landscape two-thumb driving. Steer, accelerate, boost, charge and turn the camera without losing a held touch. Check safe areas, interruptions, thermal behavior and readability on the smallest target. |
| iPad | Test several aspect ratios, live resizing, touch, keyboard and controller transitions. The map should use the available space without shrinking controls. Rebuild projection and render targets on size changes. |
| Apple TV | Design for the couch. Follow [focus and selection](https://developer.apple.com/design/human-interface-guidelines/focus-and-selection/). Reach every menu, settings panel and back action by remote. Make the driving controller requirement clear. Test joining, map zoom and reconnection without a pointer. Test two players on a television. |

### Review gates for the next commits

1. **Clean import and first frame.** Compare byte counts, indices, bounding boxes, normals, material IDs, morphs and one wheel trace against a fixed revision. Record colour-space and camera assumptions.
2. **One playable route.** Complete the Maple drive above. Reproduce [air](../tests/explore_air.gd), [free roam](../tests/free_roam.gd), [terrain](../web/gpu/tests/terrain.mjs) and [map navigation](../web/gpu/tests/camp-pad.cjs) cases. Compare 30, 60 and 120 Hz presentation using the same timed inputs. Report the first divergent tick, pose, surface ID and event.
3. **Race and split.** Start from twelfth at Rally and Expert. Include a clean pass, glancing contact, pileup and last-corner finish. Run equivalents of [passing](../tests/passing.gd), [momentum](../tests/momentum.gd), [mystery items](../tests/mystery.gd) and [two-seat courses](../tests/split_courses.gd). Require matching item ownership, crossing order and recoveries. Record position and timing error per run.
4. **Full content.** Review [all twelve driver and kart pairs](../art/README.md) at face, tire and chase distance. Check the [gate](../art/key-art/finish-gate.png) and [felt bunting](../art/key-art/bunting.png) under moving light. Drive all thirteen circuits and the three open stages. Exercise all seven maps in Explore, including Guided visit, weather, map travel and return from a failed download.
5. **Sustained performance.** Start with a proposed 60 Hz target, 16.67 ms per presented frame. On each actual device report resolution, p50/p95/p99 frame times, CPU simulation and GPU times, peak resident memory, page latency and thermal behavior after at least 15 minutes. Measure cold and warm passages across the same boundary. Use [Metal performance tools](https://developer.apple.com/documentation/xcode/analyzing-the-performance-of-your-metal-app). Label untested hardware and any quality concessions. Set the shipping device floor from these results.

Use this sequence as a review plan. Bring the first drive to review while the rest of the port is still small enough to change.
