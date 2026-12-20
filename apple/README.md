# PARKBOUND for Mac

This first playable build starts Maple on the Skull Rock trail in Joshua Tree. Drive to the granite, charge a jump, land on the slab, orbit the kart, and open the local trail map. The dashed circle marks the current 95 m radius around the Skull Rock data origin. All resources for this drive travel inside the app.

## Build and run

Open `apple/Parkbound.xcodeproj`, select **Parkbound** and **My Mac**, and run. Use Release for timing. The checked-in project targets macOS 15 or later and has been tested on Apple silicon. It uses the project's Xcode configuration and local signing. No developer account, browser, game server or asset bake is required.

From the repository root, the same build is available in Terminal.

```sh
apple/Tools/setup.sh
apple/Tools/build.sh
open apple/.build/DerivedData/Build/Products/Release/Parkbound.app
```

The setup script uses the full Xcode app in /Applications by default. Set DEVELOPER_DIR for an alternate installation. It checks Swift and downloads the matching Metal Toolchain from Apple if necessary. The build uses the Python 3 supplied with Xcode to stage verified pages. Run `apple/Tools/build.sh --generate` with XcodeGen 2.46 or later after changing project.yml or adding source files.

## Drive

| Input | Action |
| --- | --- |
| W A S D or arrows | Accelerate, steer and brake. Hold brake at rest to reverse. |
| Space | Tap to hop. Hold up to 0.82 s, then release for a charged jump. |
| Shift | Boost |
| Drag / scroll | Orbit / zoom. The camera returns behind Maple while moving. |
| M | Pause to view your position and path. M or Escape returns. |
| R | Return to the trailhead |
| Escape or Return | Pause or resume |
| H / F | Toggle hints / mute the mix |
| Command-Q | Quit |

One extended gamepad can also drive. Try the left stick to steer, right stick to orbit, south and east face buttons for gas and brake, either shoulder for jump, north face button or both triggers for boost, D-pad up for the map, and Menu for pause. Switch face buttons use a provisional product-category mapping. Physical controllers and audible output still need device checks. Losing focus or a controller pauses the drive. Let go of held controls before resuming.

Try the replay by hand. Press R, hold W and keep the steering straight. Start holding Space about 1.3 seconds into the run and release it at 2.2 seconds. For a longer route, start over, turn fully left under throttle for 0.9 seconds and straighten onto Park Boulevard.

## Verify

```sh
apple/Tools/test.sh
apple/Tools/test.sh --metal
apple/.build/DerivedData/Build/Products/Release/Parkbound.app/Contents/MacOS/Parkbound --smoke /tmp/ParkboundFrames --profile
```

The first command tests C++ driving, content integrity, byte-for-byte reference decoding, contact heights, rig layout, wheel movement and two deterministic terrain replays at 30, 60 and 120 Hz. The second also builds the release app and saves chase, orbit, portrait, trail, jump and landing PNGs in `apple/.build/Frames`. Parked views use eight live renderer frames. Moving captures read a single replay frame. Add `--road` to inspect the turn onto Park Boulevard. Add `--movie` to save a silent 60 fps H.264 replay of the orbit and both routes, without the HUD. The final command measures 220 sequential offscreen GPU frames at 1440 × 900. Add `--retina` for 2048 × 1280. The profile excludes display presentation, UI and audio. It cannot establish sustained frame rate.

## Content and implementation

- The asset reference is commit `36c2e74f`. Use `python3 web/gpu/assetio.py verify` with Python 3.11+ to verify the complete download against the repository lock. The native build needs only Maple in `cast.json`, stone, loom, nap and cedar in `textures.json`, the ridges block in `JOTR-region.json`, and `JOTR-skull.json` with their referenced `pages/` under `web/gpu/bundles/`. The build keeps original page bytes and catalogue-relative paths. To inspect a different extracted set, launch with PARKBOUND_GPU set to the absolute catalogue directory.
- The test fixture starts at east 10323.76 m, south 1783.71 m, heading 2.157 radians, in clear afternoon light. Swift keeps park coordinates in double precision. Render coordinates subtract (10320, 46, 1800) before conversion to float. The Metal passes use reversed camera depth and a linear RGBA16F scene. The sky and two-height baked indirect lighting come from the site, with the outer skyline drawn from the 128 m regional elevations. Static sun shadows use a cached cutout map. Maple casts an independent contact-hardening shadow.
- The surface shaders use the original mineral controls, mipmapped relief, part-local material coordinates and packed ambient visibility. Metal expands the original body and face guides, then draws the coat, transparent lenses, vehicle windows, tire impressions and airborne sand. The renderer reads the simulation snapshot. Replay resets clear its time-dependent state.
- The final passes add short-range occlusion, scattered sunlight, bloom, and a shallow focus effect when zoomed in at low speed. The eight-position temporal filter reprojects the kart and park independently and rejects disoccluded samples. Tone mapping precedes the display attachment’s single sRGB conversion.
- The C++20 core drives a 120 Hz accumulator with the live 100 ms input cap from explore/visit.gd. Terrain samples are in memory. The first collision model samples the centre and four wheels and slides along blocked axes. It does not implement the original full body sweep.
- Maple uses the original meshes and a body-relative pose at 1.85 seconds, after the introductory glance and before the blink. The wheels spin, steer and respond to support. The driver has a fixed expression. To regenerate the pose, run `apple/Tools/setup.sh --with-godot` followed by `apple/Geometry/regenerate.sh`. This downloads and verifies Godot 4.5.1 under the ignored .build directory. An existing 4.5.1 executable can be selected via GODOT.
- The resource loader keeps a bounded area resident. Regional streaming, the route to Jumbo Rocks, races, split screen, other drivers, animated facial expressions and other Apple targets remain outside this build. See the [Apple rebuild brief](../docs/apple-rebuild.md) for the remaining milestones.
