"""Replay local above-ground returns along two sets of Skyline Drive views."""
import argparse
import csv
from datetime import datetime, timedelta
from hashlib import sha256
from io import BytesIO
import json
import math
from pathlib import Path
import sys

import laspy
import lazrs
import numpy as np
from pyproj import Proj

from sightlines import near_grid


HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from restore import REPO, check, download

VIEWS = ("A09", "A10", "A11", "B05", "B06", "B08")
# Inverse Virginia North ftUS and forward UTM on GRS80, without a realization shift.
VA = Proj("EPSG:6593")
UTM = Proj("EPSG:26917")
FEET = 1200 / 3937
DISTANCE = 120.


def rows(name):
    with (HERE / name).open() as source:
        return list(csv.DictReader(source))


def views():
    cameras = {r["id"]: r for r in rows("observers.csv")}
    sky = rows("sightlines.csv")
    labels = rows("landmarks.csv")
    for key in VIEWS:
        q = cameras[key]
        rag = next(r for r in labels if r["observer"] == key and r["name"] == "Old Rag Mountain")
        opening = [r for r in sky if r["observer"] == key][-1]
        for target, r, slope in [
            ("Old Rag", rag, "label_deg"), ("trial", opening, "far_deg")
        ]:
            yield (key, target, float(q["e_m"]), float(q["n_m"]),
                   float(q["eye_m"]), float(r["azimuth_deg"]), float(r[slope]))


def unpack(header, variable, compressed, entries):
    data = np.empty(sum(size for size, _ in entries), dtype=header.point_format.dtype())
    lazrs.decompress_points_with_chunk_table(compressed, variable, data.view(np.uint8), entries)
    return data


def filter_points(header, data, tests):
    # Fast rectangle cut in the original State Plane system followed by exact grid tests.
    x = data["X"] * header.scales[0] + header.offsets[0]
    y = data["Y"] * header.scales[1] + header.offsets[1]
    # The source uses LAS 1.2. Omit withheld (128) and synthetic (32) points.
    raw = data["raw_classification"]
    keep = ((raw & 160) == 0) & np.isin(raw & 31, [1, 2, 17, 18])
    stations = {(t[2], t[3]) for t in tests}
    region = np.zeros(len(x), dtype=bool)
    for e, n in stations:
        u, v = VA(*UTM(e, n, inverse=True))
        region |= (np.abs(x - u) < 410) & (np.abs(y - v) < 410)
    keep &= region
    if not keep.any():
        return None
    e, n = UTM(*VA(x[keep], y[keep], inverse=True))
    inside = np.zeros(len(e), dtype=bool)
    for a, b in stations:
        inside |= (e - a) ** 2 + (n - b) ** 2 <= (DISTANCE + 5.) ** 2
    if not inside.any():
        return None
    h = (data["Z"][keep] * header.scales[2] + header.offsets[2]) * FEET
    return np.column_stack((e, n, h, raw[keep] & 31, data["gps_time"][keep]))[inside]


def blocks(folder, source, fetch):
    def get(start, end, digest):
        path = folder / (digest + ".bin")
        check(not path.is_symlink(), f"Refusing a symlink at {path}")
        if not path.exists() and fetch:
            payload = download(source["url"], start, end)
            check(sha256(payload).hexdigest() == digest, "Provider changed the requested bytes")
            with path.open("xb") as f:
                f.write(payload)
        body = path.read_bytes()
        check(len(body) == end - start + 1 and sha256(body).hexdigest() == digest, str(path))
        return body
    header = laspy.LasHeader.read_from(BytesIO(get(*source["header"])))
    check(header.point_format.id == 1, "This reader expects LAS point format 1")
    check(int(header.global_encoding.gps_time_type) == 1, "Expected adjusted standard GPS time")
    check(header.point_count == source["las_points"], "LAS point count changed")
    var = next(v.record_data for v in header.vlrs if v.user_id == "laszip encoded")
    vlr = lazrs.LazVlr(var)
    sizes = lazrs.read_chunk_table_only(BytesIO(get(*source["table"])), vlr)
    chunk = vlr.chunk_size()
    check(chunk == 50000, "Expected 50k fixed-size LASzip chunks")
    for segment in source["segments"]:
        lo, hi = segment["chunks"]
        entries = [(min(chunk, header.point_count - i * chunk), sizes[i][1])
                   for i in range(lo, hi + 1)]
        start, end, digest = segment["range"]
        check(end - start + 1 == sum(size for _, size in entries), "LASzip byte count")
        cloud = unpack(header, var, get(start, end, digest), entries)
        yield header, cloud


def cloud_info(points, height):
    e, n, z, cls, gps = points.T
    ground = np.isin(cls, [2, 18])
    residual = z - height(e, n)
    day = datetime(1980, 1, 6) + timedelta(seconds=1e9 + float(gps.min()) - 16)
    print(f"{len(z)} kept, earliest UTC day {day.date()}, span {float(np.ptp(gps)):.1f} s, "
          f"ground n={sum(ground)}, median delta {np.median(residual[ground]):.3f} m, "
          f"p95 |delta| {np.quantile(abs(residual[ground]), .95):.3f} m", file=sys.stderr)
    return np.column_stack((points, residual))


def evaluate(data, height, test, limit=DISTANCE):
    key, name, x, y, eye, yaw, pitch = test
    east, north, z, cls, _, agl = data.T
    # Keep the same height plane across all three parallel strips.
    a = math.radians(yaw)
    d = (east - x) * math.sin(a) + (north - y) * math.cos(a)
    offset = (east - x) * math.cos(a) - (north - y) * math.sin(a)
    level = height(np.array([x]), np.array([y]))[0] + eye
    residual = z - (level + d * math.tan(math.radians(pitch)) + d ** 2 / 12742000.)
    interval = (d >= 4) & (d < limit)
    elevated = (agl >= 1.5) & (agl <= 55.) & np.isin(cls, [1, 17])
    result = []
    # Count bins with a return, never interpret point density as opacity.
    for shift in (-2, 0, 2):
        strip = interval & (abs(offset - shift) <= 1.)
        upper = strip & elevated & (residual > .75)
        near = strip & elevated & (abs(residual) <= .75)

        def count(mask):
            return len(np.unique((d[mask] // 2).astype(int)))

        result.append([key, name, yaw, pitch, shift, count(strip), count(near), count(upper),
                       count(near & (cls == 1)), round(float(min(d[near])), 1) if near.any() else "",
                       round(float(np.quantile(agl[upper], .95)), 1) if upper.any() else ""])
    return result


def output(points, height, tests):
    writer = csv.writer(sys.stdout, lineterminator="\n")
    writer.writerow("observer target grid_deg pitch_deg lateral_m sampled_bins near_bins above_bins primary_near_bins first_near_m p95_above_ground_m".split())
    for test in tests:
        writer.writerows(evaluate(points[test[0][0]], height, test))


def approach(points, height, tests):
    from check import axis
    road = axis()
    rag = next(r for r in rows("landmarks.csv") if r["name"] == "Old Rag Mountain")
    target = np.array([float(rag[k]) for k in ("target_e_m", "target_n_m")])
    target_z = float(rag["label_ground_m"])
    writer = csv.writer(sys.stdout, lineterminator="\n")
    writer.writerow("area source_s_m yaw_deg delta_deg pitch_deg sampled_bins near_left_bins near_bins near_right_bins above_bins first_near_m".split())
    for key, start, stop in [("A", 13675, 13884), ("B", 22450, 22601)]:
        cameras = np.array([v[2:4] for v in tests if v[0][0] == key])
        for s in [*range(start, stop, 10), stop]:
            xy = np.array(road.interpolate(s).coords[0])
            end = np.array(road.interpolate(s + 7).coords[0])
            begin = np.array(road.interpolate(s - 7).coords[0])
            yaw = math.degrees(math.atan2(*(end - begin))) % 360
            aim = target - xy
            az = math.degrees(math.atan2(*aim)) % 360
            delta = (az - yaw + 180) % 360 - 180
            d = np.linalg.norm(aim)
            along = xy + np.arange(81)[:, None] * aim / d
            distance = np.linalg.norm(along[:, None, :] - cameras[None, :, :], axis=2)
            check(max(distance.min(axis=1)) < 120, "Ray leaves the cloud window")
            level = height(np.array([xy[0]]), np.array([xy[1]]))[0] + 2.05
            pitch = math.degrees(math.atan((target_z - level - d ** 2 / 12742000.) / d))
            test = (key, "Old Rag", *xy, 2.05, az, pitch)
            left, centre, right = evaluate(points[key], height, test, limit=80.)
            writer.writerow([key, s, round(yaw, 2), round(delta, 2), round(pitch, 2),
                             centre[5], left[6], centre[6], right[6], centre[7], centre[9]])


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("cache", type=Path, help="external series cache with the three 2014 ground windows")
    p.add_argument("--fetch", action="store_true", help="retrieve only missing listed point-cloud ranges")
    p.add_argument("--approach", action="store_true", help="write the shorter moving sightline tests instead")
    args = p.parse_args()
    folder = args.cache.resolve() / "skyline-returns"
    check(REPO not in folder.resolve().parents and folder.resolve() != REPO, "Use an external cache")
    if args.fetch:
        folder.mkdir(parents=True, exist_ok=True)
    height = near_grid([args.cache / "heights" / ("old_" + k + ".tif")
                        for k in ("x73y429", "x73y428", "x72y428")])
    tests = list(views())
    obs = {"A": [], "B": []}
    sources = json.loads((HERE / "returns.json").read_text())["tiles"]
    for spec in sources.values():
        selected = []
        for header, samples in blocks(folder, spec, args.fetch):
            local = filter_points(header, samples, tests)
            if local is not None:
                selected.append(local)
        clipped = np.vstack(selected)
        check(len(clipped) == spec["local_returns"], "Review the local window")
        obs[spec["area"]].append(cloud_info(clipped, height))
    report = approach if args.approach else output
    report({key: np.vstack(v) for key, v in obs.items()}, height, tests)


if __name__ == "__main__":
    main()
