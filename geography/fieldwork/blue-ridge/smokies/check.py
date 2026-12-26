#!/usr/bin/env python3
"""Check the GRSM observation extracts offline. Python 3.9+, Shapely 2+, pyproj 3+."""
import argparse
from bisect import bisect_right
import csv
import io
import json
import math
from pathlib import Path
import re
import struct
from urllib.parse import parse_qs, urlsplit

from pyproj import Transformer
from shapely.geometry import LineString, Point, MultiLineString, shape
from shapely.ops import linemerge, transform


HERE = Path(__file__).resolve().parent
SERIES = HERE.parent
PARKS = SERIES.parents[1]
project = Transformer.from_crs(4326, 26917, always_xy=True).transform


def load(path):
    return json.loads(path.read_bytes())


def rows(name):
    with (HERE / name).open(encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f))


def require(ok, message):
    if not ok:
        raise ValueError(message)


def check_table(name, records, write):
    data = io.StringIO()
    writer = csv.DictWriter(data, fieldnames=list(records[0]), lineterminator="\n")
    writer.writeheader()
    writer.writerows(records)
    if write:
        (HERE / name).write_bytes(data.getvalue().encode())
    else:
        require(data.getvalue() == (HERE / name).read_text(encoding="utf-8"),
                f"Reconcile measured records in {name}")


def fork_axis():
    sources = {f["id"]: f for f in load(SERIES / "data/lines.geojson")["features"]}
    parts = load(SERIES / "data/assembly.json")["RFM"]
    en = []
    gaps = []
    for i, part in enumerate(parts):
        ll = sources[part["id"]]["geometry"]["coordinates"]
        coords = [project(*coord) for coord in ll]
        if part["reverse"]:
            coords.reverse()
        if en:
            d = math.dist(en[-1], coords[0])
            if d > 0.0001:
                gaps.append((parts[i-1]["id"], part["id"], len(en), d))
        for point in coords:
            if not en or en[-1] != point:
                en.append(point)
        require(abs(LineString(en).length - part["to"]) < 0.002, part["id"])
    require(len(gaps) == 3 and max(g[-1] for g in gaps) < 0.43, f"Inspect RFM joins {gaps}")
    # This file preserves the diagnostic axis for comparison, including known faults.
    # Projecting a point onto a self-crossing line loses the second station.
    # Compare the two flanking segments locally and retain both chainages.
    tests = [(3533.7134, 154.04, 173.32), (4755.7383, 128.03, 156.10), (6540.7369, 177.62, 178.10)]
    for (before, after, i, _), (station, angle1, angle2) in zip(gaps, tests):
        p, a, b, q = en[i-2:i+2]
        s = LineString(en[:i]).length
        bearings = [math.degrees(math.atan2(y[0]-x[0], y[1]-x[1])) for x, y in [(p,a), (a,b), (b,q)]]
        turns = [abs(math.remainder(y-x, 360)) for x, y in zip(bearings, bearings[1:])]
        require(abs(s-station) < 0.002 and abs(turns[0]-angle1) < 0.02 and abs(turns[1]-angle2) < 0.02,
                f"Check raw turns {before} to {after}")
        crossed = LineString([p, a]).intersection(LineString([b, q]))
        if station < 6000:
            require(crossed.is_empty, "Unexpected early overlap")
        else:
            require(crossed.geom_type == "Point", "Review original loop")
            first = s - crossed.distance(Point(a))
            second = s + math.dist(a,b) + crossed.distance(Point(b))
            require(abs(first-6540.5485) < 0.002 and abs(second-6541.3959) < 0.002, "Check crossed reaches")
            print(f"Diagnostic RFM only. Three backsteps, final overlap s{first:.4f} and s{second:.4f}.")
    repair = load(SERIES / "profiles/fork-repair.json")
    require(len(repair["edits"]) == len(gaps), "Review the number of proposed repairs")
    revised = en.copy()
    for (before, after, i, _), edit in reversed(list(zip(gaps, repair["edits"]))):
        midpoint = tuple((x+y)/2 for x,y in zip(en[i-1], en[i]))
        require((before, after) == (edit["after"], edit["before"]) and
                math.dist(midpoint, edit["proposed_EN_m"]) < 0.001, f"Check edit at {before}")
        revised[i-1:i+1] = [midpoint]
    test = LineString(revised)
    require(test.is_simple and abs(test.length - repair["full_length_m"]) < 0.002,
            "Review proposed RFM route")
    axis = LineString(en)
    crop = test.project(axis.interpolate(7900)) - test.project(axis.interpolate(130))
    require(abs(crop - repair["cut_between_same_endpoints_m"]) < 0.002, "Check revised timed proposal")
    require(abs(axis.length - 8334.170) < 0.002 and en[0][1] < en[-1][1], "Check the alternate")
    return axis


def offset(axis, s, left):
    p = axis.interpolate(s)
    a = axis.interpolate(max(0, s - 5))
    b = axis.interpolate(min(axis.length, s + 5))
    return Point(p.x - left * (b.y - a.y) / a.distance(b), p.y + left * (b.x - a.x) / a.distance(b))


def check_evidence(obs):
    refs = rows("sources.csv")
    for row in refs + rows("overstory.csv"):
        require(row["url"].startswith("https://") and int(row["bytes"]) > 0 and
                re.fullmatch("[0-9a-f]{64}", row["sha256"]), f"Reference {row['url']}")
    keys = {r["id"] for r in refs}
    require(len(keys) == len(refs), "Duplicate source key")
    for key, item in obs.items():
        require(key.rstrip("0123456789") in keys, f"Source missing for {key}")
        a = item["attributes"]
        if "GlobalID" not in a:
            p = project(float(a["longitude"]), float(a["latitude"]))
            require(math.dist(p, item["en"]) < 0.002, key)
    return {k: (LineString if isinstance(o["en"][0], list) else Point)(o["en"]) for k, o in obs.items()}


def cove_axis(features, obs):
    roads = [f for k, f in features.items() if obs[k]["attributes"].get("RDNAME") == "Cades Cove Loop Road"]
    axis = linemerge(MultiLineString(roads))
    require(len(roads) == 47 and axis.geom_type == "LineString" and not axis.is_ring, "Check Cades Cove")
    # The geometry links up, but five stored orientations contradict a continuous visitor circuit.
    backwards = {k for k, road in features.items() if obs[k]["attributes"].get("RDNAME") == "Cades Cove Loop Road"
                 and axis.project(Point(road.coords[0])) > axis.project(Point(road.coords[-1]))}
    require(backwards == {"RD98", "RD1254", "RD1255", "RD1270", "RD1271"}, "Review Cades Cove directions")
    print("Cades Cove direction conflicts:", ", ".join(sorted(backwards)))
    p, q = (Point(axis.coords[i]) for i in [0, -1])
    require(326 < p.distance(q) < 328, "Inspect Cades Cove end gap")
    end = q
    additional = 0
    for k in ("RD675", "RD112", "RD97", "RD87"):
        edge = features[k]
        require(Point(edge.coords[-1]).equals(end), f"Disconnected {k}")
        end = Point(edge.coords[0])
        additional += edge.length
    require(end.equals(p), "Cades Cove return")
    print(f"Cades Cove {axis.length:.3f} m + {additional:.3f} m via four entrance links. Gap {p.distance(q):.2f} m.")
    return axis


def controls(axes, features, obs):
    out = []
    for key, p in features.items():
        if p.geom_type != "Point":
            continue
        name, axis = min(axes.items(), key=lambda pair: pair[1].distance(p))
        s = axis.project(p)
        distance = axis.distance(p)
        side = "L" if offset(axis, s, 1).distance(p) < offset(axis, s, -1).distance(p) else "R"
        a = obs[key]["attributes"]
        title = next(a[k] for k in ("RESNAME", "LOC_NAME", "SIGNTEXT", "LABEL", "NAME", "title") if k in a)
        out.append(dict(axis=name, id=key, feature=title, e_m=round(p.x, 2), n_m=round(p.y, 2),
                        s_m=round(s, 2), distance_m=round(distance, 2),
                        side=side if distance >= 1 else "near",
                        xy_accuracy=a.get("XYACCURACY", "unspecified")))
    return sorted(out, key=lambda v: (v["axis"], v["s_m"], v["id"]))


def crossings(axis, features, obs, proposal):
    rows = []
    for key, line in features.items():
        if not key.startswith("WS"):
            continue
        cut = line.intersection(axis)
        if cut.is_empty:
            continue
        river = obs[key]["attributes"].get("GNIS_NAME") or "unnamed"
        for pt in cut.geoms if cut.geom_type == "MultiPoint" else [cut]:
            s = axis.project(pt)
            rows.append(dict(stream_id=key, watercourse=river, s_m=round(s, 2), bridge_id="", line_id="",
                             center_m="", from_m="", to_m="", stream_minus_center_m=""))
    for n in range(8):
        pkey, lkey = f"BP{77+n}", f"BL{82+n}"
        point, line = features[pkey], features[lkey]
        center = axis.project(point)
        lo, hi = sorted(axis.project(Point(line.coords[i])) for i in [0, -1])
        require(axis.distance(point) < 1 and lo <= center <= hi, pkey)
        require(any(a <= lo < hi <= b for a, b, _ in proposal["structures"]), lkey)
        hit = [r for r in rows if lo <= r["s_m"] <= hi]
        require(len(hit) == 1 and not hit[0]["bridge_id"], pkey)
        record = hit[0]
        record.update(bridge_id=pkey, line_id=lkey, center_m=round(center, 2), from_m=round(lo, 2),
                      to_m=round(hi, 2), stream_minus_center_m=round(record["s_m"] - center, 2))
    require(len(rows) == 17, "Check watercourse coverage")
    return sorted(rows, key=lambda v: v["s_m"])


def paths(f, fc, fork):
    require(fc.hausdorff_distance(f["TR87"]) < 0.1, "Fighting Creek alignment changed")
    for u, v in [("TR86", "TR281"), ("TR281", "TR87"), ("TR87", "TR546"), ("TR373", "TR174")]:
        require(f[u].coords[-1] == f[v].coords[0], f"{u} to {v}")
    junction = f["TR43"].intersection(f["TR546"])
    require(junction.geom_type == "Point", "Inspect the Cataract Falls approach")
    a = f["TR86"].length + f["TR281"].length
    b = f["TR546"].project(junction) + f["TR43"].project(f["TS194"]) - f["TR43"].project(junction)
    g = f["TR373"].length + f["TR174"].project(f["P3"])
    print(f"Fighting Creek approach {a:.2f} m + spur to Cataract sign {b:.2f} m. "
          f"Feature 43 to waterfall pin {f['TR43'].distance(f['P2']):.2f} m.")
    print(f"Trillium Gap to projection of Grotto pin {g:.2f} m. Last offset {f['TR174'].distance(f['P3']):.2f} m.")
    for key in ["RD861", "RD867"]:
        l = f[key]
        limits = sorted(fork.project(Point(l.coords[i])) for i in [0, -1])
        print(f"{key} parking branch s{limits[0]:.2f}–{limits[1]:.2f} m")
    print(f"Thousand Drips pin to Cliff Branch {f['P4'].distance(f['WS6738']):.2f} m.")


def camera_timing(fc, features):
    # Use the complete runtime vertices. The display GeoJSON omits detail and
    # the timed distance increases uniformly by sample, not by projected length.
    repo = PARKS.parent
    scale = load(repo / "web/gpu/bundles/GRSM.json")["scale"]
    raw = (repo / "atlas/GRSM/line.dat").read_bytes()
    samples = list(struct.iter_unpack("<7f", raw))
    step = samples[0][6] / (scale * len(samples))
    geographic = Transformer.from_crs(32617, 4326, always_xy=True).transform
    path = [project(*geographic(269920+x/scale, 3952080-z/scale)) for x, _, z, *_ in samples]
    path.append(path[0])
    plan = LineString(path)
    stations = [0.0]
    for a, b in zip(path, path[1:]):
        stations.append(stations[-1] + math.dist(a, b))
    def timed(s):
        i = min(len(samples)-1, bisect_right(stations, s) - 1)
        return step * (i + (s-stations[i])/(stations[i+1]-stations[i]))

    photos = load(SERIES / "data/photos.json")["photos"]
    views = {v["id"]: v for v in rows("views.csv")}
    for key, photo in [("F02", "ownby"), ("F03", "bridge")]:
        v = views[key]
        require(v["url"] == photos[photo]["page"] and v["date"] == photos[photo]["date"], key)
        p = Point(project(float(v["camera_lon"]), float(v["camera_lat"])))
        s = plan.project(p)
        t = timed(s)
        controls = dict(fc_plan_m=fc.project(p), fc_offset_m=fc.distance(p),
                        race_plan_m=s, timed_m=t, race_offset_m=plan.distance(p))
        for k, measured in controls.items():
            require(abs(measured - float(v[k])) < 0.002, f"Check {key} {k}")
        print(f"{key} timed s{t:.2f} m, {plan.distance(p):.2f} m off chart.")
    # Horizontal coincidences only. No surveyed bridge position follows from these.
    for key, expected in {"WS5857": [350.48, 755.09], "WS5594": [510.30, 549.19],
                          "WS4250": [1078.88, 1324.11]}.items():
        crossings = plan.intersection(features[key])
        require(crossings.geom_type == "MultiPoint", key)
        actual = sorted(timed(plan.project(p)) for p in crossings.geoms)
        require(len(actual) == 2 and all(abs(a-b) < 0.01 for a,b in zip(actual, expected)), key)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rebuild", action="store_true", help="replace only the two derived CSVs")
    args = parser.parse_args()
    obs = load(HERE / "observations.json")
    f = check_evidence(obs)
    fork = fork_axis()
    fc = transform(project, shape(load(PARKS / "tour/routes/GRSM.geojson")["features"][0]["geometry"]))
    axes = {"FC": fc, "RFM": fork, "COVE": cove_axis(f, obs)}
    proposal = load(SERIES / "options.json")["fork"]
    require((proposal["start"], proposal["end"]) == (130, 7900), "Check revised finish")
    check_table("controls.csv", controls(axes, f, obs), args.rebuild)
    check_table("crossings.csv", crossings(fork, f, obs, proposal), args.rebuild)
    paths(f, fc, fork)
    camera_timing(fc, f)
    plants = rows("overstory.csv")
    require(len(plants) == 74, "Check vegetation sampling")
    for row in plants:
        pt = offset(axes[row["axis"]], float(row["s_m"]), float(row["left_m"]))
        q = parse_qs(urlsplit(row["url"]).query)["geometry"][0]
        require(pt.distance(Point(float(row["e_m"]), float(row["n_m"]))) < 0.01 and
                pt.distance(Point(*map(float, q.split(",")))) < 0.01, f"Plant sample {q}")
    print(f"{len(obs)} public observations, {len(plants)} cover samples, eight bridge crossings checked offline.")


if __name__ == "__main__":
    main()
