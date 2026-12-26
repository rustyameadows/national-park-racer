#!/usr/bin/env python3
"""Check the BLRI evidence against the shared Blue Ridge survey, entirely offline."""

import argparse
import csv
import math
import sys
from pathlib import Path

import numpy as np
from shapely.geometry import Point

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from measure import GEO, NEAR, PROJECT, SOURCES, read_ground, read_lines, sample


def rows(filename):
    with (HERE / f"{filename}.csv").open(encoding="utf-8", newline="") as stream:
        yield from csv.DictReader(stream)


def check_value(found, target, tolerance=0.011):
    if abs(found - float(target)) <= tolerance:
        return
    raise ValueError(f"Measured {found}, expected {target} within {tolerance}")


def check_inventory(axes):
    for record in rows("inventory"):
        line = axes[record["axis"]]
        lon, lat = float(record["pin_lon_deg"]), float(record["pin_lat_deg"])
        p = Point(PROJECT.transform(lon, lat))
        s = line.project(p)
        q = line.interpolate(s)
        check_value(s, record["nearest_s_m"])
        check_value(line.distance(p), record["pin_offset_m"])
        check_value(q.x, record["nearest_E_m"])
        check_value(q.y, record["nearest_N_m"])
        x, y = GEO.transform(p.x, p.y)
        check_value(x, lon, 1e-7)
        check_value(y, lat, 1e-7)
    for record in rows("access"):
        line = axes[record["axis"]]
        for end in ("start", "end"):
            p = Point(float(record[f"{end}_E_m"]), float(record[f"{end}_N_m"]))
            check_value(line.distance(p), record[f"{end}_offset_m"])
            # Endpoints near the Abbott seam can round onto the other end.
            s = line.project(p)
            delta = s - float(record[f"nearest_{end}_s_m"])
            check_value(math.remainder(delta, line.length) if line.is_ring else delta, 0, .03)


def check_plan(lake):
    def design(p):
        x, y = float(p["fig195_col"]), float(p["fig195_row"])
        return [[x, -y, 1, 0], [y, x, 0, 1]]

    def aerial(p):
        return [float(p["AP_col"]), float(p["AP_row"])]

    def position(u, v):
        return Point(623100 + .6 * (u + .5), 4145600 - .6 * (v + .5))

    plan = list(rows("plan-fit"))
    controls = [p for p in plan if p["role"] == "fit"]
    params = np.linalg.lstsq(np.vstack([design(p) for p in controls]),
                             np.ravel([aerial(p) for p in controls]), rcond=None)[0]
    for p in plan:
        q = position(*(np.array(design(p)) @ params))
        check_value(q.x, p["estimate_E_m"])
        check_value(q.y, p["estimate_N_m"])
        check_value(lake.project(q), p["estimate_s_m"])
        if p["AP_col"]:
            known = position(*aerial(p))
            check_value(known.distance(q), p["residual_m"])
            check_value(lake.project(known), p["AP_s_m"])


def check_spans():
    for row in rows("dimensions"):
        check_value(float(row["feet"]) * .3048 + float(row["inches"]) * .0254,
                    row["metres"], .0001)
    station = 27678.5
    for support in rows("linn-spans"):
        preceding = float(support["preceding_ft"])
        station += preceding
        check_value(station, 100 * float(support["station_hundreds_ft"])
                    + float(support["station_remainder_ft"]))
        check_value(preceding * .3048, support["preceding_m"], .0001)
        check_value((station - 27678.5) * .3048, support["cumulative_m"], .0001)
    check_value(station, 28921.5)


def check_offsets(road, ground):
    # Repeat ground samples at the indicated offsets. Candidate selection
    # and the separate aerial color test are described in the local study.
    for row in rows("pky-checks"):
        s = float(row["PKY_s_m"])
        stations = np.array([s - 10, s, s + 10])
        def at(ds):
            return np.array([road.interpolate(u + ds).coords[0] for u in stations])
        tangent = at(5) - at(-5)
        right = np.column_stack([tangent[:, 1], -tangent[:, 0]])
        right /= np.linalg.norm(right, axis=1)[:, None]
        for key, offset in (("TNM", 0.), ("bench", float(row["bench_right_m"]))):
            z = sample(ground, NEAR["windows"]["peaks"], at(0) + offset * right)
            check_value(z[1], row[key + "_ground_m"])
            check_value((z[2] - z[0]) * 5, row[key + "_grade_pct"], .051)


def check_rays(axes, cache):
    terrain = {}
    for ray in rows("sightlines"):
        origin = np.array([float(ray[c]) for c in ("E_m", "N_m")])
        target = np.array([float(ray[c]) for c in ("target_E_m", "target_N_m")])
        observer = ray["observer"]
        site = "peaks" if observer in ("PKY", "LAK") else "linn"
        if observer in axes:
            p = axes[observer].interpolate(float(ray["local_s_m"]))
            check_value(p.distance(Point(origin)), 0)
        if ray["target"].startswith("LNV "):
            q = axes["LNV"].interpolate(float(ray["target"].split()[1]))
            check_value(q.distance(Point(target)), 0)
        d = np.linalg.norm(target - origin)
        check_value(d, ray["plan_distance_m"], .051)
        check_value(math.degrees(math.atan2(*(target - origin))) % 360,
                    ray["grid_azimuth_deg"], .051)
        if cache is None:
            continue
        if site not in terrain:
            terrain[site] = read_ground(cache, site, SOURCES[site])
        t = np.r_[np.arange(0., d, 1.), d]
        points = origin + (target - origin) * (t / d)[:, None]
        z = sample(terrain[site], NEAR["windows"][site], points)
        if not np.isfinite(z).all():
            raise ValueError(f"Missing terrain on {observer} at {ray['local_s_m']}")
        eye = z[0] + float(ray["eye_offset_m"])
        k = np.argmax((z[1:-1] - eye) / t[1:-1]) + 1
        check_value(eye, ray["eye_NAVD88_m"])
        check_value(z[-1], ray["target_ground_NAVD88_m"])
        check_value(math.degrees(math.atan2(z[-1] - eye, d)), ray["ground_pitch_deg"], .051)
        check_value(t[k], ray["limiting_sample_m"], .051)
        check_value(eye + d * (z[k] - eye) / t[k], ray["tangent_height_at_target_NAVD88_m"])

    if cache is not None:
        check_offsets(axes["PKY"], terrain["peaks"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cache", type=Path, help="Regional survey cache including heights/")
    args = parser.parse_args()
    lines, _ = read_lines()
    check_inventory(lines)
    check_plan(lines["LAK"])
    check_spans()
    check_rays(lines, args.cache)
    print("BLRI source controls, plan fit, spans and ray bearings verified.")
    print("Terrain rays and Parkway section grades verified." if args.cache else
          "Add --cache PATH to repeat terrain rays and Parkway sections.")
