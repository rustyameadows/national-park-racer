# Researching a PARKBOUND road trip

Start with the [field guide](field-guide.md) for the procedure and deliverables. These are design questions and leads. Check the current game before reusing an older proposal.

Start with a question the player can answer from the driver’s seat. Can you see the road you just raced from halfway up Moki Dugway? An answer needs a location, a sightline and a way to check it in the game. A beautiful photograph alone leaves all three open.

The [working map](../Parkbound-Road-Trips-and-Destinations.md) proposes ten four-stop trips competing for eight cup slots and seven areas competing for six Explore slots. Keep all candidates in play. A race, a free-roam area and a connection between two places are separate decisions. Keep existing Quick Race courses available while testing possible cup homes.

## Start here

| Order | First question to resolve | Useful first handoff |
|---|---|---|
| 1 · Mojave | How small can Amboy feel while still giving twelve karts a clear first turn? | Review the [three existing stages and Explore areas](../../geography/fieldwork/mojave/README.md) before proposing alternatives to `amboy-crater`. Compare with the existing Hidden Valley race. Locate a silhouette and a roadside curiosity worth a separate stamp. |
| 2 · Southern Utah | Can the valley road and the climb identify each other in both directions? | Start with the [paired sightlines](research/trip/canyon-country/brief.md) and the [Cedar Mesa survey](../../geography/fieldwork/cedar-mesa/README.md). Keep the Escalante and Burr Trail drive distinct. |
| 3 · Grand Canyon | Where can the canyon stay hidden until the last bend? | Use the [Grandview study](research/grand-canyon-south-rim/brief.md) and [visibility sweeps](../../geography/fieldwork/grand-canyon-country/profiles/reveal.json) to match the last obscured frame, first glimpse and full reveal. [Four-stop sequence](research/trip/grand-canyon-country/brief.md). |
| 4 · Big Bend | Do players want to continue driving after sunset? | Pair `chisos-basin` with `ross-maxwell` and test the view toward `santa-elena-canyon`. Prototype this Explore drive before a full Grand Canyon map. |

## Take one stop

1. Find the trip, stop order and exact stop ID in [catalog.json](catalog.json). Copy the [brief](brief-template.md) to `research/<stop-id>/brief.md` under this directory. For example, use `research/amboy-crater/brief.md`. Link the brief from the research task. Keep stop and area work distinct even when their IDs match.
2. Check [field records](../../geography/fieldwork/README.md), [existing race traces](../../geography/tour/README.md) and [regional surveys](../../geography/regions/README.md) first. Record what an existing course already represents. Consult the relevant land manager, road authority and community sources for current names, public features and restrictions. Date every observation.
3. Trace the candidate route over a dated aerial. Keep forks, gaps, grade changes and the direction of travel visible. Pair the trace with a height profile and kart-height views. Reserve one reverse or side view to test the fit. Mark estimates and conflicts. Follow the [terrain guide](../park-terrain.md) for frames, camera angles and route comparisons.
4. Give the route, art and validation teams the same numbered anchors. Hand the trip team a transition to the next stop, a radio or quiet moment and one postcard or stamp idea. Mark all of these as proposals. A short travel interlude can bridge a real gap.

## Questions for the ten trips

These are design questions to investigate. Each answer should name the evidence that would change the decision.

| Trip | What to test |
|---|---|
| 01 · Mojave Madness | Which Hidden Valley exit leads into the quickest Amboy lap? Where could Kelso’s open horizon give way to the colored hills of Artists Drive? Check the road direction and the light on the finishing slope. |
| 02 · [California Dreamin’](../../geography/fieldwork/california-dreamin/README.md) | What makes the Redwood opening and Mendocino headlands read differently in fog? Which side of the Point Sur approach gives a cliff silhouette from the road? Where can the Leo Carrillo finish first show the beach? |
| 03 · [Canyon Country](../../geography/fieldwork/canyon-country/README.md) | Can players distinguish the bends at Goosenecks from the route ahead? Measure the reciprocal views between Valley of the Gods and Moki Dugway. Which public approach at Natural Bridges shows the landform without inventing a crossing? |
| 04 · [The Grand Staircase](../../geography/fieldwork/grand-staircase/README.md) | Can the existing Bryce race lead into a readable Hogback crest? Where does Long Canyon close in and open out? From which Burr Trail turn could a trailing driver see the leaders below? |
| 05 · [Pacific Passage](research/trip/pacific-passage/brief.md) | Compare the [moving lake and bridge views](../../geography/fieldwork/pacific-passage/profiles/reveal.json), then follow the [terminal approaches](../../web/gpu/parks/pacific_passage/crossing.py) from Coupeville to Port Townsend before the existing Olympic circuit. |
| 06 · [Blue Ridge Run](../../geography/fieldwork/blue-ridge/README.md) | What distinguishes Skyline Drive from Peaks of Otter at kart height? Can the Linn Cove curve be read on approach? Do fall color and Smokies fireflies fit one season, or would the finale need an explicit change of time? |
| 07 · [Island Time](../../geography/fieldwork/island-time/README.md) | How can the route suggest ʻAkaka Falls and Hilo Bay using public viewpoints? Which frames show the transition into Hawaiʻi Volcanoes and the descent toward the ocean? Date the alignment and extent of Chain of Craters Road. |
| 08 · [High Sierra](research/trip/high-sierra/brief.md) | Drive [three stages and the Cook’s Meadow lap](../../web/gpu/parks/high_sierra/README.md). Follow the [Giant Forest measurements](../../geography/fieldwork/high-sierra/maps/giant-forest.webp), [westbound river crossing](../../geography/fieldwork/high-sierra/maps/kings-canyon.webp), original Cook’s Meadow lap and climb to Tioga Pass. Compare [the visible crest with the summit point](../../geography/fieldwork/high-sierra/profiles/rims.json). |
| 09 · [Grand Canyon Country](../../geography/fieldwork/grand-canyon-country/README.md) | Can a road-based sequence link Walnut Canyon, the existing Sunset Crater race and Wupatki while keeping ancestral places undisturbed? Which trees or ridges actually mask the [South Rim reveal](research/grand-canyon-south-rim/brief.md)? |
| 10 · Far West Texas | Which dawn view establishes Boquillas Canyon? Compare the Chisos climb and the Ross Maxwell descent. Can a kart-height camera at Sotol Vista pick out the Santa Elena finish, and when would the cut in the cliffs be in shadow? |

## Study Explore separately

| Area in the catalog | First playable test to propose |
|---|---|
| Joshua Tree · park | Use the long drive from Hidden Valley to Skull Rock as the benchmark. Check signs, rock silhouettes and roadside arrivals at speed, on foot and in reverse. |
| Southern Utah · zone | Drive from the valley floor to the switchbacks. Match height, surface, heading and horizon at the join. Reserve a shared frame for later expansion toward Burr Trail. |
| Yosemite · zone | Trace a departure from the existing valley walk toward high country. Identify the first missing terrain and a safe in-game return point. |
| Olympic · zone | Compare a continuous route with a transition between rainforest, mountain and coast. Identify which water crossings need separate deck and ground contact. |
| Yellowstone · proposal | Pick an observation point for steam, changing light and distant wildlife. Keep thermal features and wildlife out of the stunt line. |
| Hawaiʻi Volcanoes · proposal | Test one landscape for both volcanic races. Check vegetation and lava boundaries, the visible coast and where the route ends for the chosen date. |
| Big Bend · contender | Let testers finish at dusk, then remove guidance. Record whether they continue, where they stop and whether headlights and radio help them choose another road. |

## Leads from the working map

These seven links were supplied with the proposal. **They have not been checked for this guide.** Open each relevant page, record its date and scope, and corroborate geometry and access before citing it in a brief. A visitor page can guide a search without establishing redistribution rights.

- Utah — [Scenic Byway 12](https://www.visitutah.com/articles/dining-between-the-mighty-five), [Burr Trail from Boulder](https://www.visitutah.com/places-to-go/cities-and-towns/boulder/burr-trail), [Waterpocket Fold](https://www.nps.gov/care/planyourvisit/waterpocketdistrict.htm).
- Arizona — [Sunset Crater and Wupatki loop](https://www.nps.gov/wupa/planyourvisit/directions.htm), [Desert View Drive](https://www.nps.gov/grca/planyourvisit/desert-view-drive.htm).
- Texas — [Big Bend mountain and desert roads](https://www.nps.gov/bibe/planyourvisit/paved-roads.htm), [Ross Maxwell Scenic Drive](https://www.nps.gov/bibe/planyourvisit/ross-maxwell-scenic-drive.htm).

## Respect the place

Use names and spellings from the communities and authorities connected to each place. Record whose account supports a pronunciation or story. Seek appropriate guidance before depicting culturally significant places, using voices or adapting local traditions. Keep sensitive locations, private routes and personal contact details out of public work. Record the reason for an omission without publishing the coordinates.

For **Shiprock / Tsé Bitʼaʼí**, keep the study to a distant silhouette from surrounding public roads. Seek Diné guidance before considering any closer view on foot, by kart or from the air. Keep races, stunts and power-ups off the formation.

The game interprets geography. Its routes are unsuitable for real-world navigation or determining permitted access. Keep third-party images as reference links and credit their creators. Review any proposed game asset against [source credits](../../web/gpu/parks/sources.md), [art standards](../../art/README.md) and the [asset index](../assets.md). Keep downloads and routine comparison captures local.
