# PARKBOUND · National Park Racer

A single-player arcade racer with three-lap races and three free-roam Explore areas. Choose one of twelve animal drivers and race eleven computer-controlled rivals. The tour has twelve national parks and a bonus national monument. All courses, weather and drivers are available immediately. There is no network or split-screen mode.

## Play in your browser

[Play PARKBOUND on ChatGPT Sites](https://play-parkbound.rameadows.chatgpt.site/). Choose **Explore** for free roaming, **Guided visit** for a tour or **All races** for the 13 courses. The three Explore areas are [Joshua Tree](https://play-parkbound.rameadows.chatgpt.site/?park=joshua-tree), [Olympic](https://play-parkbound.rameadows.chatgpt.site/?park=olympic) and [Yosemite](https://play-parkbound.rameadows.chatgpt.site/?park=yosemite).

Use a current browser with WebGL 2 and hardware acceleration. The browser builds the drivers, karts and landscapes from the desktop game’s assets. **Full detail** is the default. Open **Trip settings** for higher resolution, an optional performance mode, weather, difficulty and **Save park** for offline play.

Open **Driver** for all twelve racers and **Model Studio**. In Explore, drag or move the right stick to look around while parked or driving. Press R or click the right stick to recenter. Z or a long press on the right stick switches views. The [browser build guide](web/README.md) covers the rendering differences, control options, packaging and tests.

## Get started on Linux

Extract the entire Linux x86-64 archive. Open the `PARKBOUND` executable in PARKBOUND-Linux or run `./PARKBOUND` on a desktop with a Vulkan-capable GPU. The archive includes the engine and works offline. The first launch may take a moment to compile shaders. In the source archive, import project.godot into Godot 4.5.1 with Forward+ and press F5. Models, terrain and vegetation assemble at run time.

**Try Yosemite in fair weather** to see the valley open up behind the racers. Select **Olympic in rain** to see the change from dust to tire spray, or watch **Joshua Tree at night** for both shortcuts. Watch uses a chase camera and first-lap scenic cuts. You can take over at any time.

| At the desk | Keyboard |
| --- | --- |
| Pick course / driver | Left or right / up or down |
| Inspect driver and kart | Z or click Studio |
| Course index / item guide / controls | C / P / F1 |
| Toggle night / cycle weather / toggle items | N / F / I |
| Cycle rivals between Friendly, Rally and Expert | Q or click Rivals, B on gamepad |
| Drive / watch | Enter / Tab |
| Explore a park | E or right trigger |

**Model Studio** has eight inspection cameras. Press **Z** at the desk, then use **1–6** for the whole racer, face, rear tire, empty cockpit, nose and rear badge. Try **7** for the eyes and eyelids or **8** to see the wheel shoulder. **V** or the controller’s top face button cycles hero, front, left, rear, rear three-quarter, right, top and chase angles on the same assembled model. Drag to orbit, right-drag to pan and scroll to zoom. Left and right change drivers. **R** resets the view, **H** toggles the controls and **Z** or **Escape** returns to the desk with that driver selected.

In the studio, **E** and **Q** step forward and back through 24 race reactions. Press **Space** to replay, **V** to check the rear view or the left and right arrows to compare the same moment on another driver. On a controller use **A** for the next reaction and click the left stick to replay. **R** restores the portrait.

Racers watch their neighbors, react to a pass, brace under braking and celebrate the finish. Each kart reads the race clock and its own race events. A driver can interrupt a small gesture for a bigger one, such as landing a jump. Character timing and gestures vary by species. These poses are visual and have no effect on handling or standings.

The desk also accepts mouse input. Escape closes an open panel or exits from the main screen.

| During a race | Keyboard | Gamepad |
| --- | --- | --- |
| Accelerate / brake | W / S or up / down | RT or A / LT |
| Steer | A / D or left / right | Left stick or D-pad |
| Hop, hold with steering to drift | Space | RB |
| Spend a Momentum charge | Shift | B |
| Use held badge | E | X |
| Give control to or take over from automatic driving | Tab | Y |
| Pause / resume | P | Start |
| Return to desk | B while paused or after finishing | Back |
| Switch items during pause | I | X |
| Toggle rumble | U | Press left stick during pause |
| Restart / drive again after finishing | R / Enter | Press right stick during pause / A at finish |
| Cycle conditions / toggle night | F / N | |
| Lower camera / automatic scenic cuts | V / C | |
| Mute / hide HUD / quit | M / H / Esc | |

## Free roam and guided visits

At the desk, press **E**, squeeze the right trigger or click **Explore**. Choose a park with left and right. Up and down cycle **Free drive**, **On foot** and **Guided visit**. Start with Enter or gamepad A. Your animal driver, time of day and weather come from the desk.

Use **Start at** to cycle locations with the chevrons, [ and ] or LB and RB. Free drive and On foot each offer the loop entrance and 19 alternate starts across the three parks. Try Park Boulevard, Hoh Road or Sentinel Bridge. Choose **M** or gamepad **X** on this screen to open the full map directly. Right-click open ground to start there, or place a pin and drive to it. Guided visits always start at the first view.

The default is Free drive. Try steering away from the red line at Hidden Valley. Stop and drag the camera all the way around the kart, switch to the driver’s seat to look above the cliffs, then step out and walk. The miniature kart and walker move across the surveyed terrain independently of the guide. There’s no timer, race traffic or required pickup order.

### Lost & Found

On free drives or walks, listen for two tones and read the ranger’s note. Try the glowing find just ahead of the starting point. Pass through its ring, then head for the red pennant and cross the ring by the return window. You can carry multiple finds and turn them in together. Each of the three parks has three items and three different souvenir patches.

Press **L** or tap the radio to open the journal. **Show the way** points to the selected find without moving you. **Start nearby** places you a few metres away. Finish the approach on foot or by kart. The guided tour, postcards and free camera leave items alone. Earned patches appear on each park card at the travel desk. The game remembers your bag, shelf, patches and radio setting on this device. **Play again** keeps the patches. These are [fictional windows inspired by historic park buildings](geography/explore/lost-found.md).

### Controls

| During Explore | Keyboard and mouse | Gamepad |
| --- | --- | --- |
| Drive, brake into reverse, steer | W, S, A / D | RT, LT, left stick |
| Quick stop or slide | Space | Hold A while moving |
| Walk relative to the camera | W A S D | Left stick |
| Go faster | Shift | Squeeze RT fully |
| Look around | Drag with either mouse button or use arrow keys | Right stick |
| Hands-free mouse look | C, Esc releases | — |
| Zoom in or out | Wheel or + / − | D-pad up / down |
| Recenter | R or middle click | R3 |
| Chase or driver’s view in the kart | Z | Hold R3 |
| Step out or get back in | V | L3 |
| Park and open the free camera | Tab | Hold X |
| Fly, rise or descend | W A S D, E or Q | Left stick, RB or LB |
| Look and zoom while flying | Drag or arrows, wheel | Right stick, D-pad up or down |
| Pin the ground under the reticle | Space in free camera | Y in free camera |
| Drive or walk at that spot | Enter in free camera | A in free camera |
| Return to the parked position | Tab or Esc | B |
| Map | M or click the minimap | Start |
| Lost & Found | L or click the radio | Start, then D-pad right |
| Select a report in Lost & Found | Q / E or click a row | LB / RB |
| Track / start nearby | Enter / I | A / X |
| Toggle radio calls in the journal | K | Y |
| Return to the nearest safe part of the loop | T | Start, R3 |
| Return to the previous spot after a jump | U | Start, L3 |
| Start or pause the guide | G | Y |
| Jump to a lookout | 1–5, Q / E | LB / RB |
| Look closer at a nearby stop, take over at a view | Enter | A while stopped |
| Change light or simulated weather | N / F | D-pad left / right |
| Postcard, hide or show the overlay | P, H | X for postcard |
| Return to desk | Esc or B, Backspace from map | B from the ground, Back from the map |

**Free camera** lets you scout beyond a blind turn or above the trees. Hold Shift or RT for a faster flight. Aim the center ring at the ground. A gold dot indicates a safe landing at the target or within 4.32 m. The distance displayed is from your parked position. Pin the point and go back to reach it yourself, or choose **Drive here** or **Walk here** to travel. A flight alone never overwrites your return point. Release movement controls after landing to set off again. P or a tap of X saves a local postcard, including aerial views.

**Three drives to try.** Start in Joshua Tree and bear right immediately to take the approach out of Hidden Valley. The day-use roads lead to Park Boulevard. In Olympic, cross the timber bridge on the Hall of Mosses approach, or visit Spruce Nature Trail by the river. In Yosemite, follow Sentinel Drive onto the bridge, stop and look east across the Merced. Use the names on the map to start closer to any of these places.

**Finding your way.** The map faces north. Scroll to zoom and drag to pan. Click open ground or a name to pin a destination. The arrow points straight toward it. You choose how to get around rocks, trees and water. A teal line traces your recent route. Click a numbered view to go there, click the red line to join the loop or right-click a name or suitable terrain to travel. On a gamepad, move the cursor with the left stick. A pins a point or opens a view, RT travels, X clears a pin and B closes the map. U returns to where you were before a jump or guide handoff.

**On the ground.** Dirt, gravel, asphalt, wood and shallow water feel different. The kart can gather more speed on the roads. Deep water, abrupt slopes and solid objects interrupt movement. Turn while applying throttle or back up to get clear. The kart needs flatter ground and more room than the walker. The display warns you near each map edge. You stay in control until you request the guide or use a jump.

**Guided visits.** The guide follows the mapped loop and pauses at five views. Movement takes over at the current spot, including the side view in Maple Grove. A visited view stays marked for this game session. P saves a clean postcard locally. On a default Linux setup, look in `~/.local/share/godot/app_userdata/PARKBOUND Relay/Postcards/`.

| Park | Area in the demo | Guided loop | Lookouts |
| --- | --- | --- | --- |
| Joshua Tree | [Hidden Valley](geography/explore/jotr.md) · 1,632 × 1,632 m | 1.37 km | Hidden Valley, Great Burrito, Joshua trees, Thin Wall, The Sentinel |
| Olympic | [Hoh Rain Forest](geography/explore/olym.md) · 1,920 × 1,920 m | 1.11 km | Sword fern, Maple Grove, mossy arch, canopy, nurse logs |
| Yosemite | [Cook’s Meadow](geography/explore/yose.md) · 2,048 × 2,048 m | 1.23 km | Half Dome, Yosemite Falls, Glacier Point, boardwalk, Sentinel Rock |

The three demo maps cover about 10.54 km² in total, including cliffs and water. They are bounded game reconstructions. The [maps and terrain](geography/explore/README.md) use federal trail and elevation data. The displayed position is simulated. PARKBOUND uses no device location. Fantasy kart access, game routes and water conditions do not indicate actual access or safe passage. Use official park information for a real visit.

## Racing lines and contact

**First laps.** The default Rally field includes two cautious rivals and one expert among the regulars. Choose Friendly to learn the lines with more time to react. Expert takes tighter lines and looks for passes sooner. All three share the same engine limits and tire model. Pilots choose lines, throttle, drift, passing gaps and item timing without reading the player's rank. Watch uses automatic steering. The manual controls still follow the road heading and ease speed into very tight corners.

**Pedals and grip.** A light trigger squeeze pulls away gently. Brake pressure overrides the accelerator, so you can brake into a slide while holding the gas. A late entry at speed pushes the kart wider. Let the stick unwind or briefly countersteer to open the arc. Tap the drift button to hop, hold with steering to commit, and release the button to bank Momentum. Brake while drifting to tuck the nose in. Rain extends the stopping distance. Snow takes longer to settle after steering. Sand, cinder and gypsum gust conditions also reduce grip.

**Close racing.** Rear taps carry speed through the pack. Side contact moves both karts. A compressed column can separate even against the guardrail. A clean pass from behind with up to half a game unit of clearance can earn 0.2 Momentum. You need to clear the other kart, have room in the bank and be off boost. Recent contact, slow traffic, jumps and rapid repeat passes do not qualify. The timing line measures each kart's nose within the simulation tick.

**Momentum** also comes from drafting and releasing a clean drift. Store up to three charges. Tap boost for a one-second burst, or chain charges with distinct presses. Turning items off leaves these skill boosts available. Each race starts fresh.

### Reading the road edge

The courses include 100 marked shoulder sections. The exposed banks and lake edges follow the local terrain. Washes, widened exits and safety markers are fictional features of these race courses. Follow the signs and painted strips.

| Roadside | What to do |
| --- | --- |
| Timber rail | Ease away after a scrape. A hard strike rebounds and costs speed. |
| Open shoulder | Use the extra width if necessary. Loose gravel costs acceleration and grip. Ease back in before the opening narrows. |
| Raised bank | Let the bank turn you back. It costs speed and pushes the kart inward. Try Mount Rainier in snow. |
| Shallow wash | Drive through the blue wash at Olympic's rain arch. The spray and tire sound fade as the tires dry. |
| Deep water | Stay inside the teal striped edge at Bear Lake and Reflection Lake. Crossing the shelf tips the kart into the lake. |
| Cliff | Keep inside the amber stripes at Bryce Canyon and other marked drops. |

A fall costs 1.25 seconds plus lost speed. You return at the same course distance in the clearest lane. A mint ring means the kart can steer and accelerate but cannot collide, use items or collect a new one. This lasts 1.3 seconds and extends while traffic overlaps. A rescue keeps the held badge and banked Momentum, ends active effects and clears unbanked drift credit.

At the pennants, line up with one of **four independent badges**. Four racers can take four different pickups in one tick. A lane refills after 0.78 seconds. Carry one badge at a time. The other racers follow the same rules.

| Badge | How to use it |
| --- | --- |
| Canopy | Block one hit with leaves. The shield lasts up to 2.6 seconds. |
| Firefly Trail | Accelerate and leave a glowing trail. Another racer can follow it for a boost. |
| Gust | Push racers in a short cone and clear tumbleweeds ahead. |
| Stone Skipper | Send a stone along the road. It can bounce once at a solid edge. It falls away at an open drop. |
| Tumbleweed | Leave a rolling obstacle behind the kart. Rivals can hop over it. |
| Aurora Run | Recover ground with a short protected surge. It appears for a separated group. |
| Sunburst | Add two Momentum charges, up to three total. |

**Joshua Tree shortcuts** — Move left at the amber fork for the loose sand exit. At Wind Window, save one charge and boost just before the split during a gust. Stay left with enough speed to reach the ramp. Teal markers and blowing sand signal the opening.

## The course notebook

Each course starts from published trail geometry. These are fictional races on widened paths, including pedestrian trails. The game is unofficial and gives no real-world driving or navigation advice. Trail names identify the portion studied. Race distances are measured along the graded game line.

| Destination | Route | Lap | Local conditions |
| --- | --- | ---: | --- |
| Joshua Tree | Hidden Valley | 1.32 km | Sand gusts |
| Bryce Canyon | Navajo Loop | 1.83 km | Snow |
| Yosemite | Cook’s Meadow Loop | 1.21 km | Sun shower |
| Olympic | Hall of Mosses | 0.98 km | Rain |
| Rocky Mountain | Bear Lake Loop | 0.95 km | Snow |
| White Sands | Dune Life Nature Trail | 1.26 km | Gypsum drift |
| Great Smoky Mountains | Fighting Creek Nature Trail | 1.40 km | Leaf fall |
| Yellowstone | Mud Volcano Trail | 1.22 km | Steam |
| Acadia | Great Head Trail | 2.19 km | Sea fog |
| Redwood | Lady Bird Johnson Grove | 1.39 km | Forest mist |
| Mount Rainier | Nisqually Vista | 0.86 km | Snow |
| Lassen Volcanic | Lily Pond and Reflection Lake | 1.73 km | Lake mist |
| Sunset Crater Volcano National Monument | Lava Flow Trail | 1.09 km | Cinder gusts |

## Editing and verification

The source includes game assets, scripts, map data, a Linux export preset and technical notes. Keep the `*.dat` export filter. For the park guides and federal imagery credits see references.md. Terrain preparation is documented in geography/README.md, geography/tour/README.md and bryce/README.md. Texture-prompts.md records the painted sky and cork sources. The soundtrack and driving effects are synthesized in score.py. The engine and typeface notices are Godot-Notices.txt and Lato-licence.txt.

Run `godot --headless --script res://tests/lost_found.gd` after importing to check the ranger windows, reachable approaches, pickups, journal, saved progress, map controls and replay in all three parks. The test uses its own journal files. The three short sound cues can be rebuilt with `python3 geography/explore/radio.py` and NumPy.

After importing the source, run `godot --headless --script res://tests/tour.gd` to exercise the menu, race and return flow. The same test covers the model studio. Run `godot --headless --script res://tests/performance.gd` to exercise race triggers, cue timing, limb motion and expression changes on all twelve drivers. The other tests cover lighting, collisions, contact, branches, supplies and effects. Run `godot --headless --script res://tests/handling.gd` for pedal, grip, drift, finish and rejoin checks. The `pack.gd`, `beds.gd`, `verges.gd` and `pilots.gd` tests cover close passes, collisions, tire sounds, every shoulder site and rival decisions. Add `-- balance JOTR` after `res://tests/pilots.gd` for three-lap comparisons with scripted manual controls, or replace JOTR with another course code. These tests do not measure human driving satisfaction.

For a full automated race run `./PARKBOUND --headless --fixed-fps 60 -- once park OLYM weather 1` with the packaged build. Replace OLYM with any course code in trip.gd. Append `level 0`, `level 1` or `level 2` for Friendly, Rally or Expert. For a single clean render use `godot --path . --resolution 1920x1080 -- park YOSE still 2123 clean`. Captures land in the Godot user-data folder under PARKBOUND Relay/frames.

See [Light, materials and model checks](lighting/README.md) for studio controls, course lighting and how to rebuild the racer, timber and felt textures. Offline race footage uses fixed simulation steps. Its 60 fps playback is independent of live performance on your GPU.


## Research

The [PARKBOUND game concept and play bible](docs/research/PARKBOUND-Game-Concept-and-Play-Bible.md) is a working design reference. It describes proposed features and visual directions for exploration.
