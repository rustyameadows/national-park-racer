# Road trips · assignment board

[Research a place](field-guide.md) · [Trip questions](research.md) · [Brief template](brief-template.md) · [Road trips and destinations](../Parkbound-Road-Trips-and-Destinations.md) · [Explore](../Parkbound-Explore.md)

The [Mojave](../../geography/fieldwork/mojave/README.md) and [southern Utah](../../geography/fieldwork/canyon-country/README.md) now have complete four-race trips. For another example see [the Grand Canyon Country study](../../geography/fieldwork/grand-canyon-country/README.md) for the [four playable Arizona stops](../../web/gpu/parks/grand_canyon/README.md). The [Big Bend study](../../geography/fieldwork/big-bend/README.md) now has [four races and one continuous Explore landscape](../../web/gpu/parks/big_bend/README.md). Ten proposed trips compete for eight slots. Seven places are in the running for six Explore areas. The shortlist is open.

[The map catalog](catalog.json) holds stable identifiers, stop order and game entry points. An existing race can appear on a proposed trip. Claiming or finishing a task never makes a stop playable. Check [RaceRoute](../../apple/World/RaceRoute.swift) and the [desert stages](../../apple/Platform/RoadSurvey.swift) as well as the catalog. The Mac currently has 18 circuits and 28 stages. [High Sierra](../../geography/fieldwork/high-sierra/README.md), Mojave Madness, [Pacific Passage](../../geography/fieldwork/pacific-passage/README.md), [Canyon Country](../../geography/fieldwork/canyon-country/README.md), [The Grand Staircase](../../geography/fieldwork/grand-staircase/README.md), [California Dreamin’](../../geography/fieldwork/california-dreamin/README.md), Blue Ridge Run, Island Time, Grand Canyon Country and Far West Texas have four race and Explore entries each. [Longer-term leads](leads.json) are research only.

**Park names on the map.** Each stop's `caption` supplies the shared game and Game Guide map. Use the managing park or landscape and the state in `place`, a narrow-screen version in `compact` and the local landmark in `title`. Keep the catalog name and ID. At Peaks of Otter the caption reads “Blue Ridge Parkway · Virginia” above “Peaks of Otter”. The 754 × 486 map measures `x` and `y` from the upper left. Leave room for a 48-unit-high box, the pins and the connecting line. Verify the park against the [location index](../../game-guide/src/locations.mjs), then [refresh the two layers together](../../game-guide/README.md#refresh-the-itineraries-and-full-trip-records).

### Race coverage in 0.17.0

All 40 stops on ten itineraries open a race and Explore. Choose the first race for a four-stop trip. The six other Quick Race courses remain available separately. On [08 · High Sierra](http://127.0.0.1:4178/world/trips/high-sierra/), the existing Yosemite Valley circuit sits between Kings Canyon and Tioga Pass. [The stage generator and review commands](../../web/gpu/parks/high_sierra/README.md) cover the other three. Research assignments and review status are independent of playability.

Study each stop as a local race with separate Explore options. The ferry after Ebey’s Landing is an untimed interlude. See the [trip notes](../Parkbound-Road-Trips-and-Destinations.md) and [place archive](../../geography/fieldwork/README.md) before claiming.

## Find and claim a task

From the repository root, run `python3 -B docs/road-trips/scout.py "Blue Ridge"` with the place you want. Read existing work first. Once assigned, `--start TASK --owner NAME` can create the brief from the template. It refuses an existing file. The command never publishes a claim.

Use Python 3.9 or newer on Linux or macOS. From the repo root, use your own handle. The examples use a fictional owner.

```sh
cd docs/road-trips
python3 board.py validate
python3 board.py list --status open --trip pacific-passage --lane research
python3 board.py claim stop.diablo-lake.research owl --branch main
python3 board.py list --owner owl --json
```

**Publish your claim before starting.** Use `main` on origin for coordination and work. Check the board on every platform.

1. In a clean checkout of `main`, fast-forward to the current remote tip. Run the claim. Commit just `tasks/stop.diablo-lake.research.json` and push that commit to `main`.
2. If the push loses a race, fetch and inspect the remote file. The first published claim wins. Drop the conflicting local claim and pick another job. If different tasks changed, rebase and retry. Never overwrite a claim or force-push the board.
3. After a successful push, continue on `main`. Submit evidence, a commit or PR, and the test procedure. Another person or agent checks it and records the result.

The tool writes one file per assigned task. It serializes claims in a single checkout and rejects duplicate assignments. Different checkouts only coordinate once changes reach the common remote. It never runs Git, sends a message or changes assets. An open slot means no claim has been published here. **The Cedar Mesa district is playable.** Reuse the [shared frame and road survey](../../geography/fieldwork/cedar-mesa/README.md) when expanding Valley of the Gods or Moki Dugway. Coordinate with the terrain team before changing those alignments.

```sh
python3 board.py block stop.diablo-lake.research owl --note "Need source permission for the proposed reference"
python3 board.py resume stop.diablo-lake.research owl
python3 board.py submit stop.diablo-lake.research owl --note "research/diablo-lake/brief.md at <commit>"
python3 board.py done stop.diablo-lake.research fox --note "Checked source IDs, rights and access notes at <commit>"
```

Owners can `resume` a review to revise work or `release ID OWNER` to return an unfinished task to the pool. Publish each change as above, including the deletion on release. The reviewer name check is a collaboration convention. Git history and branch permissions provide the audit trail.

## What each task produces

| Task | Expected handoff |
| --- | --- |
| `stop.<id>.research` | Copy the [brief](brief-template.md) to `research/<id>/brief.md`. Separate measured facts, uncertain points and proposals. Link primary evidence and reuse terms. |
| `stop.<id>.route` | A route sketch, entrances, grade, horizon, key turn, access limits and how the race rejoins the trip. Reference the brief. |
| `stop.<id>.art` | Silhouette studies, palette, season, signage and two framing tests with provenance. Preserve existing masters. |
| `stop.<id>.validation` | Repeatable drive and camera checks, playable bounds, visual references, performance and known deviations on both platforms. |
| `trip.<id>.continuity` and `audio` | Connect the four stops with a travel beat and proposed radio cues. Track recording rights independently. |
| `area.<id>.survey`, `terrain`, `validation` | Regional source inventory and coordinate frame, shared runtime implementation, then cross-platform checks with the same World hash. |
| `lead.<id>.research` | Check feasibility and cultural constraints before proposing new stops. Start with the notes in [leads.json](leads.json). |

A claim is scoped to one task. Coordinate edits to shared exports before starting them. Match the [terrain process](../park-terrain.md), [existing field records](../../geography/fieldwork/README.md) and [asset instructions](../../AGENTS.md). Do not use map preview points as survey coordinates. If adding a playable entry, update the shared catalog, the associated map data and the Mac menu tests together.

Run `python3 -B test_board.py` for concurrent claims, ownership and review checks. Run `python3 board.py validate` after merging changes. The board derives open work from the catalog. There is no shared checklist to regenerate.
