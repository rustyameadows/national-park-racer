#!/usr/bin/env python3
"""Recheck the seven hand-selected Artists Palette footprints with the restored 1 m DEM."""
import argparse
import json
from pathlib import Path

import numpy as np
from shapely import contains_xy
from shapely.geometry import Polygon

from terrain import Heights

BASE = Path(__file__).resolve().parent
WEST, NORTH, WIDTH, HEIGHT = 517346, 4024600, 700, 520


def ground(tile, xy):
    """Bilinear sample at easting and northing. Coordinates are in NAD83 UTM 11N."""
    x = xy[..., 0] - WEST - 0.5
    y = NORTH - 0.5 - xy[..., 1]
    col = np.floor(x).astype(int)
    row = np.floor(y).astype(int)
    if col.min() < 0 or row.min() < 0 or col.max() + 1 >= WIDTH or row.max() + 1 >= HEIGHT:
        raise ValueError("Footprint or camera outside the Palette test window.")
    dx, dy = x - col, y - row
    near = (1 - dx) * tile[row, col] + dx * tile[row, col + 1]
    far = (1 - dx) * tile[row + 1, col] + dx * tile[row + 1, col + 1]
    result = near * (1 - dy) + far * dy
    if not np.isfinite(result).all():
        raise ValueError("Restore the Artists 1 m DEM before testing.")
    return result


def visible(tile, eye, targets, eye_height):
    direction = targets - eye[:2]
    dist = np.linalg.norm(direction, axis=1)
    if dist.min() < 1:
        raise ValueError("Choose a camera at least one metre from all of these samples.")
    steps = np.arange(1, dist.max(), dtype=float)
    weight = np.minimum(steps[None, :] / dist[:, None], 1)
    xy = eye[:2] + direction[:, None, :] * weight[..., None]
    camera_h = eye[2] + eye_height
    z = camera_h + (ground(tile, targets)[:, None] + 0.25 - camera_h) * weight
    clear = (ground(tile, xy) <= z) | (weight >= 1)
    return int(np.all(clear, axis=1).sum())


def check(cache, eye_height=1.8, spur=False):
    book = json.loads((BASE / "artists" / "palette-faces.json").read_text(encoding="utf-8"))
    with Heights(cache, "artists") as terrain:
        tile = terrain.window(WEST, NORTH, WIDTH, HEIGHT)
    e = WEST + np.arange(1, WIDTH, 2) + 0.5
    n = NORTH - np.arange(1, HEIGHT, 2) - 0.5
    candidates = np.column_stack([a.ravel() for a in np.meshgrid(e, n)])
    eyes = ("XD10", "XD12", "XD13")
    samples = []
    count = np.zeros(4, dtype=int)
    print("Patch                                  Points    XD10    XD12    XD13")
    for key, piece in book["patches"].items():
        inside = contains_xy(Polygon(piece["ring_EN_m"]), *candidates.T)
        targets = candidates[inside]
        samples.append(targets)
        row = [len(targets)]
        for name in eyes:
            eye = np.array(book["points"][name])
            hits = visible(tile, eye, targets, eye_height)
            expected = piece["rays"][name]["visible"]
            if eye_height == 1.8 and (hits != expected or len(targets) != piece["samples"]):
                raise ValueError(f"{key} from {name} has {hits} visible points, expected {expected}")
            row.append(hits)
        count += row
        print(f"{key} {piece['title']:<35}" + "".join(f"{n:8}" for n in row))
    print(f"{'All patches':<38}" + "".join(f"{n:8}" for n in count))

    if spur:
        registration = json.loads((BASE / "artists" / "registration.json").read_text(encoding="utf-8"))
        print(f"\nVisible samples along the fitted spur at {eye_height:.2f} m above bare earth")
        print("   Station " + "".join(f"{id_:>7}" for id_ in book["patches"]) + "  Total")
        for i, (station, _, e, n, h) in enumerate(registration["windows"]["spur"]["fit"]):
            eye = np.array([e, n, h])
            hits = [visible(tile, eye, targets, eye_height) for targets in samples]
            if eye_height == 1.8 and [station, *hits, sum(hits)] != book["spurStudy"]["samples"][i]:
                raise ValueError(f"Spur visibility changed at station {station}")
            print(f"{station:10.2f} " + "".join(f"{hit:7d}" for hit in hits + [sum(hits)]))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cache", required=True, type=Path)
    parser.add_argument("--eye-height", type=float, default=1.8, help="Eye height in metres above terrain")
    parser.add_argument("--spur", action="store_true", help="Report the reveal at each fitted spur station")
    args = parser.parse_args()
    if not np.isfinite(args.eye_height) or args.eye_height <= 0:
        parser.error("Provide a positive eye height.")
    check(args.cache, args.eye_height, args.spur)
