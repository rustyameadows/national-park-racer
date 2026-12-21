# Amboy Crater

[Three regions](../README.md) · [Source geometry](inventory.json) · [Stage](stage.json) · [Terrain profile](profile.csv) · [Across the line](sections.csv) · [Local fits](registration.json)

![Amboy race line, Explore envelope and ground profile](fieldmap.webp)

**The reveal** begins with a little black cone far to the driver's left. Hold it on the horizon as the car turns past two Route 66 shields, drops behind small lava rafts and climbs through the western break. Only then show the two pale patches inside the broken bowl. Put the finish on the south lip looking across the floor.

## Scope and identity

This is Amboy Crater in Mojave Trails National Monument, under BLM stewardship. BLM describes an ash and cinder cone about 250 feet high and 1,500 feet across, and identifies it as a National Natural Landmark designated in 1973. Use those rounded dimensions as a silhouette check. The USGS grid puts the high north rim at H288.51 m, about 85 m above the trailhead. [BLM site record](https://www.blm.gov/visit/amboy-crater-national-natural-landmark)

The 107.31 km² game envelope includes the exposed cone, the full connected mapped volcanic units, the southern continuation into the adjoining quadrangle, the highway approaches and the village frontage. Keep four meanings of extent separate.

| Layer | What the evidence supports |
| --- | --- |
| [BLM ACEC](https://gis.blm.gov/arcgis/rest/services/lands/BLM_Natl_ACEC/MapServer/0) | Object 575, about 640 acres. The BLM trailhead record lies outside this designation. |
| Historical study | A nominal 5,760 acres on the historical BLM map. Approximate reconstruction of sections 1–3, 10–15, T5N R11E, San Bernardino, using present survey geometry. The projected section union is 24.16 km². [Plan amendment 5, PDF pp. 20–21](https://archive.org/download/19891990californ00unkn/19891990californ00unkn.pdf#page=20) · [BLM PLSS](https://gis.blm.gov/natlplss/rest/services/Cadastral/BLM_Natl_PLSS_CadNSDI/MapServer/2) |
| Volcanic units | 64.59 km² across ten features on [USGS SIM 3109](https://pubs.usgs.gov/sim/3109/) and ~10.34 km² of Qba to the south on [USGS GQ 1766](https://pubs.usgs.gov/gq/1766/pdf/gq1766_sheet.pdf). The combined map estimate is 74.93 km². Windblown sand and other materials cover much of this area. |
| Surface management | The [management overlay](management.json) reports ~43.80 km² BLM, ~30.00 km² USMC and ~1.13 km² unresolved across those mapped units. None of these overlaps grants access. [BLM California layer](https://gis.blm.gov/caarcgis/rest/services/lands/BLM_CA_Surface_Management_Agency_and_Land_Status/MapServer/0) |

[Administrative geometry](administrative.geojson) contains separately identified shapes. A current definitive National Natural Landmark boundary and a single legal parcel encompassing this whole scene remain unverified. The [NPS register](https://www.nps.gov/subjects/nnlandmarks/nation.htm) and the BLM designation answer different questions. Use [the geologic masks](../landforms.geojson) for terrain interpretation only.

## Stage at kart height

| Source station | Design and evidence |
| --- | --- |
| 0–564 m | Westbound National Trails Highway, initial grid bearing 287°. The rim high point is 2,451 m away at 234°, about 53° left. The measured Bristol Ditch deck at XA02 spans the wash at s324. Keep the straight horizon and white shoulder paint. |
| 564–1,421 m | Turn southwest to the entrance on the surveyed Crater Road corridor. The monument is east of the spur, beyond the two opposing shield paintings. Use [B35](https://commons.wikimedia.org/wiki/File:Amboy_Crater_BLM_Welcome_Sign.jpg) for the recent face and B17 for the rough stone base. Keep B41 as a period reference. Show the separate overflow pad with narrow island before the main lot. |
| 1,421–1,451 m | Round the north side of the low island at XA06. The old line skims the outside edge by about 0.2 m. `registration.windows.island` draws it inward before it rolls off the western asphalt lip at XA13. End vehicle cues here. |
| 1,451–3,262 m | Fictional kart adaptation of the BLM walking trace MT05T. Use a thin sandy tread, irregular black hummocks, isolated tough shrubs, occasional low markers and two separate trail shelters. The rim closes to about 699 m at s2475. [B40](https://commons.wikimedia.org/wiki/File:Amboy_Crater_with_closeup_of_lava_outcrop.JPG) · [B61](https://commons.wikimedia.org/wiki/File:Rest_Spot_at_Amboy_Crater_(52451747460).jpg) |
| 3,262–3,881 m | The records end 5.73 m apart. Explicitly bridge the gap as game geometry. The breach reaches 42.5% on a 20 m ground sample. Between s3805 and s3985 keep the narrow bench and ease the playable shelf. Following the highest point too early would pull the line onto the wrong slope. |
| 3,881–4,491 m | MT06T heads round the north, east and south lip. `registration.windows.rim` follows the crest from s3990. The walking inventory drifts onto the side, up to ~83% crossfall. Move 4–5.5 m right along the north arc, cross near s4280, then favour the left side toward the finish. The final crown control lies 4.8 m left of XA20. Preserve a jagged rim around the smooth dry floor. [B44](https://commons.wikimedia.org/wiki/File:Amboy_Interior_031213.JPG) · [B48](https://commons.wikimedia.org/wiki/File:AmboyCraterInteriorMarch2010.JPG) |

These controls preserve public observations separately from game-graded terrain. [The National Map trails](https://carto.nationalmap.gov/arcgis/rest/services/transportation/MapServer/37) supply 2487689, 2487688, 2487687, 2487686 and 2487684. Vehicle records only support the approach. [BLM transport layer](https://gis.blm.gov/arcgis/rest/services/transportation/BLM_Natl_GTLF_Public_Display/MapServer/1) 53966 and [recreation layer](https://gis.blm.gov/caarcgis/rest/services/Recreation/BLM_CA_RECS/MapServer/0) 224 are the matching access records.

## Model the objects that set scale

[Pin locations](anchors.json) · [Measured roofs and bridges](structures.json) · [Pavement, rails and signs](field-controls.json) · [Village skyline](village.json) · [Picture register](../photo-register.csv)

**Bridge.** Bare-earth terrain falls to H198.51 below a wearing surface around H201.06. Class 17 returns give about 12.05 × 8.0 m for XA02. The county's earlier record for 54C0272 gives an overall 12.2 × 8.5 m. Fit the deck, abutments and shallow approaches independently. Keep the wash below. Crater Ditch XA21 is another, much longer structure west of the turn. The [county plans, pp. 19, 30 and 33](https://dpw.sbcounty.gov/wp-content/uploads/sites/87/2024/05/5954142-FED-5.1.24-AJ.pdf#page=30) and [funding record, p. 43](https://dot.ca.gov/-/media/dot-media/programs/local-assistance/documents/hbp/sanbernardino/dist08-sanbernardinoassocialumpsumtransaction-20251013.pdf#page=43) describe work. Completion, present rails, drainage openings and exact deck-end markings remain unconfirmed. Examples on PDF p. 345 show other spans.

**Arrival.** The [BLM photo set](https://www.flickr.com/photos/blm_wo_recreation/albums/72177720323226960/) shows two door screens on one vault building, stacks, segmented shade roofs and pale aggregate pads. Place four picnic shelters, including the northern folded roof, and the larger detached overlook roof. XA13 marks the parking edge. XA32 identifies the separate kiosk roof 39.5 m WSW. Follow 95.6 m of fitted walk with rails about 1.43 m apart and 0.84 m high. That south-side walk is distinct from the race. XA30 and XA31 have slatted rest roofs on the trail. B61 alone cannot tell which one is pictured.

**Bowl.** The two pale lenses each occupy a different nearly level patch. XA18 moved 26.63 m southeast onto the longer lens at H256.57. XA19 sits on the rounder one at H254.73. Feather the contour polygons against dark cinders, preserving the 1.84 m difference. Use rust on exposed cone cuts, purplish charcoal on old rock, hot sand in channels and muted olive in tiny patches of shade. The southern [Qba description on p. 8](https://pubs.usgs.gov/gq/1766/pdf/gq1766_pamphlet.pdf#page=8) supports pāhoehoe forms and local clinker. Keep blooms seasonal and leave large stretches of bare ground.

**Route 66 in Explore.** The village and grade crossing lie east of the proposed start. The [FRA record 026029X](https://safetydata.fra.dot.gov/OfficeofSafety/PublicSite/Crossing/Crossing.aspx?phasetype=C&rpttype=I&txtcrossingnum=026029X) distinguishes two main tracks and one yard track. The fitted controls carry three separate axes and the two stop bars. Give the crossing its own clearance and prevent gameplay from following the railway. The village has another shield pair. Use the [2026 lobby](https://commons.wikimedia.org/wiki/File:Roys_Motel_lobby_Amboy_CA_2026-04-05_09-27-59.jpg) and [frontage](https://commons.wikimedia.org/wiki/File:Roys_Motel_sign_and_main_building_Amboy_CA_2026-04-05_09-36-40.jpg) for low cabins, a thin folded glass lobby, tall neon, an open lattice mast, a back platform with two different tank profiles and the two palm crowns. XA23 shifted 8.3 m onto the fuel canopy. Six cabin eaves were fit separately. The [owner's nominal 50-foot sign](https://visitamboy.com/timeline/50-ft-roys-motel-cafe-neon-sign-is-erected/) reads 13.27 m to the highest sampled part. Keep the measured proportions pending another view. [Owner history](https://visitamboy.com/) and a [2023 NPS rehabilitation record](https://www.nps.gov/articles/000/route-66-2023-cost-share-grant-awards-announced.htm) leave the café, cabins and lobby's current operation unresolved.

## Remaining uncertainty

Check the replacement bridge against a dated close-up, the narrow wayside panel in V53, tower footing and tip, palm roots under the adjacent eaves, and the exact forms at both trail shades. Map sheets disagree at the southern seam. Blend the sand cover across the cartographic edge. Treat management and [road status](https://dpw.sbcounty.gov/permits-applications/nth-road-closures/) as dated context.
