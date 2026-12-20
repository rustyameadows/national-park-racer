# Road trip cartography

The game uses the two checked-in derivatives. No geocoding, network or geospatial tools are used at build time or by the game. The dashed itineraries join approximate landmark coordinates in catalog order. They do not follow surveyed roads, legal access routes or ferries.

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
