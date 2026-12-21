# Road trip cartography

The game uses checked-in derivatives. No geocoding, network or geospatial tools are used at build time or by the game. The dashed itineraries join approximate landmark coordinates in catalog order. They do not follow surveyed roads, legal access routes or ferries.

## State outlines

The 2017 [Census Bureau cartographic boundaries](https://www.census.gov/geographies/mapping-files/time-series/geo/cartographic-boundary.html) at 1:10 million come from [us-atlas 3.0.1](https://github.com/topojson/us-atlas#states-10m.json). The upstream [states-10m.json](https://cdn.jsdelivr.net/npm/us-atlas@3.0.1/states-10m.json) and Michael Bostock’s ISC [license](LICENSE) are included here. Run `python3 Tools/roadmap/generate.py` from apple/ to recreate Platform/RoadBoundaries.swift offline. The map projects the contiguous states with Albers and shows Alaska and Hawaiʻi as separate insets.

## Regional shaded relief

[Mapzen Terrain Tiles](https://registry.opendata.aws/terrain-tiles/) from the AWS Public Dataset Program, via the [Terrarium format](https://github.com/tilezen/joerd/blob/master/docs/formats.md). The [provider attribution](https://github.com/tilezen/joerd/blob/master/docs/attribution.md) and [sources by region](https://github.com/tilezen/joerd/blob/master/docs/data-sources.md) cover adjoining Canada and Mexico and offshore areas as well as the United States.

- Mapzen
- Canada terrain data contains information licensed under the [Open Government Licence – Canada](https://open.canada.ca/en/open-government-licence-canada).
- Global ETOPO1 terrain data U.S. National Oceanic and Atmospheric Administration.
- Mexico terrain data source: [INEGI](https://www.inegi.org.mx/inegi/terminos.html), Continental relief, 2016.
- United States 3DEP (formerly NED) and global GMTED2010 and SRTM terrain data courtesy of the U.S. Geological Survey.

Run `python3 Tools/roadmap/relief.py` from apple/ with Python 3 and curl. Regeneration downloads the source tiles listed in tiles.sha256 if absent from .build/roadmap/elevation and checks their digests. The output Assets/RoadRelief.bin contains a PBR1 header, ten regional coordinate frames, and 240 × 155 signed metre samples per frame. RoadMapArt.swift verifies its digest and computes the tint, illumination and illustrative contour accents. The regional projections, sample grids and shading are Parkbound adaptations. The source agencies do not endorse this map.

## Mojave terrain previews

The [Mojave studies](../../../geography/fieldwork/mojave/README.md) supply the proposed kart lines and measured ground profiles. The [source inventory](../../../geography/fieldwork/mojave/sources.json) and [raster manifest](../../../geography/fieldwork/mojave/rasters.json) identify the USGS 3DEP surveys. The proposed lines include invented connections and foot trails. They have no navigation or access meaning.

To reproduce the map data from the repository root, use Python 3.10+, NumPy and Rasterio. Choose a dedicated sparse-file cache. The first command restores about 1.67 GB of pinned height data. The second verifies the source byte ranges offline before sampling.

```sh
CACHE="$HOME/.cache/parkbound-mojave/grids"
python3 -B geography/fieldwork/mojave/restore.py --cache "$CACHE"
python3 -B apple/Tools/roadmap/surveys.py --cache "$CACHE"
```

`apple/Assets/MojaveSurveys.bin` holds two north-up grids for each stop and 4,520 stations in total. The regional pitch is 16 m. The route grids use 2 m at Amboy, 3 m at Kelso and 4 m at Artists Drive. Each grid cell averages measured one-metre heights in its footprint. Zero marks an unmeasured cell. The low 15 bits store 5 cm units above −256 m and the high bit identifies mapped lava, sand or an Artists Palette patch. The PBM1 header contains a little-endian JSON byte count, then the JSON index. Each grid uses zlib over row-wise differences of little-endian unsigned 16-bit words.

The Mac reader checks the digest before unpacking. Metal exaggerates height and computes lighting, contours and illustrative colors. The route and graph use the original ordered stations and ground elevations. These maps provide no driving surface, obstacles, routing, unlocks or game saves. Raw imagery and the survey cache stay out of the application.
