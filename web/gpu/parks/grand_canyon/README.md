# Grand Canyon Country · Arizona

[Trip 09](../../../../docs/road-trips/research/trip/grand-canyon-country/brief.md) · [Source archive](../../../../geography/fieldwork/grand-canyon-country/README.md) · [World](http://127.0.0.1:4178/world/trips/grand-canyon-country/)

| Park | Race | Explore |
|---|---|---|
| Walnut Canyon National Monument | WACA · 4.455 km stage from the north forest to the visitor loop | Drive the entrance road. Leave the kart at the loop for the patio and two upper paths. |
| Sunset Crater Volcano National Monument | SUCR · 1.090 km circuit × 3 · original Lava Flow lap | BONI · south end of Loop Road, the lava flow and Cinder Hills |
| Wupatki National Monument | WUPA · 8.700 km stage climbing toward Doney | The other end of the same road. Cross the grasslands and return to the pines. |
| Grand Canyon National Park | GRCA · 7.825 km stage from Desert View Drive to Grandview Point | Drive east to Desert View. Walk the last stretch at Grandview, Moran, Lipan and the Watchtower. |

Distances follow the timed centreline in plan. Each race ends locally. There is a separate untimed drive in each direction on the full 55.6 km Loop Road. Both use exactly the same height field, surface, objects, sky and collision. The guided portions begin 42 m inside the road and cover 55.515 km.

## From field observation to play

- [Route assembly](country.py) converts the three [survey frames](../../../../geography/fieldwork/grand-canyon-country/paths.py) to local metres. X points east and Z south, with height relative to 2,100 m. Only the race presentation scales these measurements. Preserve the original SUCR origin, scale and station order. [The rotating preview](atlas.py) places the lap in its regional context. The in-car map leaves the footway untimed. Racing still loads the original course.
- [Terrain](plateau.py) and [exposure](exposure.py) use 3,374 close inserts at 2 m, regional relief at 16 m and distant relief at 32 m. The Colorado follows the [two hydrographic polygons](../../../../geography/fieldwork/grand-canyon-country/paths.py). The fourth channel in the South Rim land-cover texture holds a signed distance to the nearest bank. Zero distance is 0.5, with 36 m on either side. The shader locates the water from world coordinates, even where the mesh simplifies. The [terrain renderer](../../../../apple/Renderer/RidgeDraws.swift) retains the 16 m bed below 925 m altitude inside the canyon, with the transition back to the 32 m boundary in [the vertex shader](../../../../apple/Renderer/BlueRidge.h). The 16 m terrain wet tags remain independent. [Arizona.h](../../../../apple/Renderer/Arizona.h) shades the cliffs by elevation and slope, then filters the bands as the eye retreats. The colours, vegetation, water level and shape of each shelf are art decisions.
- [Ground colour](habitat.py) uses [three four-band Landsat grids](../../../../geography/fieldwork/grand-canyon-country/imagery/cover.json) for continuous soil and canopy tones across the full play area. The 8 m aerials contribute most near roads and in the interior of each survey. Scale and offset the red and near infrared values before calculating the vegetation index. Compare the shaded in-game map and the same view from the free camera, especially west of Bonito and south of Grandview. Straight survey edges should never appear as tree lines.
- [Trees and grasses](botany.py), [limestone](limestone.py), [placements](scatter.py) and [local shade](shade.py) use shared, seeded world coordinates. The canopy, surface and road are sampled before planting. Inspect each resolution of a crown against the neighbouring silhouettes. Keep the opening across Grandview narrow enough for the player to discover the canyon on the turn. The moving finish shot runs after the timing line.
- A juniper has seven bent branches. The close model adds individual shoots. For each simpler model, [botany.py](botany.py) finds the outside of those same fans along 144 directions. Sage uses a lower, wider version. To check an edit, run [verify.py](verify.py) on the packed release. It compares 16 horizontal views of each plant above the soil. It checks average area, how much of the outline changes, colour, draw distance, and triangle counts. Use the continuous Grandview drive for a moving check. The first tree on the right is in both sun and shade.
- At Walnut Canyon the 2 m surface carries the close shade under the trees and ledges. Farther out, the alpha channel of `habitat` holds a 1.5 m contact map with its **own frame**. Its northwest corner is (−992, 1280) in local X/Z and its 1,024 samples along each axis span 1,536 m. Read that frame only in the Walnut Canyon material. Beyond the visitor loop, clusters of simplified crowns follow the aerial and satellite cover rather than individual measured trees. The limestone follows contour heights. Neither the joints in the rock nor the individual shrubs are surveyed.
- At Cinder Hills the [Mac renderer](../../../../apple/Renderer/CinderShade.swift) reads the tree positions from the last mesh tier of each species. On load it makes a two-channel shade map with separate ranges for junipers and pines. Each channel fades out before its last draw group disappears. Keep the near and far cutoffs in [botany.py](botany.py) in sync with the renderer. The 6,144 × 2,560 texels start at (−11,008, 8,192) in local X/Z with a 2.5 m pitch. The [ground shader](../../../../apple/Renderer/Arizona.h) blends this field in as the close shadows recede. Check the trees low on the red cone from BONI cameras 07 and 15. The open crest should stay clear. In [the two-way test](../../../../apple/Tests/BlueRidgeTests.swift), check the roots and the exposed lava beyond every crown from both entries to the road.
- [Buildings](buildings.py) include the Desert View Watchtower. [Duck on a Rock](limestone.py) uses the [summit returns](../../../../geography/fieldwork/grand-canyon-country/data/outcrop.json) for placement and [six readings](../../../../geography/fieldwork/grand-canyon-country/profiles/duck.json) from the turnout for its outline. The pack check registers both levels of detail against the cap and tests the west juniper separately. The field archive preserves aerials, laser returns and photo credits. Volumes, signs, benches, trees and walkable surfaces are interpretations. Keep the kart, collectibles, challenges and drive guides away from ancestral places. In particular, keep the Wupatki stage on Loop Road and the Walnut Canyon walks above the cliff dwellings. No game route is a navigation or access guide.
- [Sunset Crater's race](../../../../atlas/volcanic_forms.gd) and [Bonito Explore](journeys.py) use different coordinate frames. In the original lap, volcanic forms share the prop draw with the station. The paint on a lava rock or flower is already linear. Apply the instance colour once. Only the plant has a nonzero wind weight. The [retaining wall](../../../../roadside.gd) uses station and depth for the joints. Its white vertex colour is a material tag. Feather the light survey to open sky before its 834-unit rectangle ends to keep roadside shadows off the distant cone.
- Look right of the start gate. The baked light field still sees the far bank from the grid. Omitting whole groups at the [source draw limits](../../../../atlas/volcanic.gd) of 435 race units for volcanic rock and 271 for plants used to leave isolated patches of shadow on bare slopes. [RaceDraws](../../../../apple/Renderer/RaceDraws.swift) keeps those placements in the view test on SUCR. [LavaHorizon](../../../../apple/Renderer/RaceLandscape.swift) uses the detailed ground along the track and the coarser tiles beyond it. Skip a rock or plant only if a whole cross section of the rays to its bounding box falls below the ground. The shadow pass and the overhead map do not use that test. [RaceLandscapeTests](../../../../apple/Tests/RaceLandscapeTests.swift) checks the grid camera. The native frame test checks two rows of exposed basalt above the wall.
- [LavaFacets](../../../../apple/Renderer/RaceLandscape.swift) checks each group of painted basalt faces before reusing vertex indices. The first vertex still supplies the face colour and normal under [Metal’s flat shading rule](https://developer.apple.com/library/archive/documentation/Miscellaneous/Conceptual/MetalProgrammingGuide/Render-Ctx/Render-Ctx.html). The other two can share an existing corner only when the position and baked lighting match at every placement. Stems, mixed paint and incompatible light samples keep their original geometry path. The [course test](../../../../apple/Tests/RaceLandscapeTests.swift) checks all 4,109 qualifying placements. Their 6,017,430 distinct vertex references drop to 2,155,626, counting each placement separately. The triangle count and order stay fixed.
- In the [4K race check](../../../../apple/Tests/UHDReview.swift), inspect the upper right of the Sunset Crater grid for parallel stripes and the bank under it for a white strip. The second bend should show dark crust, warm facets and red flowers. [The export check](verify.py) verifies the shared material tags independently of these pictures.
- [Arrivals and returns](journeys.py) distinguish a parking position from a walk. Each of four manifests has eleven stops, four drives, four photo stops and five Lost & Found cases. [View rows](cameras.json) give eye X/Z, target X/Z, height above local ground, pitch and vertical field of view in degrees. The first fifteen follow the selector. The sixteenth is the place card. Test a stop in the player camera as well as the composed view.

## Offline rebuild

Use Python 3.14 with the [field packages](requirements.txt) and Node. Run at the root, with a fresh folder outside the repository. The committed terrain, control points and images suffice for a rebuild without redownloading government datasets.

```sh
az=web/gpu/parks/grand_canyon
work="$(mktemp -d)"
python3 -m venv "$work/env"
. "$work/env/bin/activate"
python -m pip install -r "$az/requirements.txt"
python -B geography/fieldwork/grand-canyon-country/verify.py --replay
python -B "$az/bake.py" "$work/raw" --surveys "$work/ArizonaSurveys.bin"
cmp "$work/ArizonaSurveys.bin" apple/Assets/ArizonaSurveys.bin
python -B web/gpu/parks/blue_ridge/export.py "$work/raw" "$work/game"
python -B web/gpu/assetio.py stage "$work/game" "$work/staged"
python -B "$az/verify.py" --bundles "$work/staged/bundles"
python -B web/gpu/assetio.py verify --tracked --game "$work/game"
```

[Verification](verify.py) compares the fitted lines and the packed buffers, including every shared 2 m edge, lane spacing, surface contacts, arrivals, parking, the 132,180 guide samples in each direction, and the [book profiles](../../../../game-guide/measurements/canyon-lines.json). The largest horizontal stage transfer difference is 0.017 m. The maximum change in wheel height at survey stations is 0.266 m. See the field archive for the much larger uncertainties in the original ground, road fit and line of sight.

After edits, review the staged catalogues and shared pages following [the asset conventions](../../../../AGENTS.md). Review the elevation comparison before refreshing it with `python -B "$az/verify.py" --write`. Keep [ArizonaSurveys.bin](../../../../apple/Assets/ArizonaSurveys.bin) and the [preview checksum](../../../../apple/Platform/RoadTerrain.swift) together. Regenerate the project when adding new sources.

```sh
apple/Tools/build.sh --generate
app=apple/.build/DerivedData/Build/Products/Release/Parkbound.app
apple/Tests/RoadTripTests.sh
apple/Tests/BlueRidge.sh "$app/Contents/Resources"
apple/Tests/GrandCanyon4K.sh "$app" "$work/review"
python -B apple/Tools/ridge_cards.py "$work/review/Angles" --app "$app" --grand-canyon --encode-only --compare
python -B apple/Tools/check_coverage.py "$app" --require-clean --require-grand-canyon
```

Use the cold camera pass for the 64 card comparisons. Drive and weather passes have already advanced the clock. If refreshing the cards, inspect the original 3840 × 2160 views, run the same card command without `--compare` and rebuild the app. Keep the captures and local release products out of Git. See the [Game Guide workflow](../../../../game-guide/README.md) for films, diagrams and timings.
