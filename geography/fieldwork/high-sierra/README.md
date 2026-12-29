# High Sierra · California

[Playable stages and Explore](../../../web/gpu/parks/high_sierra/README.md) · [Trip 08](../../../docs/road-trips/research/trip/high-sierra/brief.md) · [Study register](study.json) · [Network](maps/network.geojson) · [Camera positions](profiles/sightlines.json) · [Photo credits](plates/README.md)

Three parks, four local races. Select a map to see the line against the aerial, two alternatives and a height profile. The Sequoia–Kings Canyon transfer, the move to Yosemite and the climb between the two Yosemite stops happen off the clock.

| Park | Local study | Overhead reference | Ground reference |
| --- | --- | --- | --- |
| Sequoia National Park · [Giant Forest](../../../docs/road-trips/research/sequoia/brief.md) | [8.278 km to Crescent Meadow](maps/sequoia.webp) | [Sherman](imagery/seq-sherman.webp) · [Round Meadow](imagery/seq-museum.webp) · [Tunnel Log](imagery/seq-log.webp) | [Giant Forest study](maps/giant-forest.webp) · [Moro Rock stair](plates/sq14.webp) |
| Kings Canyon National Park · [Cedar Grove](../../../docs/road-trips/research/kings-canyon/brief.md) | [11.772 km west from Road’s End](maps/kings-canyon.webp) | [Upper crossing](imagery/kin-falls.webp) · [meadow](imagery/kin-meadow.webp) · [Cedar Grove](imagery/kin-camp.webp) | [Grand Sentinel](plates/kg9.webp) · [chute](plates/kg0.webp) |
| Yosemite National Park · [Yosemite Valley](../../../docs/road-trips/research/yosemite-valley/brief.md) | [1.215 km Cook’s Meadow lap](maps/yosemite-valley.webp) | [Race](imagery/val-cooks.webp) · [bridge](imagery/val-bridge.webp) | [Half Dome](plates/yv2.webp) · [under the span](plates/yv4.webp) |
| Yosemite National Park · [Tioga Pass](../../../docs/road-trips/research/tioga-pass/brief.md) | [15.832 km east over the meadows](maps/tioga-pass.webp) | [Pothole Dome](imagery/tio-pothole.webp) · [Tuolumne River](imagery/tio-camp.webp) · [pass](imagery/tio-gate.webp) | [Lembert Dome](plates/tg24.webp) · [Dana Meadows](plates/tg32.webp) |

## Follow a station back to the source

1. Choose a line and direction in [options.json](profiles/options.json). The profile starts at zero for the timed portion. The start and end values are distances along the fitted axis in [plan.py](plan.py). The Kings Canyon line uses four pieces, including a short crossing of the South Fork and North Side Road. A camera with path `canyon` measures east even though the race heads west. For Tioga, station 0 on `tioga` is station 2,860 on `pass`.
2. Take the constituent IDs from [assembly.json](data/assembly.json). Negative means reverse the points. Look up the absolute ID in [the source lines](data/features.geojson) and the source layer in [vectors.json](data/vectors.json). The 249 USGS transportation features form 67 lines spanning 127.56 km. The largest join gap is 22.1 cm. [Water and names](data/context.geojson) have a separate register of 1,226 features. A gazetteer point identifies a feature but may sit on its flank.
3. Compare the source and fitted lines in each stop’s GeoJSON. [47,637 road sections](data/sides.json) sample 53 lateral positions across 24 axes. [Alignment](alignment.py) scores the road bench, visible bands and near infrared without scoring every fifth section. On Generals Highway, the 90th percentile of absolute cross-slope at held-out sections falls from 0.243 to 0.082. Nearby samples share the same imagery and terrain, so this tests consistency. The [fit report](data/fit.json) also records the largest movements. A ground survey would be needed to establish positional accuracy.
4. [Cook’s Meadow](../../tour/charts/YOSE-line.csv) is the exception. Its original smoothed line and [25 signed trail records](../../tour/routes/YOSE.json) live in the tour archive. Preserve both, including the existing [walk](../../explore/yose.md). The registered road study around the valley is separate. Use the existing zone 11N chart coordinates as recorded for the metre-scale comparison. Allow for differences in datum and survey accuracy.
5. For [the 27 cameras](profiles/sightlines.json), bearings are clockwise from grid north and pitch is relative to horizontal. [Nine sweeps](profiles/reveal.json) test every 5 m at 1.15 and 3.4 m. [Thirteen skyline tests](profiles/rims.json) measure the visible crest on 65 bearings. With a mountain, the summit can disappear behind its own lip. The skyline test compares foreground, subject and background separately. The circular crop is a framing choice. Only the Giant Forest study has a tree envelope for the first 200 m. Always check the moving game image.

## Terrain, forest and water

- Coordinates are NAD83 / UTM zone 11N (EPSG 26911) with NAVD88 elevations in metres. The local horizontal origin is in [paths.py](paths.py). Positive x points east and positive z south. Read the vertical origin from each export before comparing heights. The Kings Canyon play field uses a higher origin than the survey to retain the summits.
- [Nineteen 3DEP tiles](data/elevation.json) supply [2 m corridors](capture.py), 16 m regional posts and 32 m skylines. The signed 16-bit residuals in the corridor run along each row in sixteenths of a metre. [heights.py](heights.py) decodes them. Missing returns stay unknown. A fine grid does not increase the precision of the source. See [Sequoia](terrain/seq.json), [Kings Canyon](terrain/kin.json), [Yosemite Valley](terrain/val.json) and [Tioga](terrain/tio.json).
- [The 2024 USDA NAIP register](imagery/register.json) identifies each source, crop, resolution, bounds and contributor. There are 43 close views at 0.6 m and seven wider four-band sheets at 4–6 m. Use the wider GeoTIFFs for cover estimates, [map layers](maps/layers.json) for registered comparisons and the [32 attributed plates](plates/README.md) for proportions. Check the individual licence and credit before reusing a photo.
- [Five airborne scans](data/laser.json) cover five square kilometres of Giant Forest. [The canopy study](data/groves.json) keeps crown candidates separate from 2,284 inferred stems. Its circles are fitted to vertical returns above ground. They do not identify species or trunk age. For named features use [the digitised sections](data/timber.json), the [NPS dimensions of General Sherman](https://www.nps.gov/seki/learn/nature/sherman.htm) and the [published cut through the fallen log](https://www.nps.gov/seki/faqtunnel.htm).
- Match the [ten 2025 FHWA records](data/inventory-bridges.json) with the [deck studies](data/spans.json). Use B.SP.02 and B.SP.06 for the span count and family and B.G.03 for the longest span. [FHWA’s translation tables](https://www.fhwa.dot.gov/bridge/snbi/codemapping.cfm) explain the provisional codes. A bare-earth profile at a crossing often describes the river. Interpolate the deck from the two approaches, then compare it to the ground below. Seven crossings belong to the new districts. Three in the valley document alternatives. For Yosemite Creek, the inventory lists a 49.2 ft span on a 47.9 ft structure. Keep both values flagged in the register. It has no role in the Cook’s Meadow race. The [three walking spans](data/walkways.json) are independent estimates based on the [Zumwalt trail](imagery/kin-meadow.webp), [the east crossing](imagery/kin-end.webp) and [Old Tioga Road](imagery/tio-bridge.webp). There is no identifiable deck on [the Dana Fork study](imagery/tio-walk.webp).
- [Sixteen stream reaches and ten lakes](data/channels.json) retain the hydrography IDs, bed samples and chosen surface. Granite Creek and Lewis Creek have independent controls through the bridge holes. [Roaring River Falls](data/roaring.json) records the measured chute and the displaced reference. The widths, low-water profile, banks and foam are interpretations. Neither water levels nor access are live reports.

## Reproduce a result

Start at the repository root with a Python environment for [requirements.txt](requirements.txt). The first check needs only Python and Requests. The second uses the packaged observations and the scientific libraries. It reads no game bundles, downloads nothing and writes its comparisons in temporary storage.

```sh
study=geography/fieldwork/high-sierra
python3 -B "$study/verify.py"
python3 -B "$study/verify.py" --replay
```

[restore.py](restore.py) checks byte counts and SHA-256 digests. Only restore originals to revisit a source or repeat acquisition. All 364 original requests total 9.61 GB. An example for the bridge table is `python3 -B "$study/restore.py" "$cache" --group bridges`. The five airborne scans also need the matching `x34y405` elevation tile for reduction. Keep an older capture if the upstream service has changed.

To reconstruct the whole study use a scratch checkout. The following replaces derived study files there. Maps require `rsvg-convert`, `cwebp` and the chart fonts. The photo step uses the archived licences and credits. Keep the photo files individual.

```sh
set -e
study=geography/fieldwork/high-sierra
cache=$(mktemp -d)
python3 -B "$study/restore.py" "$cache"
python3 -B "$study/restore.py" "$cache" --check
for program in inventory capture aerials orthos transects
do
    python3 -B "$study/$program.py" "$cache"
done
python3 -B "$study/alignment.py"
for program in bridges laser plates
do
    python3 -B "$study/$program.py" "$cache"
done
for program in walkways groves timber falls channels sightlines rims assess charts
do
    python3 -B "$study/$program.py"
done
python3 -B "$study/timber_plate.py" "$cache/forest.png"
cwebp -quiet -q 90 -sharp_yuv "$cache/forest.png" -o "$study/maps/giant-forest.webp"
python3 -B game-guide/tools/local_layers.py high-sierra
python3 -B "$study/verify.py" --replay
```

For a new district, follow the [field guide](../../../docs/road-trips/field-guide.md). Keep the prior source set intact when testing another year's imagery, a different snow line or an alternate drive.
