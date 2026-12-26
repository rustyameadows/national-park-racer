# <Place or trip name>

<!-- Use field-guide.md for the correct path. Replace prompts. Use links to the survey, avoid duplicate records.
Use the exact ID from catalog.json. Leave unknown source IDs blank.
Use “unknown” for unresolved facts and “not applicable” where appropriate. -->

| Record | Entry |
|---|---|
| Stop ID / trip ID / task link | |
| Previous stop → this stop → next stop | |
| Related Explore area / existing course code | |
| Researcher / date / revision | |
| Review state | Draft / needs evidence / ready for route study / hold |
| Decision this brief should support | |
| Recommendation and strongest reason | |

**Scope.** Group stops by park unit and existing playable work. For a series, record four independent local studies and the differences between them. Use shared unit sources once.

## 1 · Evidence

Give each source a short key. Link existing registers by their original `source_id`. Keep exact queries, asset IDs, image numbers, page numbers or survey windows so another person can recover the same evidence. Repeat rows as needed.

| Key | Title and public URL or register row | Publisher / creator / credit | Feature ID and exact locator | Acquired or published / consulted |
|---|---|---|---|---|
| S1 | | | | |
| S2 | | | | |

| Key | Original file or query, bytes and SHA-256 if available | Coverage, native resolution, projection and datum | Processing, crop or reprojection | Reuse terms and terms URL / intended use / required attribution |
|---|---|---|---|---|
| S1 | | | | |
| S2 | | | | |

Keep reference-only media out of shipped assets. Record which bytes a digest identifies, including a cropped window. Flag missing permissions or credits for review. Put unexamined links under **Open questions**.

### Observations

| ID | One observed fact | Source key and locator | Confidence, error or competing evidence |
|---|---|---|---|
| F1 | | | |
| F2 | | | |

**Interpretations and estimates.** Which conclusions depend on assumptions? Link each to fact IDs, describe the method and give a plausible range. Explain how conflicting dates or views affect the recommendation.

**Names, access and care.** Record the signed and community names, pronunciation source, managing authority, dated access evidence and any review needed. Identify exclusions and a respectful alternative. Omit sensitive coordinates. Keep real-world access separate from fictional kart movement.

## 2 · Geography for the team

- **Route.** Link a trace or annotated sketch and a grade profile. Give the direction, endpoints, source segment IDs, branches, junctions, surface changes, gaps and source length in metres.
- **Frame.** Record EPSG, vertical datum, origin `E₀, N₀, H₀` in metres and any local offset. Use `X = E − E₀`, `Z = N₀ − N`, `Y = H − H₀`. Label absolute elevations. Record scale separately. Coordinate new regional frames with the terrain team.
- **Where to look.** Include a kart-height approach, the defining view and a reverse or side view held back to check the fit. Record bearing clockwise from grid north, pitch, roll, lens axis, angle units and aspect ratio. Mark estimated poses.

| Anchor | Station along source / X, Z, height | Side of route and visible features | View or photo ID / camera pose | Evidence IDs and uncertainty |
|---|---|---|---|---|
| A1 · Approach | | | | |
| A2 · Reveal | | | | |
| A3 · Check view | | | | |

## 3 · Game proposals

| Local option | Place and reveal | Driving decision | Evidence, cost and constraint | Preference and what would change it |
|---|---|---|---|---|
| Preferred | | | | |
| Alternative | | | | |

Include the camera side, source station, grid and finish space, vertical exceptions and independent Explore area for each viable option. If a second option fails, explain the evidence. Keep travel outside the timed routes.

Label inventions explicitly. Cite anchor and fact IDs for each choice that depends on the landscape.

| Team | Proposed handoff |
|---|---|
| Race route | Start and finish, direction, passing space, recovery, key turns, proposed lap length, and every departure from the original trace. |
| Scenery and art | Signature silhouette, foreground cue, distant ridge, signs, vegetation, light and one postcard or stamp concept. |
| Explore | What rewards stopping here? Separate the map label from the arrival, heading and wheel surface. Describe a walking or flight view, return path and any missing terrain. |
| Trip and sound | What connects the stops? Give a transition, distance or time cut, local sound or silence, radio idea and any permissions to resolve. |

## 4 · Checks and review

Set tolerances before testing. Keep unbuilt checks marked **planned**. For existing builds record the commit, World hash, platform, camera and conditions. Link supporting results.

| Check | Expected result and tolerance | Actual result / evidence / remaining issue |
|---|---|---|
| Overlay and fit | Compare both directions, worst bend, grade and every omitted junction. | Planned |
| Driver’s view | Compare A1–A3 at a fixed lens and identify what masks or reveals the landmark. | Planned |
| Playability | Test a full grid, recovery, slow return, contact at surface changes and an adjacent unchanged area where relevant. | Planned |

**Open questions.** List each unresolved claim, unexamined lead, permission or conflict with the next useful check and owner.

**Review record.** Give reviewer, date, decision, scope and follow-up for geography, cultural considerations, rights and gameplay. Link the route, art and validation tasks that can proceed. State any limits on reuse.
