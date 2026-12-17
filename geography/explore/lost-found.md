# Lost & Found in Explore

Each outpost is a small, original game structure. Its materials and silhouette come from park-specific historical references. All three counters, their positions, the lost belongings, the visitors and the radio reports are fictional. Never use the game as a map of facilities or as a way to report a lost item.

## Architectural references

- **Joshua Tree · Hidden Valley.** The thin flat canopy, deep shade, slender posts, masonry and wide service opening draw on the 1964 Mission 66 station at Cottonwood. The historical station was near the southern entrance. See the [1964 and 1968 photographs and architectural study](https://www.henneberyeddy.com/project/joshua-tree-national-park-determinations-eligibility/) from the Joshua Tree National Park research library, reproduced by Hennebery Eddy Architects. The model uses a shortened span, warm blockwork and contrasting teal steel.
- **Olympic · Hoh Rain Forest.** The steep pitched roof, cedar shakes, porch and vertical peeled log walls reference the early Hoh station. See the [Olympic National Park Historic Resource Study, chapter 4](https://npshistory.com/publications/olym/hrs/chap4.htm), including the early 1920s photograph by A. Curtis, courtesy of the Washington State Historical Society.
- **Yosemite · Cook’s Meadow.** The projecting gable and tapering granite piers adapt the [Yosemite Village Administration Building](https://www.nps.gov/places/yose-admin-building.htm). The use of stone and shingles also comes from the [1925 Yosemite Village post office](https://www.nps.gov/yose/learn/news/postoffice.htm). This is an interpretation of the village ensemble.

The red pennant, hand-painted signs, radio, return shelf and lamp tell the same story in all three places. The models and sound cues are original. The reference photos are research material and are not part of the game files.

## Finding the window

Pick up any glowing item while walking or driving. The same bag switches between the two. Head to the gold ring below the ranger’s red pennant when you’re ready to return everything. No one needs a report to find an item. Mint rings mark extra-stamp requests. Any instance of the requested kind counts once per delivery, even if you never open the radio. The request changes when filled. Neither a timer nor a required return order limits a visit.

The map shows a few leads based on the current position. Many other belongings are scattered along roads, narrow trails and open ground. The locations are game placements within the surveyed play areas. Names on a hint identify nearby landmarks or routes.

| Survey | First find | Search areas | Tested positions |
| --- | --- | ---: | ---: |
| [Hidden Valley](jotr.md) | Sun hat | 174 | 348 |
| [Hall of Mosses](olym.md) | Rain pack | 123 | 246 |
| [Cook’s Meadow](yose.md) | Red camera | 297 | 594 |

Each area has two possible positions. A picked-up item rests until the player has moved at least 28 m and is at least 78 m from both positions. Returning to the area then reveals a different object at the other position. Parking, jumping to a map pin or surveying the landscape never awards an item. The station shortcut starts 7.6 m in front of the window.

There are twelve kinds of belongings. Each earns a stamp on return. The first delivery earns a patch, followed by another for every five stamps. The three embroidered designs in each park repeat. Their counts, lifetime returns and best delivery stay in the journal. The three most recently returned belongings appear on the shelf. A pre-update save retains carried items, awarded patches, the last known shelf and the radio setting. The old format recorded unique patches, so earlier replays can’t be counted separately.

## Rebuilding the placements

From an imported Godot project run `godot --headless --script res://geography/explore/scatter.gd`. A seeded pass checks the survey, terrain slope, water, obstructions and driving approaches and writes one `explore/*_finds.dat` per park. Preserve record order when updating the files. Each row is a label, a source, then four pairs of east and south coordinates in centimetres. These are the object and its approach, then the alternate object and its approach. The first three records preserve the original item identities for migration.

Run `godot --headless --script res://tests/lost_found.gd` to check all stored positions by kart and on foot. The same files travel in the web park packs. The browser stores a small journal per park on the current origin. It contains item counts, the latest shelf and bag entries, rotations, rewards and a radio preference. There are no accounts, location permissions, external reports or player route logs.
