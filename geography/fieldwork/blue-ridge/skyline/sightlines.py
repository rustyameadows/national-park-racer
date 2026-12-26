"""Sample bare-earth rays from Skyline Drive. See methods.md for inputs and limits."""
import argparse
import csv
import math
from pathlib import Path
import sys

import numpy as np
from pyproj import Transformer
import rasterio
from scipy.ndimage import map_coordinates


def sample(grid, row, col):
    values = map_coordinates(grid, [row, col], order=1, cval=np.nan)
    if not np.all(np.isfinite(values)):
        raise ValueError("coverage gap on ray")
    return values.astype(float)


def near_grid(paths):
    west, north = 727000, 4283500
    grid = np.full((11850, 8000), np.nan, dtype=np.float32)
    for path, (w, s, e, n) in zip(paths, [
        (730000, 4280000, 735000, 4283500),
        (730000, 4271650, 735000, 4280000),
        (727000, 4271650, 730000, 4280000),
    ]):
        with rasterio.open(path) as src:
            if src.crs.to_epsg() != 26917 or not np.allclose(src.res, (1, 1)):
                raise ValueError(f"expected 1 m NAD83 UTM zone 17N at {path}")
            window = src.window(w, s, e, n).round_offsets().round_lengths()
            corner = src.window_transform(window) * (0, 0)
            if math.dist(corner, (w, n)) > .001:
                raise ValueError(f"bad registration at {path}")
            data = src.read(1, window=window, masked=True)
            grid[north - n:north - s, w - west:e - west] = data.filled(np.nan)
    return lambda x, y: sample(grid, north - .5 - y, x - west - .5)


def far_grid(path):
    with rasterio.open(path) as src:
        if src.crs.to_epsg() != 4269:
            raise ValueError("expected NAD83 geographic at far grid")
        grid = src.read(1, masked=True).filled(np.nan)
        inverse = ~src.transform
    project = Transformer.from_crs(26917, 4269, always_xy=True)

    def height(x, y):
        col, row = inverse * project.transform(x, y)
        return sample(grid, row - .5, col - .5)

    return height


def maximum(observer, azimuth, ground, distance):
    e, n, eye = observer
    angle = math.radians(azimuth)
    heights = ground(e + distance * math.sin(angle), n + distance * math.cos(angle))
    slope = (heights - eye - distance ** 2 / 12742000.) / distance
    i = np.argmax(slope)
    return int(distance[i]), math.degrees(math.atan(slope[i]))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("x73y429", type=Path)
    p.add_argument("x73y428", type=Path)
    p.add_argument("x72y428", type=Path)
    p.add_argument("n39w079", type=Path)
    args = p.parse_args()
    near = near_grid([args.x73y429, args.x73y428, args.x72y428])
    far = far_grid(args.n39w079)
    output = csv.writer(sys.stdout, lineterminator="\n")
    output.writerow("observer ground_m azimuth_deg delta_from_tangent_deg near_d_m near_deg middle_d_m middle_deg far_d_m far_deg clearance_deg".split())
    with Path(__file__).with_name("observers.csv").open() as f:
        for row in csv.DictReader(f):
            east, north = float(row["e_m"]), float(row["n_m"])
            ground = near(np.array([east]), np.array([north]))[0]
            obs = east, north, ground + float(row["eye_m"])
            for az in map(float, row["grid_azimuths_deg"].split()):
                delta = (az - float(row["tangent_deg"]) + 180) % 360 - 180
                d1, a1 = maximum(obs, az, near, np.arange(2., 501., 1.))
                d2, a2 = maximum(obs, az, far, np.arange(510., 2001., 15.))
                d3, a3 = maximum(obs, az, far, np.arange(2010., 24001., 15.))
                output.writerow([row["id"], round(ground, 2), az, round(delta, 2),
                                 d1, round(a1, 2), d2, round(a2, 2), d3, round(a3, 2),
                                 round(a3 - max(a1, a2), 2)])


if __name__ == "__main__":
    main()
