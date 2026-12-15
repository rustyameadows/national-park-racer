# Hall of Mosses · Olympic National Park

The guide follows the mapped clockwise loop above Taft Creek. Free drive and walking extend around it into a 1,920 m square, including the mapped [Spruce Nature Trail](https://www.nps.gov/places/000/spruce-nature-trail.htm), part of the Hoh River Trail, Hoh Road and the campground loops. The [National Park Service trail description](https://www.nps.gov/places/000/hall-of-mosses-trailhead.htm) describes a walk from the parking area. Its Taft Creek footbridge and the approach lie outside this loop. The path is a hiking trail. The experience covers a portion of that walk and gives no navigation advice.

The [archived route and source query](../tour/routes/OLYM.json) identify feature 2795730 in the USGS National Map trails layer. The [closed geometry](../tour/routes/OLYM.geojson) measures 1,106 m after projection into WGS 84 / UTM zone 10N. Heights follow the 2 m USGS 3DEP grid. The [raster metadata](../tour/terrain/OLYM/info.json) includes the coordinate conventions and requests for 3DEP and USDA NAIP. Elevations, slopes at individual footsteps and the positions of individual plants are approximate. The terrain grid cannot resolve stair treads or small roots.

## What the camera shows

Distances below start at the first loop vertex in the source geometry. The driver remains on this line during the Maple Grove view.

| Station | Subject | Basis for the view |
| ---: | --- | --- |
| 106 m | Sword fern | The [NPS forest guide](https://www.nps.gov/olym/learn/nature/temperate-rain-forests.htm) lists sword fern in the understory. The close view of a representative plant uses a divided frond, alternating leaflets, a small forward lobe and a pointed tip based on the [US Forest Service guide, Polystichum munitum](https://research.fs.usda.gov/treesearch/3075). |
| 260 m | Maple Grove | The NPS trail description puts the fenced side path about 835 ft along the loop from the junction. The [mapped spur entrance](https://www.trailforks.com/trails/maple-grove-530715/) at 47.86322, −123.93348 is within 1 m of this stop on the published line. The camera uses the approximate [grove waypoint](https://myhikes.org/trails/hall-of-mosses-trail) at 47.863644, −123.933731. The fence, fern bed and moss-laden bigleaf maples follow the [NPS photograph by E. Goode](https://www.nps.gov/places/000/maple-grove-off-the-hall-of-mosses-trail.htm). |
| 325 m | Mossy arch | NPS identifies the arch. The [June 2025 walk description](https://myhikes.org/trails/hall-of-mosses-trail) places it between the spur and the climb. The Explore scene narrows the race model and moves it into this reach. The exact tree position is unverified. |
| 562 m | Rain forest canopy | From the elevated eastern return, look up through broadleaf crowns and conifers. The [NPS forest guide](https://www.nps.gov/olym/learn/nature/temperate-rain-forests.htm) explains temperature moderation under the canopy and the role of epiphytes. |
| 750 m | Nurse logs | The NPS trail description identifies fallen trees and nurse log examples on the return. Seedlings on a fallen trunk illustrate how these communities start. The particular log is a reconstruction. |

The Maple Grove coordinates are secondary observations. The straight-line separation is about 51 m. The NPS gives the length along the side path as 200 ft, about 61 m. The source polyline omits this spur, so the view switches to the grove without tracing an invented path. The model shows representative trunks, hanging moss and a split rail. The camera bearing and individual tree positions are artistic estimates.

## Rebuilding the understory

Run `python3 -B geography/explore/olym_build.py` from the game root with NumPy and libPROJ. It writes `explore/olym.dat`, a sequence of seven little-endian floats per anchor. Each row holds XYZ in game space, relative size, canopy cover weight, red-band brightness and a seeded variation value.

For the 5,982 additional plant groups, the builder samples 3DEP ground heights and uses the difference between NAIP near-infrared and red reflectance, divided by their sum, to vary density. Aerial imagery mainly sees the canopy here. Ferns, red huckleberry and wood sorrel are representative of [Olympic’s temperate forests](https://www.nps.gov/olym/learn/nature/temperate-rain-forests.htm). The imagery does not identify species or the exact positions of plants underneath the canopy. The anchors use a fixed seed and preserve clearance around each segment of the federal trace.


## Taft Creek approach

The [NPS description of the approach](https://www.nps.gov/places/000/hall-of-mosses-trailhead.htm) gives a 30 ft span across Taft Creek. We place a roughly 9.15 m timber crossing at the low point on [archived feature 2795731](OLYM-connections.json), approximately from (−131.57, 163.42) to (−127.28, 155.33) relative to the map origin. This placement follows the survey and the elevation trough. The handrails, construction, precise endpoints and amount of water are illustrative. The game smooths the ends for wheels. A grade fitted along the surveyed climb accounts for the narrow footpath where the coarse survey otherwise gives a cross-slope too steep to traverse. This addition is outside the automatic loop.
