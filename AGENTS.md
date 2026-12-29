# PARKBOUND project conventions

## “Research <place> for inclusion in Parkbound”

A place name is enough. For scouting, course options or Explore research, run `python3 -B docs/road-trips/scout.py "<place>"` at the repo root and follow the [field guide](docs/road-trips/field-guide.md). **Carry out the study.** For a series, first identify all park units, then investigate every stop as its own local race. Travel between races is an interlude. Study Explore independently.

Return a sourced recommendation, distinct alternatives, route map and height profile where evidence permits, camera anchors, Explore options and reusable records. Preserve uncertainty, access limits and credits. Link the work from the [park archive](geography/fieldwork/README.md) and update the relevant World pages in the [Game Guide](game-guide/README.md). Research alone does not change playable assets, menus, or design canon.

## Working with game assets

- Keep the important assets with the change that uses them. Commit the original authorized art, editable source or generator, source measurements and credits, and any exported files the game or another platform reads. See the [asset index](docs/assets.md). Keep replaceable caches and review captures local.
- Treat [key art and art direction](art/README.md) as the visual reference. Preserve existing masters when creating variants. Update `art/SHA256SUMS` for changes to PNG masters.
- Follow the [park research process](docs/park-terrain.md). Keep authored silhouettes and routes, distinguish measurements from interpretation, and preserve source IDs and local coordinates.
- Keep geometry, materials, rig, collision, navigation and runtime placement at the same revision. For a changed export, stage into a fresh directory with `python3 web/gpu/assetio.py stage GAME_DIR EMPTY_DIR`. Review which catalogues changed and keep every referenced page, including shared pages. Preserve unrelated catalogue versions.
- After reviewing a bundle or runtime change run `python3 web/gpu/assetio.py record`. Stage the intended paths and run `python3 web/gpu/assetio.py verify --tracked`. When checking a release add `--game GAME_DIR`. Include the lock in the same commit. Share the commit and World hash for cross-platform comparisons.
