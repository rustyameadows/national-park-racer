# Joshua Tree campground surveys

[Park source pages and plans](sources/sources.csv) · [USGS and NAIP survey register](survey/survey-all.csv) · [Recreation.gov images](survey/rec-photos-all.csv) · [NPS credits](sources/nps-images.json) · [Model notes](../../../../web/gpu/parks/campgrounds.md)

Read the **most specific** evidence first. A site number identifies a visitor area. Its official reservation pin, table centre, post, driveway and safe kart arrival can all be different points.

1. Use [the measured studies](survey/) for the strongest controls. Look for files ending in `-cameras`, `-crests`, `-fixtures`, `-details` or `-tables` with a matching stem. The JSON files also preserve hand-traced lanes, paving, paths and study notes. A photo or a survey may link only a subset of the fixtures to the site.
2. Use the [reservation index](survey/ridb-all.csv), [overview plans](sources/), [park equipment studies](sources/equipment.csv) and [field photo observations](sources/field-images.json) for identity and context. Official plans often offset a symbol for readability. Local image names refer to the source registers.
3. The [first pass](first-pass/) records earlier open-ground choices and roof estimates. These were useful for checking all 517 locations including group, bicycle and host positions. They are retained for provenance. A later confirmed tabletop or approach takes priority. Check the [current model](../../../../web/gpu/runtime/camp-map.js) before applying a change.

| Place | Starting records | What to resolve |
|---|---|---|
| Hidden Valley | [Site controls](survey/numbered-hidden.csv), [day use](survey/hidden-day-use.csv), [station](survey/hidden-station-controls.csv) | Follow the loop, picnic area and trail separately. |
| Ryan | [Site controls](survey/numbered-ryan.csv), [horse and bicycle areas](survey/ryan-horse-bike.csv) | The bike group is distinct from the horse spaces. |
| Belle | [Site controls](survey/numbered-belle.csv), [rock study](survey/belle-stack.csv) | Check the slab, ring, grilling pedestal and gap beneath the block. |
| White Tank | [Site controls](survey/numbered-white.csv), [fixtures](survey/white-fixtures.csv) | Keep the asphalt transition and gravel lane distinct. |
| Indian Cove | [Tables](survey/indian-tables.csv), [inner fins](survey/indian-123-fins.csv), [picnic area](survey/indian-picnic.csv) | Separate walk-in pitches from the road and overall site label. |
| Black Rock | [Plots](survey/br-numbered.csv), [east](survey/br-numbered-east.csv), [horse camp](survey/br-horse.csv), [building](survey/br-center.json) | Differentiate the visitor area, access lane and horse loop. |
| Sheep Pass | [Group tables](survey/sheep-tables.csv), [cooking](survey/sheep-cooking.csv), [access](survey/sheep-access-cameras.csv) | Resolve clustered tables and separate level areas inside a group. |
| Cottonwood | [A and B](cottonwood.md), [group shelters](survey/cotton-match-cameras.csv), [parking](survey/cotton-court-paths.json) | Keep the group numbers tied to photographs of the signs. Roof returns can hide the furniture. |
| Jumbo Rocks | [How to read the survey](jumbo.md), [124 site records](survey/jumbo-crosswalk-v3.csv), [connected roads](survey/jumbo-roads-final.json) | Match a site from reverse views. Keep probable assignments and interpreted fixtures distinct. |

## Interpreting a control

X runs east and Z south from E 576500, N 3764100 on NAD83 UTM 11N. Heights such as `topY` and `groundH` are absolute metres unless the file specifies otherwise. Distinguish them from a height offset above the gridded surface. `cwFromEast` rotates from east toward south. Bearings rotate from grid north toward east. A camera gives a viewpoint and sightline, never a road alignment.

A matched or strong record usually links geometry or a photo directly. Likely and inferred records rely on context. A missing return can mean a canopy, an occlusion, a narrow post, a different season or a later installation. Keep the confidence of the **site assignment**, **grill**, **fire ring** and **post** separate. The game can show an interpreted prop. Record it as such.
