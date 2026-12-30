# Parkbound · Sunset

The Mac app uses the artwork and measurements from the **Parkbound UI Handoff** and **Parkbound Brand Handoff** supplied for this project. [Design.pdf](Design.pdf) is the original two-page developer sheet. [Mac controls and verification](../../apple/README.md) covers the playable screens.

## Sources

- [Brand/Parkbound.png](Brand/Parkbound.png) is the 3,600 × 1,200 sign master. [Menu.webp](Menu.webp) is the unmodified 4K menu sheet. [DeskArt.swift](../../apple/Platform/DeskArt.swift) takes only the three illustration regions from it. Each card, title, focus ring, action and hit region is live.
- [Fonts](Fonts/) holds the five supplied variable TTFs for Parkbound 0.218. Registration is process-local. The UI sets the width, weight and tracking for Postcard, Sans and Trail. Serif Italic uses optical size 23 for Fieldbook notes. Original Roman Serif is preserved alongside it.
- [Icons.json](Icons.json) joins the 224 handoff roles, names and uses to their PNGs and existing game references. Code can request a role or its existing symbol key. Keep keys and paths unique. A full-color illustration, a two-ink symbol for dark panels and a single-color stencil have different jobs. Test the interior details on both gold and plum.
- [Race](Race/) contains the rival, finish flag and heading marker. The track and positions come from the race session. Keep the flag foot at source coordinate (152, 312) when resizing or mirroring it.
- [Sunset Crater](Courses/SUCR.jpg) is a native 4K frame from the Mac race grid with the updated gate. The shared original remains in `postcards/`. Refresh from the repository root with the built executable and a scratch output folder.

```sh
"$game" --race-smoke "$output" --4k --stage-tour --course SUCR
sips -s format jpeg -s formatOptions 97 "$output/SUCR-Grid.png" --out art/sunset/Courses/SUCR.jpg
```

- The original controller drawings, character portraits, item art, kart renders, course pictures and geographic data keep their existing sources. See [the asset index](../../docs/assets.md).

## Building a screen

Use the shared components in [apple/Platform](../../apple/Platform/). The app stages the required files into `Desk/Sunset` with [stage.py](../../apple/Tools/stage.py). Preserve original paths and update [SHA256SUMS](../SHA256SUMS) for PNG changes.

| Need | Start here |
| --- | --- |
| Color, variable type, sign, icons, focus, buttons, prompts, paging | [Sunset.swift](../../apple/Platform/Sunset.swift) |
| Menu cards, rows, value changes, setup, settings, pause | [SunsetForms.swift](../../apple/Platform/SunsetForms.swift) |
| Course grid and place titles | [SunsetCourses.swift](../../apple/Platform/SunsetCourses.swift) |
| Explore, itineraries and maps | [SunsetExplore.swift](../../apple/Platform/SunsetExplore.swift), [RoadTrips.swift](../../apple/Platform/RoadTrips.swift), [RoadMapArt.swift](../../apple/Platform/RoadMapArt.swift) |
| Driving instruments and numerical paths | [SunsetRace.swift](../../apple/Platform/SunsetRace.swift), [SunsetGauge.swift](../../apple/Platform/SunsetGauge.swift), [SunsetNumbers.swift](../../apple/Platform/SunsetNumbers.swift) |
| Device-specific help | [SunsetControls.swift](../../apple/Platform/SunsetControls.swift) |

Keep movement, activation and back behavior in the existing dashboard or session. Reuse the same action from the pointer and the controller. Give focused actions a visible shape and a concise name. Put detailed bindings in Controls. Reserve a persistent input label for situations where the player needs to identify a particular input, such as two people readying up on one keyboard.

Use `--menu-smoke OUTPUT --sunset --4k --all-tiles` to check the packaged assets, destinations, final pages, travel maps and Fieldbook. Use `--race-smoke OUTPUT --sunset --course JOTR --4k --back-row` to check two-digit places and the count on a live course. Add `--motion` to write a 30 fps clip from every second simulation step. Repeat with `--1080p` and `--720p`. Check the instrument cluster in both halves of a split race.
