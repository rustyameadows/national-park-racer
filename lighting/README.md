# Light, materials and model checks

## Two ways to inspect a racer

At the travel desk, click **Studio** or press **Z**. The driver and kart use the game's high-detail geometry in a steady portrait pose or an animated race gesture. The inspection room has a warm studio floor, two shadow-casting directional lights, a fill light and extra contact shading placed from the four hub centers. There is no park lighting in this room.

Switch drivers with the left and right arrows to compare the same shot across all twelve racers. **1–6** frame the racer, face, rear tire, empty cockpit, nose and rear badge. **7** shows the modeled irises, pupils and eyelids. **8** shows the shoulder of a wheel. Maple and June ride on laminated rollers. Gus, Mica and Riff have patterned tread, Kip has red skate wheels and the other karts ride on smooth tires. Press **V** or the controller’s top face button to compare eight whole-kart angles. Left and right keep the chosen angle as you change drivers.

Drag to orbit, right-drag to pan and scroll to zoom. **R** resets the shot and pose. **H** toggles the controls. **Z** or **Escape** returns to the desk with the inspected driver selected. On a controller, press the right stick to enter. Use the left stick to orbit, shoulders to change drivers, D-pad left/right to switch shots, up/down to zoom, X to reset and B to return.

Press **E** or controller **A** to start a reaction. **Q** steps back. **Space** or a left stick click replays it. Try the same pass on Scout, Pip and Gus, then switch to the chase view. Switching drivers keeps the selected action. Production gestures layer onto steering, tire contact and body movement. The event priority, cooldowns and character timing live in [racer_acting.gd](../racer_acting.gd).

The studio cycles through Roll call, Go!, Side by side, Overtake, Passed, Carve, Drift exit, Pickup, Item play, Block, Tagged, Boost, Hard brake, Bump, Airtime, Landing, Splash, Loose ground, Back on track, Lap stamp, Take the lead, Victory, Finish, Slipstream.

For the road test, watch Joshua Tree in fair weather and then at night. Look for daylight between the tires and the ground, the edge of the shadow under each contact patch, and the transition from dust to clean air over the Wind Window jump. Switch to Olympic in rain to see water wakes fade downstream. Surfaces should pick up different colors from dark forest, red rock and pale granite.

The Blender comparisons use snapshots of the assembled meshes with paint data and approximations of the procedural materials. Camera angles are matched to the studio. Different lighting rigs, material responses and depth of field prevent a pixel-for-pixel comparison. The studio is also more detailed than a distant opponent during a race.

## Material maps

The animal heads and moving eyelids live in `trail_racers.gd`, with seated bodies, gripping paws and tails in `trail_outfits.gd`. `camp_karts.gd` assembles the vehicle bodies from `camp_joinery.gd` and `camp_fixtures.gd`. `maple.gd` keeps fur, knit, leather and rubber detail attached to the moving racer. In `roadside.gd`, wood grain runs along each board and growth rings appear on the cut ends. Split rails have bolted splice plates. The felt pennants have folded hems and raised stitches that move with the cloth.

The game ships with these maps. To rebuild them, run the relevant command from the project root with Python 3, NumPy and SciPy. Keep `*.dat` in the export preset.

| Command | Output | Detail |
| --- | --- | --- |
| `python3 geography/workshop.py` | `materials/nap.dat` and `materials/loom.dat` | Fur, felt, rubber and leather in the first map. Knit, canvas, polish and paint wear in the second. |
| `python3 geography/timber.py` | `timber.dat` | Grain brightness, roughness, height and exposed wood under chipped paint |
| `python3 geography/felt.py` | `felt.dat` | Interlocked fibers for the color and surface relief of the pennants |

## How the courses are lit

Each course has a precomputed map in local survey coordinates. The four channels encode horizontal direction of nearby reflected light, irradiance and sky visibility. Wooded courses carry an extra canopy layer for wet roads. The shared shader samples these textures at the road, surrounding terrain and moving racers. Night, snow and rain change the contribution. Direct sunlight and moving shadows remain dynamic. This is an approximation of diffuse bounce. Wet reflections estimate offscreen trees from canopy cover.

The painted dawn texture supplies cloud brushwork above the terrain skyline. The directional light sets the solar disc. At Hidden Valley the one-metre elevation patch also controls sun visibility, sky visibility and the way distant slopes catch the light. The principal race line is graded from the surveyed loop. The two alternative lanes, individual rock arrangements, decoration and plants are authored for play. See the project geography notes for the underlying data.

To rebuild the terrain and lighting maps in the same environment, follow these steps.

1. Run `python3 geography/tour/facets.py` to generate the mineral and fracture texture.
2. Run `python3 geography/tour/relief.py` to rebuild the relief layers for the mountain parks, Bryce and Joshua Tree.
3. Run `python3 geography/bounce.py` for the full tour or append a code such as `JOTR` for a single route.
4. Reimport the project with Godot 4.5.1.

## Repeating checks

After import, run `godot --headless --script res://tests/lighting.gd` and `godot --headless --script res://tests/tour.gd`. The first checks all 13 courses and the shortcut bounds. The second exercises the studio for every racer and camera, then enters a race and returns to the desk. The contact, branch, collision, supply and effect tests are also under tests.

For repeatable visuals, start in the project folder. These commands use the built-in capture path and save the chase camera and distance traces under Godot user data.

```sh
godot --resolution 1920x1080 -- park JOTR weather 0 shots 811,1154,1777,2180,2832
godot --resolution 1920x1080 -- park JOTR weather 0 night shots 1777,2270,2591,2832
godot --resolution 1920x1080 -- park OLYM weather 1 shots 1380
godot --resolution 1920x1080 -- park YOSE weather 0 shots 2123,2235
godot --resolution 1920x1080 -- park BRCA weather 0 shots 709,1170
```

Save each run before repeating a course. Files for the same course and tick share a path. Still and video captures use GPU readback and should be timed separately from interactive rendering.
