# Road trips · assignment board

[Research guide](research.md) · [Brief template](brief-template.md) · [Road trips and destinations](../Parkbound-Road-Trips-and-Destinations.md) · [Explore](../Parkbound-Explore.md)

Start with the **Mojave**, coordinate **Southern Utah** with the Linux terrain team, study the **South Rim reveal** and test **Big Bend’s** case for Explore. Ten proposed trips compete for eight slots. Seven places are in the running for six Explore areas. The shortlist is open.

[The map catalog](catalog.json) holds stable identifiers, stop order and game entry points. An existing race can appear on a proposed trip. Claiming or finishing a task never makes a stop playable. The game builds its Quick Race page from the existing 13 courses. [Longer-term leads](leads.json) are research only.

## Find and claim a task

Use Python 3.9 or newer on Linux or macOS. From the repo root, run the following commands with your own handle and branch. The examples use a fictional owner.

```sh
cd docs/road-trips
python3 board.py validate
python3 board.py list --status open --trip mojave-madness --lane research
python3 board.py claim stop.amboy-crater.research owl --branch research/amboy
python3 board.py list --owner owl --json
```

**Publish your claim before starting.** Use one shared coordination branch. For this push use `codex/parkbound-mac` on origin. Work on the game or research itself on the branch recorded in the claim. Owners should check the board even when developing on Linux.

1. In a clean checkout of the coordination branch, fast-forward to the current remote tip. Run the claim. Commit just `tasks/stop.amboy-crater.research.json` and push that commit to the coordination branch.
2. If the push loses a race, fetch and inspect the remote file. The first published claim wins. Drop the conflicting local claim and pick another job. If different tasks changed, rebase and retry. Never overwrite a claim or force-push the board.
3. After a successful push, start the work branch from that revision, or use your existing branch. Keep progress updates on the coordination branch. Submit evidence, a commit or PR, and the test procedure. Another person or agent checks it and records the result.

The tool writes one file per assigned task. It serializes claims in a single checkout and rejects duplicate assignments. Different checkouts only coordinate once changes reach the common remote. It never runs Git, sends a message or changes assets. An open slot means no claim has been published here. **The Cedar Mesa district is playable.** Reuse the [shared frame and road survey](../../geography/fieldwork/cedar-mesa/README.md) when expanding Valley of the Gods or Moki Dugway. Coordinate with the terrain team before changing those alignments.

```sh
python3 board.py block stop.amboy-crater.research owl --note "Need source permission for the proposed reference"
python3 board.py resume stop.amboy-crater.research owl
python3 board.py submit stop.amboy-crater.research owl --note "research/amboy-crater/brief.md at <commit>"
python3 board.py done stop.amboy-crater.research fox --note "Checked source IDs, rights and access notes at <commit>"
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
