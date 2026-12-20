# Joshua Tree campground field notes

[Source registers, aerials and measured site studies](../../../geography/fieldwork/joshua-tree/camps/README.md)

PARKBOUND is a miniature interpretation for play. These locations and surfaces are unsuitable for directions, route access, reservations or current operating information. In particular, driving off roads and on paths is a game mechanic.

## What the map means

We used the [park maps](https://www.nps.gov/jotr/planyourvisit/maps.htm), [campground pages](https://www.nps.gov/jotr/planyourvisit/campgrounds.htm), NPS inventories, park photo galleries and individual Recreation.gov site photographs to identify loops, service areas and common equipment. [Regional data sources](sources.md) include the NPS road network, 2022 aerials and USGS 3DEP. The high-resolution reference here is 2017 laser coverage. Aerials and field images sometimes postdate the survey by years.

Our working grid is NAD83 UTM 11N. In metres, east is 576500 + x, north is 3764100 − z. Positive rotations turn a model's X axis toward positive Z. Use world metres here, before kart scale. For a rock sheet the Y reference is absolute elevation. Keep ground contact, visible mesh and the two camera queries together when adjusting a placement.

Each area has its own references and exceptions. The 517 locations in this inventory include groups, a host slot and a bike cluster. They describe the game layout. They are not a count of individually reservable campsites.

| Camp | Drawn areas | Reference and distinguishing features |
|---|---:|---|
| [Hidden Valley](https://www.nps.gov/jotr/planyourvisit/hidden-valley-campground.htm) | 44 | The plan skips 4. [Table, ring and pedestal](https://www.flickr.com/photos/joshuatreenp/24976467573). Follow the pockets around the rock faces. |
| [Belle](https://www.nps.gov/jotr/planyourvisit/belle-campground.htm) | 18 | [Slab table and two separate fire fixtures](https://www.flickr.com/photos/joshuatreenp/12619604945). The outer loop continues through 18. The leaning cap and the kiosk are separate features on the paved approach. |
| [White Tank](https://www.nps.gov/jotr/planyourvisit/white-tank-campground.htm) | 15 | [Separate grill](https://www.flickr.com/photos/joshuatreenp/24857861523) and [recycling pull-in](https://www.flickr.com/photos/joshuatreenp/25117119329). The asphalt ends at the split. |
| [Ryan](https://irma.nps.gov/DataStore/Reference/Profile/2297063) | 32 | [Table plaques and short posts](https://www.flickr.com/photos/joshuatreenp/25118362559). Include the bicycle area. |
| [Black Rock](https://www.nps.gov/jotr/planyourvisit/black-rock-campground.htm) | 99 | [Pale markers and low grates](https://npgallery.nps.gov/AssetDetail/38d68631-eb20-4642-8574-a149547751e1). The separate common horse yard has no individual numbered drives. |
| [Indian Cove](https://irma.nps.gov/DataStore/Reference/Profile/2297129) | 114 | Includes groups. Distinct east and west loops, triangular registration board, granite-walled amphitheater and a long, sandy approach. |
| [Cottonwood](https://www.nps.gov/jotr/planyourvisit/cottonwood-campground.htm) | 65 | Two loops and three group areas. [Junction](https://www.flickr.com/photos/joshuatreenp/52389050790), [registration](https://www.flickr.com/photos/joshuatreenp/12750679234), [service loop](https://www.flickr.com/photos/joshuatreenp/12750719804), [62 individual pads](#cottonwood-reservation-loops), shaded group areas and swing grates. |
| [Sheep Pass](https://irma.nps.gov/DataStore/Reference/Profile/2297128) | 6 | Existing group sites, rounded signs, multiple tables and large grills. Separate rings. |
| [Jumbo Rocks](https://irma.nps.gov/DataStore/Reference/Profile/2297065) | 124 | [Skull Rock trail and campground](#jumbo-rocks-and-the-skull-rock-trail). Use the post for arrival and the table for the label. |

## Trying a particular site

The **Joshua Tree** starting point list and park map have ten tent markers, including the common horse yard. The two Hidden Valley starts have different roles. **Hidden Valley** opens the original trail, while **Hidden Valley Campground** starts at the road fork. At whole-park scale the map hides closely spaced tents until you select one or zoom in.

At about one pixel per metre, small brown site labels appear. Zoom another step to separate neighbours. Choose a number with a click, tap, or the controller crosshair. **Go here** lands on the road or pull-in facing the site. Numbers follow the modeled clearings, including the separate Sheep Pass group and Jumbo Rocks layers. A shared approach may serve several camps. These labels describe the game and are unsuitable for finding a reservation in the park.

## Confidence and field checks

A booking number alone does not locate the table. We matched each plan to road bends, compared clearings to aerials, then checked elevations, slope and shadows in the point returns. Many small items are estimates. Adjacent numbers can be offset by a parking stall or two. A roof or a distinctive fin usually gives a better position than a picnic table. Compare the [park mobility guide](https://www.nps.gov/jotr/planyourvisit/physical-mobility.htm) with current galleries before interpreting recent work. We retained the character of each site while making space for karts.

- `runtime/camp-map.js` holds the seven newer sets of positions, one row per site. Group tables and canopies have extra positions in `camp-services.js`. Sheep Pass is in `heritage.js`. Jumbo Rocks uses [`plots.py`](skull/src/plots.py). The older paper map supplies ordering and some service fixtures.
- `camp-*.js`, `programs.js` and `desks.js` use local hand drawings. Above-ground silhouettes come from individual models. The cut below a formation removes the rounded terrain hump where the survey averaged rocks into the ground.
- `campgrounds.py`, `facilities.py`, `programs.py`, `desks.py`, `park_signs.py` and `tors.py` supply furniture, signs, utilities, structures and extra granite forms. Regenerate the Joshua Tree kit when changing any mesh. The builder derives tyre support from the same high-detail granite meshes.

### Jumbo Rocks and the Skull Rock trail

[Research and confidence](../../../geography/fieldwork/joshua-tree/camps/jumbo.md) · [Source models](skull/art/) · [Export the complete insert](../inspection.md#the-complete-skull-rock-and-jumbo-rocks-insert)

The campground is part of the detailed Skull Rock layer. There are two places to check after an edit.

1. The [atlas](skull/src/plots.py) supplies the corrected lanes, numbered table positions and roadside post positions to `JOTR-region`. In `jumboRoads` each entry contains the NPS ID, source vertex count, first X and Z, flattened corrected XZ pairs, and final X and Z. [The map](../runtime/camp-roads.js) matches both ends and the count. Branches 47 and 48 share their start and count. Match each road exactly once. The game places the kart near the post and aims it toward the table.
2. [The local route](skull/src/journey.py) uses the same 25 traces for about 2.32 km of campground lanes. Each centreline is softened for steering. `course.campIds` links those map strokes back to the original NPS IDs. [Ground shaping](skull/src/courtyard.py) keeps the 60 parking outlines independent of through-lane widths. Compare both sides of the sandy turnout at 118, the painted bay at 122 and the steps across the road from the amphitheater.

[Fixtures](skull/src/fittings.py) place all 124 tables, rings, grills and markers, the registration area, ten restroom buildings and the amphitheater with 26 separate concrete seats. The roof records are in geographic order. Only the JR10 label has been tied to the individual building. [Flora](skull/art/jumbo.flora) controls the plants that frame specific views. [The saddle](skull/art/saddle.stones) includes the perched rock south of 18. The boulder tops are metres above 1316 m, while the field records use absolute elevations. Dressings and temporary camps represent possible scenes.

For edits to lettering or diagrams, run `src/wayfinding.py` in the isolated formation build with its survey and Cairo available, then review and update `skull/paint/signs.png`. The normal bake reads the saved sign atlas. Rebuild both `JOTR-skull` and `JOTR-region` if a site, fitting or trace moves. [The clearance test](../tests/jumbo.mjs) checks every table, approach, through lane and site map stroke against the packaged contact surface. It also probes the north steps, stage walk and restroom path.

### Belle

All 18 picnic-table centres and axes were matched to separate clusters of
USGS lidar returns, then associated with the [park site diagram](https://www.nps.gov/jotr/planyourvisit/images/Belle_Campground-01.jpg).
The three pale stones, the larger isolated boulder, the grill and the tree
behind 15 are especially good checks on the direction of the view. The
two blades seen on approach to 18 stand behind a single stepped shoulder
when seen from 15. Both views share the same ledges and tyre contacts.
The road switches from asphalt to sand just inside the western loop.
The extent of the gravel at each bay, the unobserved fire hardware, the
inscriptions at the registration board and the small plants are estimates.
The small sign at registration has no readable copy in this version.

| NPS reference | Estimated camera X, Z, elevation in metres | Bearing, pitch, horizontal field of view |
|---|---|---|
| [01](https://www.flickr.com/photos/joshuatreenp/25094671890) | 13932.07, 1284.34, 1180.81 | 287.29°, 5.31°, 75.06° |
| [09](https://www.flickr.com/photos/joshuatreenp/24759622314) | 14047.73, 1386.31, 1178.74 | 293.25°, 5.51°, 67.40° |
| [18](https://www.flickr.com/photos/joshuatreenp/24759585324) | 14189.70, 1324.09, 1175.60 | 341.57°, 0.27°, 81.56° |
| [15a](https://www.flickr.com/photos/joshuatreenp/12619569495) | 14135.54, 1270.87, 1174.88 | 97.60°, 2.20°, 69.19° |
| [15b](https://www.flickr.com/photos/joshuatreenp/12619988814) | 14137.69, 1258.37, 1174.70 | 133.06°, 6.19°, 51.98° |
| [15c](https://www.flickr.com/photos/joshuatreenp/24763481973) | 14138.53, 1258.98, 1174.59 | 148.04°, 9.68°, 65.63° |

### Ryan

The [cultural landscape inventory](https://irma.nps.gov/DataStore/Reference/Profile/2297063)
records the two dark steel hitch rails, three open vehicle gates, bicycle
stand, four-slat board and the trail fences. Gate positions south of the
fork and the short footpaths from the parking area are approximate.
The [bicycle area](https://www.nps.gov/jotr/planyourvisit/mountain-biking.htm)
has one shared fire ring. The bicycle marker identifies 32 as a whole.
The four other slab returns around that spur have no assigned numbers.
The small sign uses an illustrated bicycle in place of unreadable copy.

| Inventory photograph | Estimated camera X, Z, elevation in metres | Bearing, pitch, horizontal field of view |
|---|---|---|
| 2, the fork | 1555.90, 3453.81, 1316.33 | 214.97°, −0.83°, 65.39° |
| 4, hitch rails | 1529.35, 3472.67, 1316.42 | 285.15°, −4.43°, 66.13° |
| 5, the bike spur | 1519.87, 3474.51, 1316.50 | 169.39°, 5.16°, 68.13° |

The north and east sides of the blade share the same small summit
at 1325.54 m. The three granite blocks behind the bicycle stand are
tied to returns in the survey. The bar itself is a photo estimate.

The main loop uses 31 tabletop matches from the USGS California Gaps
B23 survey. The numbers follow the map and the sight lines in the
[reservation photos](https://www.recreation.gov/camping/campsites/10056210).
The table at 14 has an incomplete return. A table and a place on the
historical map do not establish that 31 is currently bookable. Small
post, ring, grill, shrub and parking outlines are hand estimates except
where supported by a second view or a distinct cluster of returns.
The slab face at [9](https://www.recreation.gov/camping/campsites/10056216)
uses three overlapping views, with a fourth from [10](https://www.recreation.gov/camping/campsites/10056217).
The named crests are surface samples on the two rock islands. The checks
sample the actual driving mesh at each given horizontal coordinate.
The 29 cm tolerance applies to those 17 ties only. It does not measure
whole-rock accuracy or claim survey precision between points.

The two printed pages on the Ryan Ranch trail use original exhibit
photography by Joshua Tree National Park. Their source records are
[We Have Contact](https://commons.wikimedia.org/wiki/File:Joshua_Tree_Wayside_circa_early_2000s_-_We_Have_Contact_(32666692577).jpg)
and [Ryan Ranch](https://commons.wikimedia.org/wiki/File:Joshua_Tree_Wayside_circa_early_2000s_-_Ryan_Ranch_(33731890138).jpg).
Both are marked public domain by the NPS source. The texture in
`skull/paint/field-notes.jpg` packs the two pages with margins. Divide
a 1280 × 1792 reference sheet into 704 and 1088 pixel bands. Use the
1280 × 960 first frame from y=96 and the 1536 × 1152 second frame
from x=128, y=16. Downsample the sheet to 960 × 1344. The four UV
corners on each mesh select the print inside the original frame. The
hardware, feet, frame, lean, contact and shadows are 3D. Positions come
from the landscape inventory, aerials, [approach view](https://www.flickr.com/photos/joshuatreenp/25576055546)
and the access trail. Treat these as historical exhibits.

### Indian Cove walk-ins and the inner wall

Registration pins vary in meaning. A pin might describe the mouth of a
spur, a parking bay or a site under the wall. Here the models use the
closest plausible set of three flat surfaces (table and seats) in the
2017 USGS survey, checked against the [NPS cultural landscape
inventory](https://irma.nps.gov/DataStore/Reference/Profile/2297129),
2022 NAIP and the [walk-in listing](https://www.recreation.gov/camping/campsites/3620).
The 90 revisions cover 4–22, 64 candidates in the next four loops,
the six southern walk-ins and the 13th group clearing. The footprints
and orientations are evidence for the furniture. Some assignments to
numbers are tentative. At the last two walk-ins the tables are nearly
80 m from the road. Their numbers stay at parking, off the tables,
until confirmed. Other pieces and their offsets are interpretations.
Follow the crooked sandy approaches past 96, or turn in at 23 and 31
to see where the individual stones step around the picnic furniture.

The [ochre alcove at 4](https://www.recreation.gov/camping/campsites/3513)
is across the lane from the [sloping slab at 5](https://www.recreation.gov/camping/campsites/3514).
The table orientations, grill positions and shadowed chimneys in these two views
distinguish the numbers. Use the paired views from the group area to check
the narrow pedestal from both sides. Leave the foreground open between it
and the post. Roads and placement of brush are idealised for play.

| Reference frame | Camera east, south, elevation (m) | Heading, pitch, horizontal FOV |
| --- | --- | --- |
| Group 13 out | 513.53, −9128.37, 999.83 | 313.25°, —, 55° |
| Group 13 back | 482.18, −9156.07, 999.68 | 136.52°, —, 59.5° |
| Site 4 | 1421.96, −8675.25, 969.42 | 31.17°, +6.32°, 64.94° |
| Site 5 | 1430.36, −8666.85, 969.18 | 268.27°, −3.57°, 83.12° |
| [Site 6](https://www.recreation.gov/camping/campsites/3515) | 1470.40, −8677.69, 966.75 | 23.78°, +0.79°, 84.29° |
| [Site 7](https://www.recreation.gov/camping/campsites/3518) | 1510.90, −8678.68, 964.59 | 335.73°, +5.10°, 93.42° |

These are reconstructed viewpoints. They are not camera metadata. Beyond
the [leaning pair at 21](https://www.recreation.gov/camping/campsites/3528)
and the isolated blade at 15, try a view across the dirt from the two
sites at the northeast turn, then look back west. The rock face beyond
the low wall is the far side of the wash. The fire rings, posts and
shrubs beside the tables are estimated, even when visible in photographs.

### Hidden Valley loop

Follow the numbering in the [campground diagram](https://www.nps.gov/jotr/planyourvisit/images/Hidden_Valley_Campground_no_frame_v2-01.jpg).
The park shows 1–3 and 5–45. Keep the gap in the labels. The west fork
and loop follow the centre of the 2017 pavement returns, joined to the
park's roads on the sandy side. The entry to 13 stays at the bend.
The table stands another 33 m into the rocks.

The triplets in the laser returns locate the tables confidently at
1, 2, 7, 11–13, 19, 20, 23, 24, 28, 29, 31, 38 and 40–43. The footprint
beside 29 is probably 30. Numbers remain provisional for the pairs
near 5 and 6, the group on the west side from 25 to 27, and the east
wall at 33–37. These are a selection of measured slabs in photograph
and road order. The end of the east loop at 45 uses the tabletop in
[two](https://www.flickr.com/photos/joshuatreenp/24976484343)
[views](https://www.flickr.com/photos/joshuatreenp/25510579661).
Elsewhere keep the approximate layout until the reference is stronger.
The grill, ring and post at 43 line up from two angles. Most of the
smaller furnishings at the other sites are interpreted.

Use the [fork](https://www.flickr.com/photos/joshuatreenp/24976535703)
and [one-way sign](https://www.flickr.com/photos/joshuatreenp/25484639932)
to find the long split tower to the east, the open chimney near 29
and the north fin in the distance. At the
[Joshua tree](https://www.flickr.com/photos/joshuatreenp/25307513040)
the older roadway line crosses the pitch entrances. Trace the bright
strip on the aerial to the outside of the bend. Check the sightline
from east 577573.10, north 3764387.81, eye height 1281.52 m,
bearing 222.88°. The tree should be on the left. From
[43](https://www.flickr.com/photos/joshuatreenp/24972715434)
the stepped shoulders open into the middle valley. The
[reverse view](https://www.flickr.com/photos/joshuatreenp/24972808814)
shows where the crown is split. At 45 the canopy shades the slab.
The stones use hand-drawn joints, base planes and inferred overhangs.
The height tests apply only at the 36 named points, not to every face.

The station now has two separate prints. The
[welcome map](https://npgallery.nps.gov/AssetDetail/0bf22f67-55e7-400e-8d5a-cd3546a4c6d0)
and [notices](https://npgallery.nps.gov/AssetDetail/ccfa5303-d7f9-4aa2-9928-6c1c81a3ff54)
are NPS photographs, marked public domain in NPGallery. The map under
the shingle roof uses 352 × 528 at (1312,616) on the 2000 × 1333 frame.
The freestanding board uses 1088 × 544 at (1376,912) on the 2592 × 1944
frame. The 1440 × 1920 sheet keeps Ryan at the top left and adds these
two prints at (1008,32) and (0,1360). Treat notices as historic artwork.
The newer [call box](https://www.nps.gov/places/emergency-phone-hidden-valley-campground.htm)
follows NPS/Donovan Smith. It is scenery. Its position north of the
restroom is estimated to about 1.5 m. The older box is omitted.

### White Tank

The [site diagram](https://www.nps.gov/jotr/planyourvisit/images/WhiteTank_Campground_reformatted-01.jpg) establishes the order of the sites. Fourteen table centers and rotations use separate clusters of high returns, including the isolated table 42 m beyond the road at 4. The position of 11 is provisional. The fire rings, posts, access clearings, understory and the small rocks are interpretations except where they can be matched independently. The sandy gap in the boulders leads to 4. Only the pull-in has road material.

Three useful checks on the model, in the local grid relative to UTM 11N E576500 N3764100. Listed heights are absolute. The camera poses are estimates fitted to the photos. An image in the game may be cropped vertically.

| Reference | Camera x, z, height in metres | Bearing, pitch, horizontal FOV | Landmarks to compare |
| --- | --- | --- | --- |
| [NPS, across 12](https://www.flickr.com/photos/joshuatreenp/12619381275) | 14221.37, 3070.39, 1171.41 | 129.88°, −0.92°, 13.94° | The far blade above 4, shoulder at 8, three knuckles and the split stone with its small cap. The apparent wall spans 140 m in depth. |
| [NPS, 6](https://www.flickr.com/photos/joshuatreenp/12619347665) | 14340.43, 3227.13, 1162.85 | 93.78°, +5.03°, 58.83° | Overhanging stone, tapering fin, pair of right shoulders. Grill to the right of the table. Separate ring farther right. |
| [NPS / Hannah Schwalbe, 8](https://www.flickr.com/photos/joshuatreenp/24857861523) | 14342.74, 3181.28, 1163.66 | 114.80°, −1.78°, 71.69° | Tilted grate in front of the left boulder. Pedestal and table with an apron stone on the right. The same high blade now rises behind the Joshua tree. |

The three views share the same geometry. The survey sets scale and anchors. Eight additional hand-shaped rock profiles use the same contours at all distances. The upper surface of each solid feeds the jump/landing solver. A regression test probes the eleven ridge controls and drives a kart-width corridor on the 4 approach. The van and the tents in some of the photos were visitors' belongings and are deliberately absent.

### Three neighbouring pitches at Indian Cove

The [first gallery](https://www.recreation.gov/camping/campsites/3511) shows four timber posts across the poured pad. The picnic table stands on the west side and the raised ring has its own grate in the cleft behind. The [second](https://www.recreation.gov/camping/campsites/3624) and [third galleries](https://www.recreation.gov/camping/campsites/3512) show separate grills, different orientations and different gaps between parking boulders. Check all three from the road. In the first case you should be able to drive to the table through the middle gap.

The main controls in local metres are the lip at (1349.57, −8734.35), elevation 992.07, the main rib at (1373.55, −8744.91), 990.61, and the paired summits (1430.76, −8734.63) and (1438.66, −8733.62), both just below 999. The seven fin profiles are hand modelled from survey sections and the different gallery views. Dimensions, underside detail, clefts and lower blocks are interpretations. The stone wall, furniture and painted turnouts are separately editable. The mobility guide is the reference for facility details.

### Indian Cove fork

Use C13 in the [2020 landscape inventory](https://irma.nps.gov/DataStore/Reference/Profile/2297129) to check the pair of directional signs and the long profile of the island inside the loop. Place the camera at (1315, −8785.33) about 1.7 metres above the road, aim toward (1307.11, −8778.83), tilt up 3.82° and use a 33.74° vertical field of view in 16∶9. This is a visual match, with the lens and position inferred from the image. Park lighting in game can reverse the direction of the shadows.

The work in `camp-fork.js` uses a local sheet centred at (1257, −8693), rotated −129°. The two peaks behind the closest row rise to 1012.8 and 1014.2 metres. Long diagonal sheets lead down toward a shallow runnel behind sites 35–39. Look for the stepped profile from 23, re-entrant at 31, and low shelves at 38. The nearby beds of bursage and darker twigs are art direction, not a species census. Distant ridges still use the regional relief mesh.

### Black Rock Nature Center

The [current front view](https://www.nps.gov/jotr/planyourvisit/physical-mobility.htm) establishes the painted siding, red metal roof, west approach, bins, rack and foreground trees. The [earlier NPS view](https://npgallery.nps.gov/AssetDetail/0426b7e7-37dd-4c74-9062-fa44b99ba5bb) supplies the door and window detail from the other corner. We kept the later colours. The porch reuses the carved arrowhead from the entrance work. The wall case and easel carry a small drawing of the actual road loops from the [park plan](https://www.nps.gov/jotr/planyourvisit/images/BlackRockCampground2024_web.jpg).

* Place the main roof at (−20275.59, −6352.65), with the long axis 5° clockwise from east. The roof spans 33.84 × 11.35 metres. The ridge reaches 1233.62 m. At each resolution test each half of the cross gable on both sides of the valley.
* Step down from the 1229.17 m porch to the asphalt near 1228.09 m. The central rail divides the approach. Two kart paths remain clear either side. Facing the entrance, look for separate glazing, lamp, board courses, roof seams, lean-back cases and a short west return.
* Ten measured tree masses anchor this parking area. Heights and footprints come from the survey. Branches, the rear service doors, window dressing and details inside the paper displays are artistic interpretations. Reflections use two local bands of tree silhouettes drawn from the same Joshua meshes as the lot. They shift independently of the glass as you move and approximate the scene beyond the lot.
* The route between the tree islands sits slightly south of the mapped line at the centre of the lot. The sloping aisle and stall markings are drawn to suit the aerial.

## Regression checks

Run `node web/gpu/tests/terrain.mjs /path/to/game/gpu` with a freshly built game. The campground tests are part of this suite. They also run with `QUICK=1 CAMPS=1`. The tests build real terrain pages, check lane widths and crossfalls, inspect marker and fixture IDs, sample uphill approaches, inspect amphitheater benches and paths, and compare stone feet with the underlying ground or a second supporting stone. A clear path is evidence about the game, not a statement about real access.

### Black Rock Canyon Road

Approach the campground at 34.076006, −116.387975. Look south along
the inbound side from the north split. The two signposts are 1.35 m
apart. The arm of the mailbox, reflector and yellow stakes should be
visible in front of the weathered rail. Behind the sign, the young tree
has three heads and a broken branch. The [NPS entrance photograph](https://npgallery.nps.gov/AssetDetail/257b8369-4fa2-43ae-acde-d649464600f3)
and 2017 returns inform the composition. The fork is taller than the
returns suggest to keep the crowns above the sign at kart height.
Small posts, rail ends, plants and cobbles are art placements. On the
outbound side, the short strip of road beyond the boundary follows
the 2022 aerial. The park's playable boundary is unchanged.

The [wildlife sign](https://npgallery.nps.gov/AssetDetail/60ca2004-cf74-4839-b068-9fcb95334b41)
lines up with seven isolated returns. Locations of the registration board,
15 mph plaque and [fuelwood notice](https://npgallery.nps.gov/AssetDetail/2ec7e2e6-963a-4376-99f3-ecda5d3e09be)
are approximate. All depict a visit in the 2016–23 period. The fee strip
is omitted. At the [California Riding and Hiking Trail](https://npgallery.nps.gov/AssetDetail/aebef48a-58d0-45b6-849f-4777f346b5c7)
the two posts support a tiny folded roof. The card on the board is
drawn from the game's NPS trail data and deliberately simplified. Pass
to its right between the small post and the brush.

### Inside Black Rock

The four comfort buildings have individual ridge heights, eave lines
and footprints. The long west block is aligned to the [NPS photograph
of the doors and two Joshua trees](https://npgallery.nps.gov/AssetDetail/5c4da912-b78d-45cc-847b-10533d3f2fd0).
The east gable is visible behind [site 92](https://www.recreation.gov/camping/campsites/3516).
The upper block follows the [three-door view](https://www.recreation.gov/camping/campsites/3713).
The fourth uses the matched roof with inferred siding and entrances.
These are exterior shells. Roof spans, pitches and both mesh resolutions
are checked against the packed triangles.

The drive-through island uses a stepped concrete drain, two different
wash posts and a service cabinet. Follow the [pair of picnic signs](https://commons.wikimedia.org/wiki/File:Picnic_Sign_at_Black_Rock_Campground_(24762419022).jpg)
off the paved lane to the small gravel turnout. The [accessible spur at
61](https://www.recreation.gov/camping/campsites/3735) is paved. Light
concrete slabs and cantilevered seats follow that photograph and views
from [62](https://www.recreation.gov/camping/campsites/3656) and
[63](https://www.recreation.gov/camping/campsites/3702). The apron edges,
smaller pipes, shrub spacings and iron rings are photo estimates.

### Black Rock Horse Camp

The [campground gallery](https://www.recreation.gov/camping/campgrounds/234723)
shows a shared sand yard, two striped posts and a low pair of timber
rails. The middle three tables and rails match the 2017 lidar. Positions
of the fireboxes are estimated. Of the perimeter tables, the pair facing
the middle hitch and the seat near the northeast brush are less certain.
The secondary notice is reduced to visible strokes. The loose chain stops
at the end of the gate. There is no collision wall across the opening.
The striations in the gravel are an approximation of trailer tracks in
the gallery. The twenty reservation points do not describe separate bays.

### Black Rock plots

The [field sheet](black-rock.md) records 94 candidates. The 61–63 tables retain slight offsets to fit the handmade concrete pads. Take the view just uphill from site 85 at (−20103.31, −6404.12) with an eye height of 1.43 m, bearing 231.84°, tilt −14.17°, horizontal field of view 84.9°. Move to (−20101.02, −6400.28), eye height 1.48 m, bearing 272.1°, tilt −4.62°, horizontal field 59.28°. The two gallery shots labelled [85](https://www.recreation.gov/camping/campsites/3665) and [87](https://www.recreation.gov/camping/campsites/3492) both line up with the same yucca, table, parking cut and road bend. We treated those as one place. The second table farther northeast has a tentative number.

The [fallen tree](https://www.recreation.gov/camping/campsites/3651) at 70 belongs to the period of the photo. Its length and resting direction are estimated. The [view from 90](https://www.recreation.gov/camping/campsites/3666) looks southwest past the three nearby trunks toward the bins and roof. Four new upright Joshua profiles, Spanish dagger and multiple stems of brush are placed separately from the survey crown clusters. Trunks and leaves are sculpted interpretations. Roadside clearances take priority over the width of foliage.

The [Sites 21–30 sign](https://npgallery.nps.gov/AssetDetail/d4bf85b9-816b-4167-9793-7148a570f447)
stands at the fork below 21. Compare at (−20346.24, −6348.91), bearing 223.66°.
Its location and viewing angle are approximate. The [view east from
2](https://www.recreation.gov/camping/campsites/3690) shows the paired
service doors, quite different from the long public side of the building.
Stand near (−20322.06, −6422.02) and look along 106°. Check [32](https://www.recreation.gov/camping/campsites/3671)
and [48](https://www.recreation.gov/camping/campsites/3725) for the tall
drums with grates tipped against the rim. At [53](https://www.recreation.gov/camping/campsites/3659)
look toward the table from (−20234.89, −6232.23) bearing 252°. Compare
the trunk and the two little pale rocks to the left of the firebox.
The single stop at [57](https://www.recreation.gov/camping/campsites/3700)
rests on the far side of the grate. The extent of compacted gravel, the
shape of the pull-throughs, fixture bearings and water points are inferred.

### Cottonwood reservation loops

The [62-site study](../../../geography/fieldwork/joshua-tree/camps/cottonwood.md)
ties the table positions to the park plan, 2017 survey, aerials and photos.
The three group sites have separate controls below. Keep the [numbered
sites](../runtime/camp-map.js), [asphalt and grades](../runtime/cottonwood.js),
[shrubs](../runtime/camp-wash.js), [approaches](../runtime/camp-services.js)
and [generated models](cottonwood.py) together.

Use B8 and B10 as a shared clearing, A17 for the yucca and distant gable,
and B20 for the reverse through the table toward the fire ring. A13, A22
and B21 are management records. Only the A22 pad is identified as Host.
These three have tables but no confirmed number posts or fire rings.
There are 59 numbered markers and 59 steel rings. Unconfirmed placements
around confirmed tables are interpretations. Do not use these to infer
new survey points.

The tests check both levels of the plank and bench profiles, the hollow
rim and extended grate, the three management records, map positions,
road entrances and the absence of hand-placed brush through the
pavement or furniture. The kart can land on a tabletop, a bench or a
grate. A slender number post supplies a side contact.

### Cottonwood group camp

The three numbers are attached to the approach posts of the ramadas
pictured at [Group 1](https://www.recreation.gov/camping/campsites/3510),
[Group 2](https://www.recreation.gov/camping/campsites/3504) and
[Group 3](https://www.recreation.gov/camping/campsites/3505).
They are south to north. The map targets their roofs. The kart arrives
at the shared parking lane. The clear trail past the reservation board
is sand. Two narrow concrete walks connect the other shelters to
opposite ends of the comfort station.

For a comparison with the [park view across the tables](https://www.flickr.com/photos/joshuatreenp/12750262975),
look northeast from (33258.49, 29799.13) at bearing 28.84° and
3.30 m above the sand. The sign at lower left in that image is a photo
inset. The blue riser, low ring and roof beyond it are separate objects.
The same building turns its long east wall toward
[the south entrance view](https://www.flickr.com/photos/joshuatreenp/12750436333)
from (33302.88, 29763.61). Each eave follows its own measured bearing.

The ten roof footprints and heights are from the USGS point cloud.
Only the three frontal views establish the numbers. The overhead
survey hides the seating. Seven tables are matched or inferred from
views of the numbered shelters. The other fifteen, the far door,
concealed fixtures, individual plants and gaps in the paths are
interpretations. The fine wire guards are passable. Post, table
and roof contacts use separate heights. The tests cast rays through
both levels of detail of the shade and tiled roofs.
