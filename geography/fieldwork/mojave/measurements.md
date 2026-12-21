# What is measured, fitted or authored

[Back to the three studies](README.md)

The Dec 2026 study keeps editable source geometry, author decisions and confidence together. Dates of photography, airborne collection, release and retrieval differ. Review these files with the [source catalogue](sources.json), [image register](photo-register.csv), [terrain manifest](rasters.json) and [point index](point-clouds.json).

## Grid and precision

- Horizontal metres are NAD83 UTM 11N, EPSG:26911. GeoJSON uses WGS84 longitude then latitude. LAS sources in NAD83(2011) UTM 11N retain their native numbers in this working grid. The AWS EPT data is transformed from EPSG:3857. No extra survey datum adjustment or ground-scale correction is claimed.
- Heights are orthometric metres, NAVD88. H may be negative. Do not subtract a geoid correction again. Heights in a roof ring are absolute. To compute approximate height above the local ground use `roof_H − terrain_H`. Field-control rings omit the repeated closing point.
- The suggested local frame is `x = E − E0`, `y = H − H0`, `z = N0 − N`. [Region origins](worlds.json) are optional scene references. Perform projection and origin subtraction before reducing numerical precision. Grid headings run clockwise from UTM north.
- Coordinates keep centimetre digits to preserve the shape of a fit across files. Terrain spacing is 1 m. Reconstruction error can be several metres across datasets. Source cloud density, dates, thin surfaces, oblique roofs, shadow and partial returns all limit the fit. Map geology is much coarser.

## Source grids and restore

[USGS 3DEP](https://www.usgs.gov/3d-elevation-program) provides bare-earth DEMs. The D23 project metadata gives 25 May–15 June 2023. D24 metadata gives 6 April 2024–6 September 2025. Treat these as project ranges. The terrain files were catalogued on 25 November 2024 and 8 June 2026 respectively. See [D23 sample metadata](https://thor-f5.er.usgs.gov/ngtoc/metadata/waf/elevation/1_meter/geotiff/CA_FEMALevee_D23/USGS_1M_11_x61y383_CA_FEMALevee_D23.xml) and [D24 sample metadata](https://thor-f5.er.usgs.gov/ngtoc/metadata/waf/elevation/1_meter/geotiff/CA_FEMAR9Southeast_D24/USGS_1M_11_x61y387_CA_FEMAR9Southeast_D24.xml).

| Region | In-mask 1 m centres | Terrain min–max | Terrain pinned bytes | NAIP pinned bytes |
| --- | ---: | ---: | ---: | ---: |
| Amboy | 107,308,635 | 180.337–288.513 m | 448,888,556 | 433,938,522 |
| Kelso | 252,014,333 | 452.126–945.229 m | 781,888,091 | 622,622,824 |
| Artists | 66,974,462 | −83.811–892.560 m | 437,405,744 | 284,726,327 |

- [restore.py](restore.py) reconstructs sparse COGs by exact byte intervals. Each `[start, stop, sha256]` uses an exclusive stop. Only the headers, overviews and specified blocks are recoverable. The 74 records comprise 29 height and 45 orthophoto sources. In total there are 376 disjoint intervals within files, 3,009,470,064 bytes including the optional imagery. The apparent disk size of a sparse file may be larger. If a source digest changes, retain the locked version and investigate the new survey before adopting it.
- `level0.rows` entries are `[tileRow, firstTileColumn, endTileColumnExclusive]`. Never read missing native-resolution blocks as zero terrain. `--regional` retrieves the initial interval and the complete 4× overview. In rasterio use `overview_level=1` for that page. A 4 m sample cannot resolve a short bridge or a crest edge.
- [terrain.py](terrain.py) opens only recorded 1 m blocks. It fills each valid pixel once in `readOrder` and clips to the polygon by pixel centre. E = west + column + 0.5 and N = north − row − 0.5. Cells outside the area return NaN or −9999 on export. D23 supplies most of Amboy. D24 fills 14,259,191 cells of the southern and adjacent area. Inspect the overlap where the source changes. Keep the two surfaces independent.
- [USDA NAIP via Microsoft Planetary Computer](https://planetarycomputer.microsoft.com/api/stac/v1/collections/naip) is a separate **local visual reference only**. The collection declares proprietary terms. Capture dates were 17 May 2024 for Amboy, 2 May 2024 for Kelso, 15 June and 18 August 2024 for Artists. Native 0.6 m coverage is selective along the important alignments. The regional survey uses 2.4 m views. Twenty additional historic tile lookups in `sources.json` document small comparisons. No NAIP imagery, private photo boards or extracted texture swatches belong in a public asset bundle.

## Lines, stations and relief

[USGS transportation layers](https://carto.nationalmap.gov/arcgis/rest/services/transportation/MapServer) preserve source agencies. Use `inventory.json` to resolve the feature ID, permanent identifier where available, release and original vertex order. Usg30 and Usg32 provide the road inventories used here. Usg37 carries separate March 2026 BLM and NPS walking records. Usg38 contains rail context. Some records continue outside the frame. [San Bernardino County roads](https://maps.sbcounty.gov/gis/rest/services/AddressDataManagement/SBC_Roads/FeatureServer/0) and [Caltrans All Roads](https://caltrans-gis.dot.ca.gov/arcgis/rest/services/CHhighway/All_Roads/FeatureServer/0) are independent alignment checks. The highway, rails, walk and adapted race are different geometry.

1. `stage.json` stores original and interpreted segments together. Vertex indices are inclusive at both ends and share the seam vertex. `mapped-road` and `mapped-one-way` follow the selected inventory. `game-road-fit` is a manual corridor fit. `foot-adaptation` borrows a pedestrian alignment. `game-join` and `game-terrain` are authored game sections. Length is horizontal distance before desk rounding of E,N. `checks.json` measures nearest distance from 5 m samples and endpoints to the opposing line, both ways.
2. In `profile.csv`, `s_m` is horizontal cumulative distance in metres. Samples are 5 m apart plus the exact end. Bilinear DEM heights use the cell centres. Longitudinal ground grade uses the difference between s−10 and s+10 divided by their clipped separation. The heading uses the s−3 to s+3 chord. Crossfall uses H(right 2 m) minus H(left 2 m), divided by 4 m. Both slopes are percentages. A large number can mean a route lies against a side slope. The Amboy bridge has the only interpolated `ride_hint_H_m`, across s310 to s340.
3. [sections.py](sections.py) reconstructs transverse terrain from the rounded profile. `H0_m` is absolute. Add each `dH_Ln_m` or `dH_Rn_m` for ground n metres left or right. Across 4,520 sections, differences against the full-precision path were below 0.005 m at centre and 0.26 percentage points across 4 m. These are numerical reproduction checks only.
4. `registration.json` includes corrected pin history, local fit windows and, at Amboy, the two dry patches. A fit row stores source s, signed right shift, fitted E, fitted N and ground H. The right vector is `(cos θ, −sin θ)` where θ is the grid heading. For the Palette spur use that branch's distance from XD10. For the other windows use stage distance. Interpolate shifts on the original curve, fade each end into the unstudied sections and re-sample H after horizontal changes. The fits stop at a study edge and neither set kart width nor remove the need for collision grading.
5. In `sightlines.csv`, compare a 1.8 m eye to a target 0.25 m above terrain at 1 m intervals, excluding endpoints. XA02 uses the bridge top for the eye. Clearance below −0.5 m is blocked, below 0.25 m is close, otherwise clear. The rays ignore foliage, buildings, curvature, game edits and view frustum. They help protect the order of reveals.

## Mapping landforms

The USGS [Amboy 30 by 60 minute sheet, SIM 3109](https://pubs.usgs.gov/sim/3109/) is at 1:100,000. Within [the geodatabase](https://pubs.usgs.gov/sim/3109/sim3109_data.zip), export `amb_geo_polygon`, keeping `OBJECTID`, `PTYPE`, geometry and `Shape_Area`. Check ring winding and subtract holes, then verify projected area before extracting the IDs preserved in [worlds.json](worlds.json). Ten Amboy features form one connected area north of the sheet edge. Seven Kelso features form four components. Keep the two surrounding low sheets separate. The slash in `Qye/Qmv` indicates younger sandy cover over volcanics. A plus sign such as `Qye+Qmv` describes a lateral mixture. Consult the [legend](https://pubs.usgs.gov/sim/3109/sim3109_pamphlet.pdf) before painting geology.

The southern Amboy lobe continues past 34°30′. [GQ 1766](https://pubs.usgs.gov/gq/1766/pdf/gq1766_sheet.pdf) maps the adjoining Lead Mountain quadrangle at 1:62,500 in NAD27. Its [text](https://pubs.usgs.gov/gq/1766/pdf/gq1766_pamphlet.pdf) identifies Qba as basalt of Amboy. Five vector fill paths match that unit. The western corners of the registration are −116° and the eastern corners −115.75°, from 34.5° to 34.25°. In a 72-point SVG export the corners clockwise from NW are (101.070312, 195.738281), (1142.171875, 195.738281), (1143.613281, 1453.128906) and (99.421875, 1453.128906). Interpolate latitude with y, interpolate the two sheet sides at that latitude, and use their fractional x position for longitude. Apply the [NOAA CONUS grid](https://cdn.proj.org/us_noaa_conus.tif) before UTM 11N. This is an approximate four-corner registration of a polyconic map. Preserve the separate polygons. Uncertainty includes map scale, corner interpolation, different vintages and how the two maps classify the edge.

The authored envelopes retain substantial ground outside each mapped material. Amboy uses a nominal 425 m shoulder, a village and highway window, and an additional ~475 m buffer around the southern units. Kelso begins with ~490 m around the dune units and ~185 m around the lower sheets. Artists holds the lower basin, cuts, drains and an eastern ridge. Smoothing is only for these outer game boundaries. It never smooths the geologic contacts or the measured terrain.

## Laser studies

[points.py](points.py) checks the files in [point-clouds.json](point-clouds.json) before exporting source clips. Individual files link the original USGS asset, digest, capture record and where available the TNM identifiers. The Amboy study uses D23 EPT tiles from [USGS on AWS](https://usgs-lidar-public.s3.amazonaws.com/CA_FEMALevee_2_D23/ept.json) plus original TNM tiles. Kelso and Artists use original D24 TNM clouds. Raw reflectance values differ between campaigns. Always evaluate local contrast.

| Site | Clips | What constrained the fit |
| --- | --- | --- |
| Amboy | `br ca aj sg al av si walk5 walk14 rr ro` | Bridge-deck returns, pavement contrast, sign axes, rail and roof clusters, crossing and village skyline |
| Kelso | `kj kt ka` | Continuous white shoulder returns, centre dash rhythm, gable slopes and the gravel apron |
| Artists | `ds xe he pr pa dip low knifeCut exitCut salt` | Shoulder contours, turnout taper, small roof returns, junction sweep and road troughs |

Use class 2 ground, class 17 bridge surfaces where present and separate above-ground clusters for roofs and posts. Estimate a gable from opposing slope planes. Fit deck envelopes and stripe axes from repeated returns. Give clusters barely represented by the scan less weight than continuous roof returns. Rail and fence ends rely on matched photos and repeat overhead checks. For difficult cuts, examine strip intensity in short slices perpendicular to the survey, compare the flat 2.4 m band with the ground sections and inspect neighbouring slices before placing the local centre. The cells nearest each cliff can include both shoulder and rock.

A registration check samples these fitted windows at 1 m spacing. Use the original chord normal for the original curve and the local normal of the offset curve for the trial, then compare absolute ground crossfall at ±2 m. This is a geometry diagnostic. It does not test the final vehicle physics.

| Window | Original 95th percentile | Trial 95th percentile |
| --- | ---: | ---: |
| Amboy rim | 65.6% | 19.0% |
| Kelso crest | 42.5% | 17.9% |
| Artists dip | 42.5% | 6.7% |
| Artists western hairpin | 22.2% | 4.1% |
| Artists knife cut | 38.4% | 5.6% |
| Artists exit cut | 28.4% | 8.8% |
| Artists low bend | 25.1% | 5.4% |
| Kelso western hairpin | 21.4% | 8.1% |

[verify.py](verify.py) checks the internal geometry and metadata without downloads. Independent raw-byte and all-cell checks are described in the [reproduction steps](README.md).


## Roadside details and the Palette reveal

Photo codes refer to [the image register](photo-register.csv). Short identifiers such as `xe` and `kj` refer to [laser study groups](point-clouds.json). Names ending in a year such as `jg-2022` are private study entries in [the source catalogue](sources.json). Paths ending in `.tif` identify [the terrain and imagery catalogue](rasters.json). The roadside coordinates mix laser positions with approximate photo-based controls. Check `planTolerance_m` before treating one as a placement constraint. Distances to pavement markings use perpendicular plan separation, rounded to two decimals for reproducibility.

[Palette faces](artists/palette-faces.json) contains seven loose polygons. The sampled interior lies on centres E517347.5 + 2i and N4024598.5 − 2j. The test excludes the exact polygon edges. [The ray check](palette.py) compares a point 0.25 m above each sample with the recorded observer height plus 1.8 m. At each interior metre along a ray it compares the linear sight height to bilinear ground. Negative clearance blocks a sample. Coverage here measures only terrain visibility. It does not include lens projection, shading, building occlusion or atmosphere.
