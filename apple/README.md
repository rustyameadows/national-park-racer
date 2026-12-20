# PARKBOUND for Mac

Choose **Race → Start race** to drive three laps in Joshua Tree. Choose **Course** for all 13 parks, **Driver** for all 12 racers, or **Mode** for Watch and Time trial. **Split screen** starts a local race with two human players and ten rivals. **Explore** opens five trailheads. The app runs offline. Both race and Explore gauges read miles per hour.

## Two players on one Mac

Choose **Split screen → Choose players**. Set the course, rivals, grid, rules, light and forecast before choosing players. The gold player drives on the left and the mint player drives on the right. Connect one or two extended controllers by Bluetooth or USB. The two cards show the assigned devices. Use Y, Triangle, the displayed top button or Tab to swap controllers. Each player chooses a different driver with left and right, then presses the displayed confirm button. When both are ready, press confirm or Menu to start.

| Action | Left player | Right player |
| --- | --- | --- |
| Choose a driver | A and D | Left and right arrows |
| Ready up | Space | Return |
| Drive and brake | WASD | Arrow keys |
| Drift | Space | Comma |
| Boost | Shift | Period |
| Item | E | Slash |
| Cycle view and look back | Z and X | J and L |
| Toggle auto gas | T | I |

You can also share a keyboard or combine either keyboard layout with a controller. Each player's auto gas is separate. Use the left face button on the player card or press the left stick while racing. Either controller can pause or show the shared course map. Both players get their own camera, place, laps, speed, boost and items. The first finisher keeps their time and position. Results appear after both finish. If a controller drops, reconnect it to the open seat or resume with the indicated keyboard layout. The remaining controller stays with its player.

## Explore and Lost & Found

Skull Rock and Jumbo Rocks are two entries into the same drive area, with a 2.75 km guide loop. The three trailheads marked with a backpack offer Lost & Found. Visit Hidden Valley in Joshua Tree, Hall of Mosses in Olympic or Cook’s Meadow in Yosemite. Drive through a gold ring to collect an item. A teal ring marks a requested item that earns a bonus stamp. Drive to the ranger window to return the contents of your bag. Stations keep separate local journals, patch collections, records and shelves.

Open the map with **M** or the controller’s view button. Use **Q / E** or the shoulders to switch between Map, Journal and Parks. Select a find or the station to follow the direction arrow. Use **X** or the left face button on a highlighted find to travel to its approach, then drive the last few metres yourself. Click the map to set a free pin. Follow the trail for directions along a loop. You steer throughout.

## Weather, time and driver motion

Use the race setup, Explore picker or pause menu. **N** cycles Day, Golden hour and Night. **F** cycles Fair, Local, Rain and Snow. Local follows the park, including leaf fall, steam, fog, sun showers, sand and gypsum drift. Conditions change lighting and visibility. Water, powder and grit affect traction. The forecasts are selectable game presets and do not use live weather data.

Open **Driver**, highlight a racer and press **Z** or the top face button. In Model Studio, **Space** or the top face button cycles all 24 performance cues and the automatic preview. Use the arrows to change the camera angle.

## The controller path

Connect an extended gamepad via Bluetooth or USB, then open **Controls → Test controller**. The tester reads the actual device, sticks, triggers and buttons. Press Menu to leave the test or Escape on the keyboard. Open Settings if the face buttons are reversed, the camera needs inverting or a resting stick drifts.

| Action | Keyboard and mouse | Standard controller |
| --- | --- | --- |
| Move around menus | Arrows or WASD, click a choice | D-pad or left stick |
| Select, go back | Enter, Escape | A, B |
| Change a setup value | Left and right or click the arrows | Left and right |
| Start a prepared race | Choose Start race | Choose Start race or press Menu |
| Accelerate, brake | W, S | A, B |
| Steer | A and D | Left stick or D-pad |
| Hop, then drift in Race | Hold Space while steering | Hold RB while steering |
| Charge and release a jump in Explore | Space | Either shoulder |
| Use an item in Full race | E | LB |
| Boost | Shift | Either trigger or Y |
| Orbit, center, look back | Drag, R, hold X | Right stick, R3, hold X |
| Cycle chase distance | Z | D-pad up |
| Open and close map | M | View |
| Pause and resume | Escape or P | Menu |
| Take over in Watch | Enter | A |
| Restart | F2 or Pause → Restart | Pause → Restart or Y while paused |
| Inspect selected kart | Z in the driver picker | Y in the driver picker |
| Change inspection angle | Left or right, drag, scroll to zoom | Left or right, right stick |
| Leave session | B when paused or finished | Choose Return to desk |

PlayStation and Nintendo layouts use device-specific prompts. Where the OS reports a generic pad, the standard layout and manual swap are available. Losing focus or unplugging the active pad pauses driving. Release the controls before resuming. Rumble is optional on supported hardware.

From the desk, **C** opens the course atlas, **E** opens the trailheads, **P** shows the item guide and **F1** opens Controls. On the road **H** hides the HUD, **K** mutes audio and **T** toggles auto gas for races. In Explore, hold brake at rest to reverse. Use **F2** to reset to the selected trailhead.

## Races and records

- Full race includes the four-lane mystery pins, seven items, drafting, drift charge and boosts. See **Controls → Item guide**. Boosts only removes the pickups. Driving only keeps drafting and slides without the boost bank.
- Pick Friendly, Rally or Expert and a 5th or 12th place start. Watch uses the same field as Race. Taking control keeps current progress. Time trial uses a solo field and boosts.
- The HUD shows place, laps, map, timer, gear, speed, drafting, held item and remaining effect time. Results offer a replay, another setup or a return to the desk.
- Preferences and the best lap per course are local to this Mac user. A lap record is saved after completing a player-started race or time trial. Both seats are eligible after a split race. An observed race or Watch takeover cannot overwrite it.

## Build and run

Open `apple/Parkbound.xcodeproj`, select **Parkbound** and **My Mac**, and run. Use Release for timing. The checked-in project targets macOS 15 or later and has been tested on Apple silicon. It uses the project's Xcode configuration and local signing. No developer account, browser, game server or asset bake is required.

From the repository root, the same build is available in Terminal.

```sh
apple/Tools/setup.sh
apple/Tools/build.sh
open apple/.build/DerivedData/Build/Products/Release/Parkbound.app
```

The setup script uses the full Xcode app in /Applications by default. Set DEVELOPER_DIR for an alternate installation. It checks Swift and downloads the matching Metal Toolchain from Apple if necessary. The build uses the Python 3 supplied with Xcode to stage verified pages. Run `apple/Tools/build.sh --generate` with XcodeGen 2.46 or later after changing project.yml or adding source files.

## Verify

From the repository root, use the following commands.

```sh
apple/Tools/test.sh
apple/Tools/test.sh --metal
game=apple/.build/DerivedData/Build/Products/Release/Parkbound.app/Contents/MacOS/Parkbound
"$game" --menu-smoke /tmp/ParkboundMenus
"$game" --race-smoke /tmp/ParkboundRaces --all-courses
"$game" --race-smoke /tmp/ParkboundProfile --retina --profile
"$game" --race-movie /tmp/ParkboundReplay
"$game" --split-smoke /tmp/ParkboundSplit --film
"$game" --visit-smoke /tmp/ParkboundVisits
"$game" --race-smoke /tmp/ParkboundWeather --all-courses --local-forecast
"$game" --window-smoke
"$game" --smoke /tmp/SkullRock --road
```

The base suite tests C++ Explore, byte-level content decoding, contact, all cast rigs, sampled controller input, all 13 course surfaces, deterministic racing, shortcuts, item collection, use, respawn and effect geometry. The Metal suite builds the app and checks Explore, native menu navigation, and all 13 races. Run the app with MTL_DEBUG_LAYER=1 for Metal API validation.

The window check briefly opens and drives a test window, which must have focus. The menu check uses two mutable Game Controller snapshots and separate unsaved trip settings. It renders real SwiftUI screens, including results from a simulated three-lap session. It cannot test Bluetooth, device labels on physical hardware or vibration. The race movie is an offline 60 Hz replay with the actual HUD and scripted takeover. Profiling measures completed Metal work, excluding display, audio and UI. The default race profile samples 120 moving frames each on Joshua Tree, Yosemite and Olympic.

## Architecture and remaining work

- The loader verifies catalogue pages and stages the original closed course traces, the two Joshua Tree branches, race scenery, cast, art and sounds. The app loads one course at a time. PARKBOUND_GPU can point at an alternate matching bundle for development.
- RaceSession runs at 60 Hz in Swift with its own input queue, assisted lane model, AI and contact rules. The C++ Explore core runs at 120 Hz. Neither relies on display cadence. Matching final standings between different compiler builds is unverified.
- The race renderer preserves packed instances, material tags and lighting. Human players use full rigs and grooms. AI rivals use reduced geometry. Two cameras share the scene and driver poses. Each retains its own temporal history. Metal draws the world, close shadows, contact shading, materials, item effects, temporal antialiasing and tone mapping. The Skull Rock renderer retains wheel impressions, airborne sand and the original lighting setup.
- The default balanced mode limits width to 1600 in races and 2048 in Explore. High detail allows 2304 and 2880 respectively if the display supports them. Performance allows 1280 and 1440. Split screen caps total width at 1120, 1440 or 1920. SwiftUI uses the window’s backing resolution.
- All 12 drivers use live wheel, body, hand, head and facial animation and a library of original performance tracks. Regenerate offline data with Godot 4.5.1 using apple/Tools/setup.sh --with-godot, apple/Geometry/regenerate-cast.sh and apple/Geometry/regenerate-acting.sh. The game runs natively without Godot.
- Remaining work includes wider regional streaming, walking, automated tours, postcard tools, race handling comparisons, hardware controller checks and distribution signing. See [the completion plan](ROADMAP.md) and [the original Apple brief](../docs/apple-rebuild.md).
