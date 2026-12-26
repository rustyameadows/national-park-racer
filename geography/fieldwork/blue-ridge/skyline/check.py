"""Check the Skyline Drive field tables offline with Shapely and pyproj."""
import csv
import json
import math
from pathlib import Path
import re

from pyproj import Transformer
from shapely.geometry import LineString, Point


HERE = Path(__file__).resolve().parent


def read(name):
    return json.loads((HERE / name).read_text(encoding="utf-8"))


def rows(key):
    with (HERE / (key + ".csv")).open(encoding="utf-8", newline="") as stream:
        return list(csv.DictReader(stream))


def require(ok, detail):
    if not ok:
        raise ValueError(detail)


def axis():
    source = {f["id"]: f["geometry"]["coordinates"]
              for f in read("../data/lines.geojson")["features"]}
    to_grid = Transformer.from_crs(4326, 26917, always_xy=True)
    chain = []
    for part in read("../data/assembly.json")["SKY"]:
        xy = [to_grid.transform(*p) for p in source[part["id"]]]
        if part["reverse"]:
            xy.reverse()
        require(not chain or math.dist(chain[-1], xy[0]) < 1e-5, part["id"])
        for p in xy:
            if not chain or p != chain[-1]:
                chain.append(p)
    road = LineString(chain)
    require(abs(road.length - 32374.954) < .001, "SKY source changed")
    return road


def check_obstructions(road, cameras, trials):
    sources = read("returns.json")
    require(len(sources["tiles"]) == 3 and sources["rights"], "LAS register")
    for item in [*sources["inputs"].values(), *sources["tiles"].values()]:
        require(item["url"].startswith("https://") and item["bytes"] > 0 and
                re.fullmatch("[0-9a-f]{64}", item["sha256"]), item["url"])
    for key, src in sources["tiles"].items():
        ranges = [src["header"], *(s["range"] for s in src["segments"]), src["table"]]
        require(0 < src["local_ground"]["points"] < src["local_returns"] < src["las_points"], key)
        require(ranges[0][0] == 0 and ranges[-1][1] == src["bytes"] - 1 and
                sum(end - start + 1 for start, end, _ in ranges) == src["recovery_bytes"], key)
        prev = -1
        for start, end, digest in ranges:
            require(prev < start <= end and re.fullmatch("[0-9a-f]{64}", digest), key)
            prev = end
        for segment in src["segments"]:
            lo, hi = segment["chunks"]
            require(0 <= lo <= hi < math.ceil(src["las_points"] / 50000), key)

    rag = {r["observer"]: r for r in rows("landmarks") if r["name"] == "Old Rag Mountain"}
    far = {r["observer"]: r for r in trials}
    rays = rows("occlusion")
    cases = {(k, label, shift) for k in rag for label in ["Old Rag", "trial"] for shift in [-2, 0, 2]}
    require(len(cases) == len(rays) == 36, "obstruction count")
    for r in rays:
        key, label, shift = r["observer"], r["target"], int(r["lateral_m"])
        cases.remove((key, label, shift))
        ref, angle = (rag[key], "label_deg") if label == "Old Rag" else (far[key], "far_deg")
        require(float(r["grid_deg"]) == float(ref["azimuth_deg"]) and
                float(r["pitch_deg"]) == float(ref[angle]), r)
        count = int(r["near_bins"])
        require(0 <= int(r["primary_near_bins"]) <= count <= int(r["sampled_bins"]) == 58 and
                0 <= int(r["above_bins"]) <= 58 and bool(r["first_near_m"]) == (count > 0), r)
        require(bool(r["p95_above_ground_m"]) == (int(r["above_bins"]) > 0), r)
    moving = rows("approach")
    expected = {area: [*range(lo, hi, 10), hi] for area, lo, hi in [
        ("A", 13675, 13884), ("B", 22450, 22601)]}
    target = (float(rag["A09"]["target_e_m"]), float(rag["A09"]["target_n_m"]))
    require(len(moving) == sum(map(len, expected.values())), "moving camera count")
    for area, stations in expected.items():
        sample = [r for r in moving if r["area"] == area]
        require([int(r["source_s_m"]) for r in sample] == stations, area)
        require(sum(abs(float(r["delta_deg"])) <= 38 for r in sample) == {"A": 3, "B": 8}[area],
                "Review the number of positions with Old Rag inside the frame")
        clear = next((int(r["source_s_m"]) for r in sample if int(r["near_bins"]) == 0), None)
        require(clear == {"A": 13884, "B": 22570}[area], "Review the opening position")
        for r, s in zip(sample, stations):
            xy = road.interpolate(s)
            az = math.degrees(math.atan2(target[0] - xy.x, target[1] - xy.y)) % 360
            begin, end = road.interpolate(s - 7), road.interpolate(s + 7)
            facing = math.degrees(math.atan2(end.x - begin.x, end.y - begin.y)) % 360
            require(abs(facing - float(r["yaw_deg"])) < .006 and
                    abs(az - float(r["delta_deg"]) - float(r["yaw_deg"])) < .011, r)
            require(int(r["sampled_bins"]) == 38 and 0 <= int(r["above_bins"]) <= 38, r)
            counts = [int(r[k]) for k in ("near_left_bins", "near_bins", "near_right_bins")]
            require(min(counts) >= 0 and max(counts) <= 38, r)
            require(bool(r["first_near_m"]) == (counts[1] > 0), r)
            if abs(float(r["delta_deg"])) <= 38:
                require(min(counts) > 0, "Review the in-frame mountain claim")
    for key in rag:
        camera = cameras[key]
        require(float(camera["eye_m"]) == (1.6 if key == "B08" else 2.05), key)


def main():
    road = axis()
    options = read("../options.json")
    raster = read("../data/rasters.json")
    records = read("sources.json")["records"]
    photos = read("photos.json")["images"]
    require(raster["horizon"]["USGS_1_n39w079"]["sha256"] == records["far"]["sha256"],
            "far terrain vintage mismatch")
    for r in [*records.values(), *photos.values()]:
        require(r["url"].startswith("https://") and re.fullmatch("[0-9a-f]{64}", r["sha256"])
                and r["bytes"] > 0 and r["rights"], r["url"])

    footprints = {r["OBJECTID"] for r in records["aerial-sky-q"]["footprints"]}
    for name, entry in read("sources.json")["aerial"]["windows"].items():
        require(name in raster["aerial"] and set(entry["intersecting_primary_footprints"]) <= footprints, name)
    controls = {r["id"]: r for r in rows("controls")}
    cameras = {r["id"]: r for r in rows("observers")}
    require((len(controls), len(cameras)) == (28, 30), "missing or duplicate record")
    for r in [*controls.values(), *cameras.values(), *rows("alignment")]:
        s = float(r["source_s_m"])
        if r["option"]:
            cut = options[{"A": "tunnel", "B": "crest"}[r["option"]]]
            require(cut["start"] <= s <= cut["end"] and
                    abs(s - cut["start"] - float(r["local_s_m"])) < .01, r)
        if "source" in r:
            require(r["source"] in records or r["source"] in raster["aerial"], r)
            p = Point(float(r["e_m"]), float(r["n_m"]))
            require(abs(road.project(p) - s) < .2, r)
        elif "status" in r:
            p = Point(float(r["axis_e_m"]), float(r["axis_n_m"]))
            require(p.distance(road.interpolate(s)) < .01, r)
            if r["status"] == "visible":
                w = raster["aerial"][r["naip_window"]]
                e = w["bounds"][0] + float(r["mid_col_px"]) * w["step"]
                n = w["bounds"][3] - float(r["mid_row_px"]) * w["step"]
                require(abs(Point(e, n).distance(road) - float(r["mid_to_trace_m"])) < .02, r)
                require(abs(p.distance(Point(e, n)) - abs(float(r["mid_right_m"]))) < .025, r)
        else:
            p = Point(float(r["e_m"]), float(r["n_m"]))
            if r["origin"] == "axis":
                require(p.distance(road.interpolate(s)) < .002, r)
            else:
                ref = controls[r["origin"]]
                require(p.distance(Point(float(ref["e_m"]), float(ref["n_m"]))) < .08, r)

    expected = {(k, float(a)) for k, v in cameras.items() for a in v["grid_azimuths_deg"].split()}
    trials = rows("sightlines")
    require(len(trials) == len(expected) == 42 and
            expected == {(r["observer"], float(r["azimuth_deg"])) for r in trials}, "rays")
    for r in trials:
        angle = float(r["far_deg"]) - max(float(r["near_deg"]), float(r["middle_deg"]))
        require(abs(angle - float(r["clearance_deg"])) < .011, r)
    for r in rows("landmarks"):
        v = cameras[r["observer"]]
        e = float(r["target_e_m"]) - float(v["e_m"])
        n = float(r["target_n_m"]) - float(v["n_m"])
        require(abs(math.hypot(e, n) - float(r["distance_m"])) < .06, r)
        require(abs(math.degrees(math.atan2(e, n)) % 360 - float(r["azimuth_deg"])) < .01, r)
    chord = [r for r in rows("portal") if r["proposed_chord_h_m"]]
    require([int(chord[i]["source_s_m"]) for i in [0, -1]] == options["tunnel"]["structures"][0][:2],
            "tunnel chord and option disagree")
    require(max(float(r["ground_minus_chord_m"]) for r in chord) == 54.53, "portal section")
    check_obstructions(road, cameras, trials)
    print(f"Skyline Drive · {len(records)} sources, {len(photos)} photos, {len(trials)} rays, 36 lidar strips, 39 moving samples verified")


if __name__ == "__main__":
    main()
