# PARKBOUND · National Park Racer

A single-player, three-lap arcade racer. Choose one of twelve animal drivers and race eleven computer-controlled rivals. The tour has twelve national parks and a bonus national monument. All courses, weather and drivers are available immediately. There is no network or split-screen mode.

## First race

Extract the entire Linux x86-64 archive. Open the `PARKBOUND` executable in PARKBOUND-Linux or run `./PARKBOUND` on a desktop with a Vulkan-capable GPU. The archive includes the engine and works offline. The first launch may take a moment to compile shaders. In the source archive, import project.godot into Godot 4.5.1 with Forward+ and press F5. Models, terrain and vegetation assemble at run time.

**Try Yosemite in fair weather** to see the valley open up behind the racers. Select **Olympic in rain** to see the change from dust to tire spray, or watch **Joshua Tree at night** for both shortcuts. Watch uses a chase camera and first-lap scenic cuts. You can take over at any time.

| At the desk | Keyboard |
| --- | --- |
| Pick course / driver | Left or right / up or down |
| Inspect driver and kart | Z or click Studio |
| Course index / item guide / controls | C / P / F1 |
| Toggle night / cycle weather / toggle items | N / F / I |
| Drive / watch | Enter / Tab |

**Model Studio** has eight views. Press **Z** at the desk, then use **1–6** for the whole racer, face, rear tire, empty cockpit, grille and rear badge. Try **7** for the eyes and fitted goggles or **8** to see the tread wrap around the tire shoulder. Drag to orbit, right-drag to pan and scroll to zoom. Left and right change drivers. **R** resets the view, **H** toggles the controls and **Z** or **Escape** returns to the desk with that driver selected.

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
| Switch items during pause | I | |
| Restart / drive again after finishing | R / Enter | |
| Cycle conditions / toggle night | F / N | |
| Lower camera / automatic scenic cuts | V / C | |
| Mute / hide HUD / quit | M / H / Esc | |

## Racing lines and contact

The assisted controller follows the road heading and sets a corner speed ceiling. You pick the line, brake and time your moves. The surface under each tire sets the suspension height. The chassis rolls under load, rear tires slide on loose shoulders, and spray, ruts and dirt stop when the wheels leave the road. Contacts use oriented footprints, a height check and impulses. A rear tap gives the leading kart a shove. Side contact changes both racers’ lines. Rain and snow reduce grip. The long jump follows a designed arc.

**Momentum** is earned by drafting and banking a drift on release. Save up to three charges. A tap spends one second of boost. The bank belongs to the driver and resets for each new race. Turning items off clears active powers and leaves skill boosts available. There is no permanent progression.

At the pennants, line up with one of **four independent badges**. Four racers can take four different pickups in one tick. A lane refills after 0.78 seconds. Carry one badge at a time. The other racers follow the same rules.

| Badge | How to use it |
| --- | --- |
| Canopy | Block one hit with leaves. The shield lasts up to 2.6 seconds. |
| Firefly Trail | Accelerate and leave a glowing trail. Another racer can follow it for a boost. |
| Gust | Push racers in a short cone and clear tumbleweeds ahead. |
| Stone Skipper | Send a stone along the road. It can bounce once at the edge. |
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

After importing the source, run `godot --headless --script res://tests/tour.gd` to exercise the menu, race and return flow. The same test covers the model studio. The other tests cover lighting, collisions, contact, branches, supplies and effects. For a full automated race run `./PARKBOUND --headless --fixed-fps 60 -- once park OLYM weather 1` with the packaged build. Replace OLYM with any course code in trip.gd. For a single clean render use `godot --path . --resolution 1920x1080 -- park YOSE still 2123 clean`. Captures land in the Godot user-data folder under PARKBOUND Relay/frames.

See [Light, materials and model checks](lighting/README.md) for studio controls, course lighting and how to rebuild the racer, timber and felt textures. Offline race footage uses fixed simulation steps. Its 60 fps playback is independent of live performance on your GPU.


## Research

The [PARKBOUND game concept and play bible](docs/research/PARKBOUND-Game-Concept-and-Play-Bible.md) is a working design reference. It describes proposed features and visual directions for exploration.
