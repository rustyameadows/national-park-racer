# Light, materials and model checks

## Two ways to inspect a racer

At the travel desk, click **Studio** or press **Z**. The driver and kart use the game's high-detail geometry at a fixed driving pose. The inspection room has a grey floor, two shadow-casting directional lights, a fill light and extra contact shading placed from the four hub centers. There is no park lighting in this room.

Use the left and right arrows to change drivers. Keys 1 through 6 show the whole racer, face, rear tire, empty cockpit, grille and rear number plate. Drag to orbit, right-drag to pan, and scroll to zoom. R resets the shot. H hides the controls. Escape returns to the desk with the inspected driver selected. On a controller press the right stick to enter. Use the left stick to orbit, shoulders to change drivers, D-pad to switch shots or zoom, X to reset and B to return.

For the road test, watch Joshua Tree in fair weather and then at night. Look for daylight between the tires and the ground, the edge of the shadow under each contact patch, and the transition from dust to clean air over the Wind Window jump. Switch to Olympic in rain to see water wakes fade downstream. Surfaces should pick up different colors from dark forest, red rock and pale granite.

The Blender comparisons use snapshots of the assembled meshes with paint data and approximations of the procedural materials. Camera angles are matched to the studio. Different lighting rigs, material responses and depth of field prevent a pixel-for-pixel comparison. The studio is also more detailed than a distant opponent during a race.

## How the courses are lit

Each course has a precomputed map in local survey coordinates. The four channels encode horizontal direction of nearby reflected light, irradiance and sky visibility. Wooded courses carry an extra canopy layer for wet roads. The shared shader samples these textures at the road, surrounding terrain and moving racers. Night, snow and rain change the contribution. Direct sunlight and moving shadows remain dynamic. This is an approximation of diffuse bounce. Wet reflections estimate offscreen trees from canopy cover.

The painted dawn texture supplies cloud brushwork above the terrain skyline. The directional light sets the solar disc. At Hidden Valley the one-metre elevation patch also controls sun visibility, sky visibility and the way distant slopes catch the light. The principal race line is graded from the surveyed loop. The two alternative lanes, individual rock arrangements, decoration and plants are authored for play. See the project geography notes for the underlying data.

To regenerate from the project root in a development copy, use Python 3 with NumPy and SciPy. The ordinary game launch only needs the committed data.

1. Run `python3 geography/tour/facets.py` to generate the mineral and fracture texture.
2. Run `python3 geography/tour/relief.py` to rebuild the relief layers for the mountain parks, Bryce and Joshua Tree.
3. Run `python3 geography/bounce.py` for the full tour or append a code such as `JOTR` for a single route.
4. Reimport the project with Godot 4.5.1. Keep `*.dat` in the export preset.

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
