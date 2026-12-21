#!/usr/bin/env python3
"""Make the two map scales for each Mojave study from pinned USGS 3DEP elevations.

Run offline after restore.py. Only the map derivative ships with Parkbound.
It is never used for physics, navigation, or linking the three study areas.
"""
import argparse
import csv
import hashlib
import json
import math
from pathlib import Path
import struct
import subprocess
import sys
import zlib

import numpy as np
from rasterio.features import geometry_mask
from rasterio.transform import from_origin
from rasterio.warp import transform_geom

APPLE = Path(__file__).resolve().parents[2]
STUDY = APPLE.parent / "geography/fieldwork/mojave"
sys.path.insert(0, str(STUDY))
from terrain import Heights, REGIONS

# stop id, detail spacing, extra context on each side of the stage, in metres
PLACES = {
    "amboy": ("amboy-crater", 2, 930),
    "kelso": ("kelso-dunes", 3, 1215),
    "artists": ("artists-drive", 4, 1350),
}


def map_grid(source, origin, points, pitch, pad, materials, blob):
    west = math.floor((min(p[0] for p in points)-pad)/pitch)*pitch
    north = math.ceil((max(p[1] for p in points)+pad)/pitch)*pitch
    w = math.ceil((max(p[0] for p in points)+pad-west)/pitch)
    h = math.ceil((north-min(p[1] for p in points)+pad)/pitch)
    assert 2 <= w <= 4096 and 2 <= h <= 4096
    # Average only measured pixels. Never turn clipped areas into sea level.
    samples = np.zeros((h, w), dtype="<u2")
    chunk = 1024 // pitch
    for y in range(0, h, chunk):
        for x in range(0, w, chunk):
            ny, nx = min(chunk, h-y), min(chunk, w-x)
            raw = source.window(west+x*pitch, north-y*pitch, nx*pitch, ny*pitch)
            tile = raw.reshape(ny, pitch, nx, pitch)
            count = np.isfinite(tile).sum(axis=(1, 3))
            mean = np.nansum(tile, axis=(1, 3), dtype=np.float64) / np.maximum(count, 1)
            level = np.rint((mean+256)*20)
            if level.min() <= 0 or level.max() > 32767:
                raise ValueError("Height outside map range")
            samples[y:y+ny, x:x+nx] = np.where(count, level, 0)
    heights = samples[samples > 0] / 20 - 256
    if materials:
        inside = geometry_mask(materials, out_shape=(h, w), invert=True,
                               transform=from_origin(west, north, pitch, pitch))
        samples[inside & (samples != 0)] |= 0x8000
    # Horizontal prediction keeps smooth slopes small and preserves the high
    # bit for mapped lava, dunes, or the surveyed Artists Palette footprints.
    delta = samples.copy()
    delta[:, 1:] -= samples[:, :-1]
    packed = zlib.compress(delta.tobytes(), 9)
    entry = dict(width=w, height=h, pitch=pitch, x0=west-origin[0], z0=origin[1]-north,
                 low=round(float(heights.min()), 2), high=round(float(heights.max()), 2),
                 offset=len(blob), size=len(packed))
    blob.extend(packed)
    print(f"  {pitch} m · {w} × {h} · {len(heights):,} samples · {len(packed):,} bytes", flush=True)
    return entry


def encode(cache, output):
    subprocess.run([sys.executable, "-B", str(STUDY/"restore.py"), "--cache", str(cache), "--check"], check=True)
    shapes = json.loads((STUDY/"landforms.geojson").read_text())["features"]
    header, blob = {}, bytearray()
    for key, (stop, pitch, pad) in PLACES.items():
        print(stop, flush=True)
        region = REGIONS[key]
        origin = region["origin_ENH_m"]
        with (STUDY/key/"profile.csv").open(newline="") as f:
            profile = [(float(r["s_m"]), float(r["E_m"]), float(r["ground_H_m"]), float(r["N_m"]))
                       for r in csv.DictReader(f)]
        stations = [[s, round(e-origin[0], 2), y, round(origin[1]-n, 2)] for s, e, y, n in profile]
        outlines = [transform_geom("EPSG:4326", "EPSG:26911", f["geometry"]) for f in shapes
                    if f["properties"]["region"] == key and f["properties"]["kind"] == "deposit"]
        if key == "artists":
            faces = json.loads((STUDY/key/"palette-faces.json").read_text())
            outlines = [dict(type="Polygon", coordinates=[f["ring_EN_m"]]) for f in faces["patches"].values()]
        with Heights(cache, key) as source:
            route = map_grid(source, origin, [(e, n) for _, e, _, n in profile], pitch, pad, outlines, blob)
            whole = map_grid(source, origin, region["mask_EN_m"], 16, 32, outlines, blob)
        header[stop] = dict(stations=stations, route=route, whole=whole)
    raw = json.dumps(header, allow_nan=False, separators=(",", ":"), sort_keys=True).encode("utf-8")
    body = struct.pack("<4sI", b"PBM1", len(raw)) + raw + blob
    output.write_bytes(body)
    print(f"{output} · {len(body):,} bytes · {hashlib.sha256(body).hexdigest()}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cache", required=True, type=Path)
    parser.add_argument("--output", type=Path, default=APPLE/"Assets/MojaveSurveys.bin")
    args = parser.parse_args()
    encode(args.cache, args.output)
