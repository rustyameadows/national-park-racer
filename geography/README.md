# Hidden Valley survey and race geometry

[Park workflow](../docs/park-terrain.md) · [Field studies](fieldwork/README.md) · [Regional surveys](regions/README.md) · [Race routes](tour/README.md) · [Original Explore areas](explore/README.md)

PARKBOUND uses the closed part of the [National Park Service trail record for Hidden Valley Nature](https://mapservices.nps.gov/arcgis/rest/services/NationalDatasets/NPS_Public_Trails/FeatureServer/0/query?where=OBJECTID%3D32593&outFields=*&outSR=4326&f=geojson), Joshua Tree National Park. The public record identifies differential GPS and a Leica ground survey. Its reported accuracy is a property of the original trace. The playable world has been reshaped.

The file hidden-valley.geojson retains the source properties, with a single geometry consisting of points 0 through 386 of the second line in the original MultiLineString. Point 386 returns to the fork. The parking approach and the other short segment are excluded. The loop follows the published order counterclockwise. The park describes the [whole hike](https://www.nps.gov/thingstodo/hike-hidden-valley-trail.htm), which includes the approach. This is a hiking trail.

## Survey space

- Horizontal coordinates are NAD83 / UTM zone 11N, EPSG 26911. Heights are NAVD88 metres.
- Game space uses 1.62 units per metre. East is positive X and north is negative Z. The origin is E 576500 m, N 3764100 m, height 1270 m.
- The 2017 CA SE Fault Zone lidar project underlies the [1 m USGS 3DEP tile](https://prd-tnm.s3.amazonaws.com/StagedProducts/Elevation/1m/Projects/CA_SE_Fault_Zone_2017/TIFF/USGS_one_meter_x57y377_CA_SE_Fault_Zone_2017.tif). The mesh uses closer interpolation near the tread. Beyond the local grid, four USGS one-arc-second tiles supply terrain extending 32.256 km in each direction. Source windows, checksums for the regional samples and ring spacings are in the JSON files.
- [USDA NAIP via The National Map](https://imagery.nationalmap.gov/arcgis/rest/services/USGSNAIPImagery/ImageServer) supplied four-band aerial imagery. Normalized red and near-infrared differences guide vegetation patches. Surveyed relief, slopes and bare areas in the aerial guide the larger rock piles. Individual stones, fractures, tree species, heights and bloom are inferred. See ../references.md for the photographs.

## Race line

Each CSV row has game station d, projected E and N, surface height h in metres and original trail station gps_m. The main road smooths the 1,366.84 m trace to a 1,315.54 m three-dimensional racing line. Planar samples average 0.44 m from the source path. The maximum sampled offset is about 4 m in that direction. These figures exclude the two game branches. The 7.93 m deck includes both shoulders. The cut, fill, banking, props and racing lines are artistic changes.

The sand lane uses stations 538–690 m. The wind lane occupies stations 895–1002 m and lifts off between 926 and 969 m. Their d and gps_m data correspond to simultaneous progress on the main circuit. Their h values precede final merge banking and ramp lift. The terrain generator writes the actual airborne path to jump.dat. A local distance ratio converts kart speed to common station progress. Sector names are game cues.

## Optional rebuild

All outputs for play are included in the project root. Rebuilding uses Python 3, NumPy, SciPy, Pillow, GDAL and PROJ. The supplied C bindings target Linux libgdal.so.39 and libproj.so.25. Adjust library names on other systems.

1. Use the USGS link from dem/hidden.json for dem/local.tif. Save the four listed GeoTIFFs in far/sources.json as far/n35w117.tif, far/n35w116.tif, far/n34w117.tif and far/n34w116.tif. Save the four four-band TIFF responses from ortho/naip.json in order as ortho/naip00.tif, ortho/naip01.tif, ortho/naip10.tif and ortho/naip11.tif. Remote imagery and current elevation tiles may change.
2. Run the following from this directory in a working copy. The scripts replace derived project data.

```sh
python3 prepare.py
python3 trace.py
python3 lighting.py
python3 terrain.py
python3 rocks.py
python3 trees.py
python3 far/build.py
```

3. Review both racing lines over the orthophoto. Check clearances through the opening turn, the north hook, the two merges and the wind arc before a new export.
