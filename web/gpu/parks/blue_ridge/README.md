# Blue Ridge Run

[Research archive](../../../../geography/fieldwork/blue-ridge/README.md) · [Trip catalogue](../../../../docs/road-trips/catalog.json) · [Local game bible](http://127.0.0.1:4178/world/trips/blue-ridge-run/) · [Mac game](../../../../apple/README.md)

Open **Road Trips → Blue Ridge Run**. Select a place to race or explore, inspect a cross section of the road, or rotate the relief. Choose **Next** at results to carry the same drivers and rules to the following grid. The arrival picture and stop order appear while the game loads. Each event has its own clock. A trip time adds the finishes from the current run for each seat. A retry replaces the last result and jumping into a later stage starts a short run. Returning to the desk or entering Explore clears this total. It never enters the saved lap records. Travel between stops is untimed. Each Explore map has free drive, walking, guided visits with live takeover, flight, photo assignments, a ranger window and local freestyle stamps.

| Stop | Race in the game | Explore | Starts · guides |
| --- | --- | --- | --- |
| SHEN · Skyline Drive | Marys Rock Tunnel, 6,773 m to the finish. One uphill stage from Thornton Gap past the overlooks to Pinnacles. | Enter the bore or approach it from Tunnel Overlook. Buck Hollow, Hazel Mountain and Pinnacles lead into the high crest around Thorofare and Skyland. | 9 · 3 |
| ABBT · Peaks of Otter | Abbott Lake, three 1,471 m clockwise laps. The open meadow leads to a lodge turn, arched footbridge, dam, timber crossing and boardwalk. | Follow the Parkway downhill at Fallingwater, visit the lodge, walk below the road toward Johnson Farm or take the separate summit start for the reverse view. | 8 · 2 |
| LINN · Linn Cove | Linn Cove Viaduct, 3,755 m. One southbound stage. The banking reverses over a boulder field. | See the earlier bridges at Pilot Ridge, turn out at Rough Ridge or Beacon Heights and look up at the viaduct from the trail. | 7 · 2 |
| GRSM · Great Smoky Mountains | The original three laps around Fighting Creek, about 1,404 m per lap. | **SMKY** holds three separate areas. Sugarlands includes the cabin and Cataract junction. Roaring Fork includes eight crossings and the Trillium Gap approach to Grotto Falls. Cades Cove includes a full scenic loop, John Oliver access and Cable Mill. | 14 · 5 |

The in-game distances measure the smoothed, graded trace at survey scale. The [study profiles](../../../../geography/fieldwork/blue-ridge/profiles/) retain their original stationing. Fighting Creek has its own historic race coordinates and timing. Its new Explore terrain is a separate survey. The other three races and their Explore maps share road geometry. The alternate lines are available as untimed drives. The game uses selected local areas. There is no continuous park-wide road, visitor routing or shuttle route.

## From evidence to road

Start with the [trip brief](../../../../docs/road-trips/research/trip/blue-ridge-run/brief.md). The [study](../../../../geography/fieldwork/blue-ridge/METHOD.md) preserves the original selection, coordinates, caveats, dated evidence and use terms. [Survey](survey.py) fits the playable lines. [Itinerary](itinerary.py) sets the direction, timing line, accessible spurs, arrival bearings and where each guide starts and ends. Keep the original study station for every tie. Recomputing those distances after smoothing would move the tunnel, spans and starts.

| Stop and reference | What changed in the game | Two framing checks |
| --- | --- | --- |
| [Skyline](../../../../docs/road-trips/research/skyline-drive/brief.md) · SKY 8150–14940 | Smooth the climb. Grade the passage between the portals independently of the rock surface above it. The stonework, bore, warm lamps and turning bays are interpretations. Keep the bright far opening visible. | Compare camera 09 looking into the portal with 02 looking east across Buck Hollow. Deep undergrowth, russet canopy and cool distant ridges. |
| [Peaks](../../../../docs/road-trips/research/peaks-of-otter/brief.md) · LAK 1250 clockwise | Widen the path for a pack of karts. Trace shore and island from Abbott’s air photo, open the meadow and keep the two crossings distinct. Place the lodge wings from the plan. Give the path to Johnson Farm its own level below the road. The summit start uses a short, independent trail section. | Camera 08 looks toward Sharp Top across the water. At 07 turn back toward the island and lodge. Pale ochre gravel, dark planking and green banks. |
| [Linn Cove](../../../../docs/road-trips/research/linn-cove-viaduct/brief.md) · LNV 10090–13850 | Fit height and crossfall to the [80 laser sections](../../../../geography/fieldwork/blue-ridge/deck/README.md). Carry the two signed banks through the road mesh, tires, race line and guide. The approach spans, pier and guardrail shapes are approximations. | Compare 07 over the S bend with 05 under the box girders. Warm concrete, deep green hemlocks and granite visible between them. |
| [Smokies](../../../../docs/road-trips/research/great-smoky-mountains/brief.md) · GRSM and SMKY | Preserve the original Fighting Creek circuit. Fit the untimed fork, eight raised crossings and Cades Cove to their own ground. Extend the Trillium Gap approach with the [Grotto Falls crop](../../../../geography/fieldwork/blue-ridge/smokies/grotto.json). End the Cataract guide at the surveyed sign. | Camera 09 looks toward the shaded ledge at Grotto Falls. At 14 look across open Cades Cove. Dark stream beds, log walls and amber edges around green fields. |

The numbers are zero-based rows in [cameras.json](cameras.json). Each row holds eye X and Z, aim X and Z, metres above ground, pitch and vertical field of view in degrees. The last camera in each group supplies the destination picture. The others correspond to the arrivals in order. These are authored game lenses. Original [photo credits](../../../../geography/fieldwork/blue-ridge/data/photos.json) stay with the study.

[Land](land.py) uses USGS elevation with a finer inset at the lake, Fighting Creek and Grotto Falls. The relief beyond the close survey uses 32 m spacing. [Forest](forest.py) distributes hardwoods, hemlocks, exposed rocks and understory around the finished lane, buildings and sightlines with fixed seeds. [Surface](surface.py) bakes leaves, shade and canopy detail. The fall colors and vegetation are art direction. [Roads](roads.py), [places](places.py), [creeks](creeks.py) and [signs](signs.py) hold the authored structures, water and lettering. Preserve the distinction between a geolocated feature and its appearance. The wheel, flume, falls and overhang are interpretations. In-game signs use [Lato Black](../../../../Lato-licence.txt). The banners, arrows, grid gates and ranger windows are game elements.

[Ridge air](../../../../apple/Renderer/BlueRidge.h) uses each camera’s height above the Shenandoah survey origin. The autumn fog gathers in the valleys between 336 and 688 m above sea level. Check the edge of the fog from Pinnacles and from a low flight above Buck Hollow. Its motion and color are authored. Keep the graded tunnel cut separate from the ordinary slope material so both portals retain their shape in the headlights.

At Fighting Creek, [RaceDraws](../../../../apple/Renderer/RaceDraws.swift) tests each tree or shrub against the camera and shadow views independently. Keep the original object index for the lighting atlas. Compare the starting grid and first moving frames at 4K with and without the individual bounds test when editing plant geometry.

The four races use a separate Metal program for opaque kart bodies. It keeps the per-part material IDs, shadows, close contact and motion tags. At Fighting Creek, [RaceDraws](../../../../apple/Renderer/RaceDraws.swift) also checks the vertex IDs in the resident and detail meshes before specializing solid materials. If a batch mixes materials, that kind keeps the general shader. The forest still uses its foliage coverage and original light atlas. Compare the 120 moving frame times and split results with [the 4K test](../../../../apple/Tests/BlueRidge4K.sh). Check both cameras at the grid and through the first finish, especially the plants against the wooden rail. Preserve the pixel dimensions and coverage count across comparisons.

## Coordinate and data contract

Use NAD83 / UTM 17N, EPSG:26917. For an origin `[E0,N0,H0]`, local `[x,y,z]` is `[E−E0,H−H0,N0−N]` in metres. The race scale is 1.62. Keep SMKY separate from the established GRSM race frame. The travel limits below are the four edges in increasing local X and Z. The renderer sees an extra 260 m of terrain before the outer boundary.

| Area | E0, N0, H0 | X min, Z min, X max, Z max |
| --- | --- | --- |
| SHEN | 733000, 4280000, 800 | −5884, −3836, 1788, 7932 |
| ABBT | 623400, 4145300, 760 | −764, −3836, 2812, 1788 |
| LINN | 427000, 3995000, 1250 | −2812, −1788, 3836, 1788 |
| SMKY · Sugarlands | 269920, 3952080, 459 | −764, −764, 1788, 764 |
| SMKY · Roaring Fork | Same | 4356, −3836, 8956, 2812 |
| SMKY · Cades Cove | Same | −28412, 7428, −20740, 11004 |

Each `CODE-ridge.json` in [bundles](../../bundles/) references pages through [assetio](../../assetio.py). The [Mac staging step](../../../../apple/Tools/stage_ridge.py) separates the atlas, guides, race and shared collectible from this portable data. The game can run offline from a normal checkout. The renderer and activities in this edition are implemented on Mac.

- Read the earth and road independently. In [assemble.py](assemble.py) each road record has eight little-endian floats for X, height, Z, cross slope, half width, contact material, structure and priority. Priority zero terminates a strip. Consecutive strips may be in different valleys. [RidgeGround](../../../../apple/World/RidgeGround.swift) uses a height limit so a wheel or walker stays below a bridge until it returns to the upper road. Terrain flags identify the tunnel cut, lake and streams.
- Guide rows are X, Z, cumulative metres and suggested metres per second. The [Mac tests](../../../../apple/Tests/BlueRidgeTests.swift) follow every guide from its start, take the wheel partway through, resume and drive to the end. [Cartography](cartography.py) creates separate region and route views. The Smokies road map follows the untimed Fighting Creek survey. Its lap clock comes from GRSM.
- [Finds](finds.py) sets physical pickups and returns. Match their indexes to [visitor letters](../../../../apple/Parkbound/ExploreSession.swift), [photographs](../../../../apple/Platform/FieldbookPhoto.swift) and [Freestyle](../../../../apple/World/FreestyleChallenges.swift). Keep IDs and stop order stable for existing saves. [RidgeSound](../../../../apple/World/RidgeSound.swift) locates water, the mill and tunnel sounds.

## Replay from a clean checkout

Run from the repository root. Only a terrain rebuild needs the raw horizon files. All closer terrain crops, field records, typography, meshes and releases needed for ordinary play are in Git. Use a new scratch directory outside the checkout. The following run creates a complete comparable game export there.

```sh
work=$(mktemp -d)
ridge=web/gpu/parks/blue_ridge
python3.12 -m venv "$work/env"
p="$work/env/bin/python"
"$p" -m pip install -r "$ridge/requirements.txt"
"$p" -B geography/fieldwork/blue-ridge/restore.py "$work" --group horizon
"$p" -B "$ridge/assemble.py" "$work" "$work/pack"
"$p" -B "$ridge/clearance.py" "$work/pack"
"$p" -B "$ridge/cartography.py" "$work" "$work/BlueRidgeSurveys.bin"
cmp apple/Assets/BlueRidgeSurveys.bin "$work/BlueRidgeSurveys.bin"
"$p" -B "$ridge/export.py" "$work/pack" "$work/game"
"$p" -B web/gpu/assetio.py stage "$work/game" "$work/staged"
"$p" -B web/gpu/assetio.py verify --tracked --game "$work/game"
```

For a deliberate revision compare the staged tree before copying changed catalogues and referenced pages. Keep shared pages. Update the map bytes and [digest](../../../../apple/Platform/RoadTerrain.swift) together. Check the district constants in [ParkContent](../../../../apple/World/ParkContent.swift), regenerate [the asset lock](../../asset-lock.json) with `assetio.py record`, stage the relevant files and repeat verification. Use `assemble.py … --only LINN` and `clearance.py … --only LINN` for a single-stop draft. Use all four for the release.

Rebuild the [Mac app](../../../../apple/README.md) and use `python3 apple/Tools/ridge_cards.py "$work/cards" --out "$work/art"` with cwebp installed to render the 42 pictures at 3840 × 2160. Inspect them before replacing the corresponding [desk art](../../../ui/art/). Rebuild after replacing cards. To intentionally regenerate the two original stereo water loops, run `"$p" -B apple/Tools/ridge_ambience.py` on a Mac with afconvert. This writes directly to apple/Audio. The [4K test](../../../../apple/Tests/BlueRidge4K.sh) uses the signed app and checks the course sections, finishes, independent views, physical returns, weather, headlights and stationary and moving backgrounds.
