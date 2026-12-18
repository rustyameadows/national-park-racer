# PARKBOUND race parameters

This is a standalone, read-only field guide to the single-player web race. It covers
the menu, the shared kart physics, the AI, items, course data, controls and feedback.
Each record groups closely related coefficients and explains where the rule lives.
The page includes no race runner, game engine, recorded outcomes or tuning editor.

The dashboard opens at the top of the page. Use the full list to filter by where a
value can be changed. Select a value for its explanation, related parameters and the
actual lines of source. Search with / and close a detail view with Escape. Pinned
entries live only in memory, and the link button copies the specific setting URL.

## Build

From the game repository with Python 3.10 or later, run the following commands.
Supply the art directory from a web export with all 12 driver portraits.

```sh
python3 tests/parameters/build.py
python3 tests/parameters/build.py --art /path/to/web-export/art --out /tmp/Race-Parameters.html
```

The self-contained file works offline or as a new static file named
`parameters.html` on a local server. The generator rejects the names of the game
home page and Race Lab, and refuses to replace unrelated HTML. No existing web
files, navigation, caches or service workers need to change.

## Sources and maintenance

The builder reads gear arrays, kart profiles, driver identities, item weight
tables, badge artwork, weather presets, route lengths, pickup locations, branch
boundaries and shoulder sites. The explanations and individual tuning notes in
the text files are curated against the cited source. Many controls are inline
numbers in formulas. A single entry may cover several of them. Code excerpts
are always read from the game repository. Menu values describe a fresh session.
The viewer does not inspect local game preferences.

Section headers begin with `@`, groups with `#`, and generated data blocks with
`%`. Each ordinary line follows this pattern.

```
id fileLine-range,fileLine|Label|Current value|Short explanation|Details|related,ids
```

See `FILES` in `build.py` for source abbreviations. Each source has a recorded
SHA-256 digest in `sources.json`. A source change stops the build so that an old
number cannot be labeled as current without a review. Use `--audit` to list
uncited lines with numbers in the core racing files. This includes array indices
and initial state that are deliberately absent from the dashboard. Review
changed code, update line ranges, text, visual summaries and tests, then use
`--stamp` to record the reviewed digests. Never stamp a change just to get a
passing build. A source change in a shared file can be unrelated to racing.

## Check the page

With Node, Playwright Core and a Chromium executable available, run

```sh
CHROMIUM=/path/to/chromium node tests/parameters/test.cjs /tmp/Race-Parameters.html
```

The check opens the reference in an isolated browser. It inspects each detail
panel, exercises local navigation and search, tests desktop and phone layouts,
and checks for extra requests or saved browser data. It never opens a game or
a race simulation. A loopback URL ending in `/parameters.html` also works.
