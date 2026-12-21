#!/usr/bin/env python3
"""Terrain transects across the three fictional stage lines. Offline, after restore.py --check."""
import argparse
import csv
import io
from pathlib import Path
import numpy as np

from terrain import BASE, Heights, REGIONS

OFFSETS = np.array([-9, -6, -5, -4, -3, -2, -1, 0, 1, 2, 3, 4, 5, 6, 9])


def query(terrain, xy):
    """Bilinear heights in north-up, 1 m pixel-centre coordinates."""
    west, south = np.floor(xy.min(axis=(0, 1))).astype(int) - 2
    east, north = np.ceil(xy.max(axis=(0, 1))).astype(int) + 2
    z = terrain.window(int(west), int(north), int(east - west), int(north - south))
    u, v = xy[:, :, 0] - west - .5, north - xy[:, :, 1] - .5
    col, row = np.floor(u).astype(int), np.floor(v).astype(int)
    x, y = u - col, v - row
    a = z[row, col] * (1 - x) + z[row, col + 1] * x
    b = z[row + 1, col] * (1 - x) + z[row + 1, col + 1] * x
    return a * (1 - y) + b * y


def rows(cache, region):
    with (BASE / region / "profile.csv").open() as stream:
        profile = list(csv.DictReader(stream))
    stations = np.array([[float(p[f]) for f in
                          ["s_m", "E_m", "N_m", "grid_deg", "ground_H_m", "cross_ground_4m_pct"]]
                         for p in profile])
    angle = np.radians(stations[:, 3])
    right = np.column_stack([np.cos(angle), -np.sin(angle)])
    xy = stations[:, None, 1:3] + right[:, None, :] * OFFSETS[None, :, None]
    with Heights(cache, region) as terrain:
        z = np.concatenate([query(terrain, xy[j:j+80]) for j in range(0, len(stations), 80)])
    if not np.isfinite(z).all():
        raise ValueError(f"Missing terrain in {region}")
    ground = z[:, len(OFFSETS) // 2]
    dz = z - ground[:, None]
    err = np.max(np.abs(stations[:, 4] - ground))
    measured = 25 * (dz[:, OFFSETS == 2] - dz[:, OFFSETS == -2]).ravel()
    cross_err = np.max(np.abs(stations[:, 5] - measured))
    print(f"{region}: {len(stations)} transects. Maximum ground delta {err:.4f} m. "
          f"Maximum 4 m crossfall delta {cross_err:.3f} percentage points.")
    if err > .025 or cross_err > .55:
        raise ValueError("Check the rounded profile against the source DEM.")
    output = io.StringIO()
    w = csv.writer(output, lineterminator="\n")
    w.writerow(["s_m", "H0_m"] + [f"dH_{'L' if i < 0 else 'R'}{abs(i)}_m" for i in OFFSETS if i])
    for (s, *_), h, v in zip(stations, ground, dz):
        w.writerow([f"{s:.2f}", f"{h:.3f}"] + [f"{d:.3f}" for d in v[OFFSETS != 0]])
    return output.getvalue()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cache", type=Path, required=True)
    parser.add_argument("--region", choices=list(REGIONS))
    parser.add_argument("--export", type=Path, help="Export to a fresh external folder instead of checking.")
    args = parser.parse_args()
    dest = args.export.expanduser().resolve() if args.export else None
    if dest and (BASE == dest or BASE in dest.parents):
        parser.error("Choose a scratch folder outside this fieldbook.")
    if dest:
        dest.mkdir(parents=True, exist_ok=True)
    for name in [args.region] if args.region else REGIONS:
        data = rows(args.cache, name)
        if dest:
            with (dest / f"{name}-sections.csv").open("x", newline="") as out:
                out.write(data)
        else:
            with (BASE / name / "sections.csv").open() as out:
                if out.read() != data:
                    raise ValueError(f"Saved sections differ in {name}")
