#!/usr/bin/env python3
"""Check the fieldbook offline, without raw downloads. Requires Shapely 2 and pyproj."""
import csv
import json
import math
from pathlib import Path
import re
from urllib.parse import urlsplit

import numpy as np
from pyproj import Transformer
from shapely import transform
from shapely.geometry import LineString, Point, Polygon, shape

BASE = Path(__file__).resolve().parent
GRID = Transformer.from_crs(4326, 26911, always_xy=True)


def check(condition, context):
    if not condition:
        raise ValueError(context)


def parse(file):
    def invalid(value):
        raise ValueError(f"{file}: nonfinite number {value}")
    return json.loads((BASE / file).read_text(encoding="utf-8"), parse_constant=invalid)


def table(file):
    with (BASE / file).open(encoding="utf-8", newline="") as stream:
        return list(csv.DictReader(stream))


def sha(digest):
    return re.fullmatch("[a-f0-9]{64}", digest) is not None


def grid(feature):
    return transform(shape(feature["geometry"]), lambda xy: np.column_stack(GRID.transform(*xy.T)))


def source(record):
    check(sha(record["sha256"]) and int(record["bytes"]) > 0, "Missing source digest or length")
    url = urlsplit(record["url"])
    check(url.scheme == "https" and url.netloc and not url.username, record["url"])


def check_catalogues():
    sources = parse("sources.json")["captures"]
    rasters = parse("rasters.json")
    clouds = parse("point-clouds.json")
    for info in [*sources.values(), *clouds["files"].values(), clouds["ept"]]:
        source(info)
    for key, group in clouds["groups"].items():
        names = group["files"]
        check(names and len(set(names)) == len(names), key)
        check(all(name in clouds["files"] for name in names), key)
    for key, record in rasters.items():
        previous = 0
        for start, stop, digest in record["ranges"]:
            check(previous <= start < stop <= record["bytes"] and sha(digest), key)
            previous = stop
        check(record["ranges"][0][0] == 0, key)
        check(record["kind"] in ("h", "a"), key)
    pictures = table("photo-register.csv")
    check(len(set(row["key"] for row in pictures)) == len(pictures), "Duplicate picture key")
    for row in pictures:
        check(sha(row["reviewed_preview_sha256"]), row["key"])
        for field in ["page", "image_preview", "observation", "rights_on_source"]:
            check(row[field], row["key"])
    print(f"{len(sources)} captures, {len(rasters)} raster sources, "
          f"{len(clouds['files'])} point sources and {len(pictures)} image observations.")
    return sources, rasters, clouds


def region(k, world, sources, rasters, clouds):
    mask = Polygon(world["mask_EN_m"])
    check(mask.is_valid and abs(mask.area * 1e-6 - world["area_km2"]) < 1e-6, k)
    geometry = [f for f in parse("landforms.geojson")["features"] if f["properties"]["region"] == k]
    for feature in geometry:
        poly = grid(feature)
        check(poly.is_valid and mask.buffer(.02).contains(poly), feature["id"])
        if feature["properties"]["kind"] == "game-extent":
            check(poly.buffer(.02).contains(mask), feature["id"])
    expected = {"amboy": 15, "kelso": 7, "artists": 0}
    check(sum(f["properties"]["kind"].endswith("deposit") for f in geometry) == expected[k], k)
    if k == "amboy":
        for feature in parse("amboy/administrative.geojson")["features"]:
            check(mask.buffer(.02).contains(grid(feature)), feature["id"])
    terrain = world["heightAudit"]
    check(terrain["missing"] == 0, k)
    check(sum(i["used"] for i in terrain["tiles"].values()) == terrain["inMaskCentres"], k)
    for key in world["readOrder"]:
        check(rasters[f"{k}/{key}.tif"]["kind"] == "h", key)
    inv = parse(f"{k}/inventory.json")
    check(all(name in sources for name in inv["source"].values()), k)
    stage = parse(f"{k}/stage.json")
    line = LineString(stage["EN_m"])
    length = stage["summary"]["length_m"]
    check(line.is_simple and mask.contains(line) and abs(line.length - length) <= .04, k)
    previous, station = 0, 0.
    ids = set()
    for segment in stage["segments"]:
        check(segment["from_vertex"] == previous and segment["from_m"] == station, segment["id"])
        check(segment["id"] not in ids and segment["to_m"] > station, segment["id"])
        ids.add(segment["id"])
        previous, station = segment["through_vertex"], segment["to_m"]
    check(previous == len(line.coords) - 1 and abs(station - length) < .0015, k)
    profile, sections = table(f"{k}/profile.csv"), table(f"{k}/sections.csv")
    check(len(profile) == len(sections) == stage["summary"]["samples"], k)
    for i, (row, section) in enumerate(zip(profile, sections)):
        station = float(row["s_m"])
        check(section["s_m"] == row["s_m"] and abs(station - min(5*i, length)) < .006, station)
        check(row["source"] in world["readOrder"] and row["segment"] in ids, station)
        xy = Point(float(row["E_m"]), float(row["N_m"]))
        check(line.interpolate(station).distance(xy) < .045, station)
        check(Point(GRID.transform(float(row["longitude"]), float(row["latitude"]))).distance(xy) < .05, station)
        check(abs(float(section["H0_m"]) - float(row["ground_H_m"])) < .025, station)
        crossfall = (float(section["dH_R2_m"]) - float(section["dH_L2_m"])) * 25
        check(abs(crossfall - float(row["cross_ground_4m_pct"])) < .55, station)
        check(all(math.isfinite(float(n)) for n in section.values()), station)
    anchors = parse(f"{k}/anchors.json")["anchors"]
    pins = {a["id"]: a for a in anchors}
    check(len(pins) == len(anchors), k)
    for key, anchor in pins.items():
        p = Point(anchor["ENH_m"][:2])
        check(mask.contains(p) and anchor["heightSource"] in world["readOrder"], key)
        check(p.distance(Point(GRID.transform(*anchor["lonlat"]))) < .05, key)
    for row in table(f"{k}/sightlines.csv"):
        check(row["eye"] in pins and row["target"] in pins, row)
        check(row["terrain_only"] in ["blocked", "close", "clear"], row)
    for key, feature in parse(f"{k}/structures.json")["features"].items():
        name = feature["source"]
        check(clouds["groups"][name]["region"] == k, key)
        check(mask.contains(Point(feature["terrainCentre_ENH_m"][:2])), key)
    controls = parse(f"{k}/field-controls.json")
    registration = parse(f"{k}/registration.json")
    for key, move in registration["pinCorrections"].items():
        check(move["current_ENH_m"] == pins[key]["ENH_m"], key)
    for key, window in registration["windows"].items():
        axis = line if window["axis"] == "stage" else LineString(controls["palette"]["spurTrace_EN_m"])
        fit = np.array(window["fit"])
        check(fit.shape[1] == 5 and np.all(np.diff(fit[:, 0]) > 0) and np.isfinite(fit).all(), key)
        check(0 <= fit[0, 0] and fit[-1, 0] <= axis.length + .03, key)
        check(mask.contains(LineString(fit[:, 2:4])), key)
        for s, shift, e, n, _ in fit:
            p = axis.interpolate(s)
            check(abs(p.distance(Point(e, n)) - abs(shift)) < .04, (key, s))
    if k in ("kelso", "artists"):
        file = "kelso/west.json" if k == "kelso" else "artists/canyon.json"
        extra = parse(file)
        fitted = LineString(extra["EN_m"])
        source_line = LineString(inv["features"][extra["inventoryId"]]["EN_m"])
        check(fitted.is_simple and mask.contains(fitted), file)
        check(abs(fitted.length - extra["fit"]["length_m"]) < .01, file)
        if k == "kelso":
            for coord, dist in zip((fitted.coords[0], fitted.coords[-1]), extra["sourceRange_m"]):
                check(Point(coord).distance(source_line.interpolate(dist)) < .02, file)
        else:
            connector = extra["joins"]
            road = LineString(inv["features"][connector["feature"]]["EN_m"])
            check(road.interpolate(connector["s_m"]).distance(Point(fitted.coords[0])) < .01, file)
            for name, item in extra["controls"].items():
                check(fitted.interpolate(item["s_m"]).distance(Point(item["ENH_m"][:2])) < .02, name)
            for marker in extra["cameraTrials"]:
                check(mask.contains(Point(marker["observer_ENH_m"][:2])), file)
                check(line.interpolate(marker["stage_s_m"]).distance(Point(marker["target_ENH_m"][:2])) < .08, file)
            rows = table("artists/canyon-sections.csv")
            check(abs(float(rows[-1]["s_m"]) - fitted.length) < .01, file)
            for section in rows:
                coord = Point(float(section["E_m"]), float(section["N_m"]))
                check(fitted.interpolate(float(section["s_m"])).distance(coord) < .02, file)
                check(all(math.isfinite(float(n)) for n in section.values()), file)
        roadside = parse(f"{k}/roadside.json")
        check(roadside["epsg"] == 26911 and roadside["region"] == k, k)
        known = set(clouds["groups"]) | set(rasters) | set(parse("sources.json")["privateStudyOnlyNAIP"])
        known.update(row["key"] for row in table("photo-register.csv"))
        if k == "kelso":
            checks = [roadside["kelbaker"], *roadside["trailhead"], *roadside["unplaced"]]
            sign = Point(roadside["kelbaker"]["position_ENH_m"][:2])
            road = controls["kelbakerJunction"]
            for name, axis in (("eastWhite", "eastWhite_EN_m"), ("dashedYellow", "yellowDashedAxis_EN_m")):
                distance = LineString(road[axis]).distance(sign)
                check(abs(distance - roadside["kelbaker"]["offset_m"][name]) < .02, name)
        else:
            faces = parse("artists/palette-faces.json")
            checks = [roadside["entry"], *roadside["gates"], *roadside["offLane"], roadside["firstHill"],
                      roadside["spur"], faces, faces["nearRidge"]]
            check(roadside["entry"]["position_ENH_m"] == pins["XD02"]["ENH_m"], k)
            for item in roadside["gates"]:
                check(abs(item["span_m"] - LineString(item["topAxis_ENH_m"]).length) < .01, item["side"])
            marking = LineString(roadside["spur"]["returnBar_ENH_m"])
            check(Polygon(controls["palette"]["outer_EN_m"]).contains(marking), k)
            check(abs(marking.length - roadside["spur"]["barLength_m"]) < .01, k)
            for item in roadside["offLane"]:
                if "stage_s_m" in item:
                    point = Point(item["position_ENH_m"][:2])
                    check(abs(point.distance(line) - abs(item["right_m"])) < .02, item["id"])
                    check(abs(line.project(point) - item["stage_s_m"]) < .02, item["id"])
            outlines = []
            for name, patch in faces["patches"].items():
                ring = Polygon(patch["ring_EN_m"])
                check(ring.is_valid and mask.contains(ring), name)
                check(abs(ring.area - patch["planArea_m2"]) < .01, name)
                check(all(other.intersection(ring).area == 0 for other in outlines), name)
                for pin, stats in patch["rays"].items():
                    check(pin in pins and 0 <= stats["visible"] <= patch["samples"], pin)
                outlines.append(ring)
            for name, pt in faces["points"].items():
                check(pins[name]["ENH_m"] == pt, name)
            for name, pin in (("P2", "XD14"), ("P6", "XD15")):
                ring = Polygon(faces["patches"][name]["ring_EN_m"])
                check(ring.contains(Point(faces["points"][pin][:2])), name)
            samples = faces["spurStudy"]["samples"]
            fit = registration["windows"]["spur"]["fit"]
            check(len(samples) == len(fit), k)
            for row, step in zip(samples, fit):
                check(row[0] == step[0] and sum(row[1:-1]) == row[-1], row)
                check(len(row) == len(outlines) + 2, row)
            for section in faces["nearRidge"]["sections"]:
                check(np.isfinite(section["H_m"]).all(), section["E_m"])
        for item in checks:
            ids = item["source"] if isinstance(item["source"], list) else [item["source"]]
            check(all(id_ in known for id_ in ids), ids)
            if "position_ENH_m" in item:
                check(mask.contains(Point(item["position_ENH_m"][:2])), item["position_ENH_m"])
    print(f"{k}: {len(anchors)} pins, {len(profile)} paired profiles, "
          f"{len(registration['windows'])} local fits and {length:,.3f} m of stage inside the envelope.")


if __name__ == "__main__":
    catalogues = check_catalogues()
    worlds = parse("worlds.json")["regions"]
    check(set(worlds) == {"amboy", "kelso", "artists"}, "Expected three regions")
    for name, data in worlds.items():
        region(name, data, *catalogues)
    for md in BASE.rglob("*.md"):
        for link in re.findall(r"\]\(([^ )]+)\)", md.read_text(encoding="utf-8")):
            if ":" not in link and not link.startswith("#"):
                check((md.parent / link.split("#")[0]).is_file(), f"{md.name} references {link}")
    print("Offline fieldbook checks passed.")
