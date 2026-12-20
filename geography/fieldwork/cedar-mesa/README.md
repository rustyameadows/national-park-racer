# Cedar Mesa and Valley of the Gods

[Location sources](views.json) · [Selected road measurements](roads.json) · [Pinned raster windows](rasters.json) · [Launch compositions](cameras.json) · [Build tools](../../../web/gpu/parks/cedar/)

This Explore district joins a canyon overlook, a descent on the face of the mesa and the red dirt road below it. The playable envelope covers 188.2 km². It is a game boundary drawn around the experience. It does not describe land ownership, public access, trail status or permitted driving.

## What we measured

* The local map uses NAD83 / UTM zone 12N (EPSG 26912). Easting is 594000 + x, northing is 4126000 − z. A ground elevation in metres minus 1500 is local y. Scale all three axes by 1.62 at the vertex boundary. Keep geographic and collision queries in metres.
* The road file retains the [Utah Geospatial Resource Center](https://gis.utah.gov/products/sgid/transportation/road-centerlines/) source query and original feature IDs. The authored network includes Muley Point Road, UT 261, Valley of the Gods Road, US 163 and part of UT 316. Sum of road lengths is roughly 66.7 km. The 26.3 km valley road and paved return are one continuous loop. Moki Dugway itself is a 4.35 km gravel ascent or descent with an additional paved connection below.
* Nine [USGS 3DEP](https://www.usgs.gov/3d-elevation-program/about-3dep-products-services) 1 m tiles, project UT WestEast B22, establish the heights and slope breaks. Four 1 arc-second tiles extend the view. The 2024 [NAIP survey](https://gis.utah.gov/products/sgid/aerial-photography/naip/) provides 60 cm imagery, including near infrared. The manifest records the exact files and byte ranges used. An imagery overview supplies regional cues. Native resolution is reserved for the road corridors. Sparse source files contain intentionally empty ranges.
* [BLM](https://www.blm.gov/visit/valley-gods), [San Juan County](https://www.utahscanyoncountry.com/brochures/monoliths.html), the [Moki Dugway overview](https://www.utahscanyoncountry.com/The-Moki-Dugway-Scenic-Backway-Utah-Highway-261/) and [Muley Point](https://www.nps.gov/glca/planyourvisit/muley-point.htm) informed the location, silhouette and order of the reveals. See the reference register for the views that guided the sculpt. Sign studies include the [approach](https://www.onxmaps.com/offroad/trails/us/utah/moki-dugway-ut-highway-261) and [west entry](https://www.roadtripryan.com/go/tripimage/showphoto/KbO8). Photography stays with its owners. All in-game pictures here are captures of our geometry.

## What we designed

Use the road as a camera path and check the profile from both sides. The upper descent gets short shelves and pullouts between tighter switchbacks. We moved individual apexes onto the visible bench where the vector crossed a cliff. We adjusted the lane widths for karts, smoothed the grade along each road, connected elevations at junctions and used the bridge grade over a wash instead of the channel bottom.

Twelve individual tower shells retain narrow shapes that disappear in a distance grid. The exposed shelves above Moki and the stepped ledges at Muley Point have separate cuts. The far mesh spends vertices on the skyline and the San Juan bends. The close pass uses ledge heights, hand-shaped breaks, wind wear and toppled blocks. The direction of the light and the blue distance haze keep the soil red in an open daylight view. Plant groups, individual stones, lettering, roadside objects and the surface colour are interpretations.

The road deck and footprint follow the same grade as the tyres. The contact field is a 1 m height surface. It cannot represent every overhang, and individual rock clefts do not have separate collision volumes. Verify both a ground-level turn and an aerial view before changing a shelf. The upper green sign reproduces the older “Mokee” spelling in the reference photo. The map uses Moki.

## Shared implementation

Read the four [VOGS catalogues](../../../web/gpu/bundles/README.md) together. The numbered Explore stops and surface names are in [itineraries.js](../../../web/gpu/runtime/itineraries.js). [mesa.js](../../../web/gpu/runtime/mesa.js) records directed legs and route limits. The compact journal coordinates in VOGS-walk follow the valley loop. The complete navigable network is in VOGS-region. The ten guided drives overlap by design.

For a checkout, verify the asset lock and run the [terrain test](../../../web/gpu/tests/cedar.mjs) directly against web/gpu/bundles. The [rebake instructions](../../../web/gpu/parks/cedar/README.md) are only needed when changing the source measurements or geometry.
