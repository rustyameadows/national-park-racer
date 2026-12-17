"""Compare WebGL and desktop review frames. See web/README.md for capture.

Only local QA output is read. Differences are a review order, never a quality
percentage. The two backends have different shadow, fog and reflection passes,
and the simulation can advance between screenshots.
"""
from pathlib import Path
from collections import defaultdict
import argparse
import json
import numpy as np
from PIL import Image

VISITS = ("JOTR", "OLYM", "YOSE")
PARKS = (*VISITS, "BRCA", "REDW", "ACAD", "MORA", "YELL", "ROMO", "SUCR", "WHSA", "GRSM", "LAVO")
SIZE = (1280, 720)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def report(path):
    result = json.loads((path / "report.json").read_text())
    errors = result.get("issues", result.get("errors", []))
    require(not errors, f"{path} reported {errors[:3]}")
    return result


def verify_run(path, launches, captures):
    details = report(path)
    require(len(details["runs"]) == launches, f"{path} needs {launches} scene loads")
    require(len(set(details["captures"])) == len(details["captures"]) == captures,
            f"{path} needs {captures} unique frames")
    require(all((path / f"{name}.png").is_file() for name in details["captures"]),
            f"{path} has missing frames")
    for run in details["runs"]:
        tag = run["tag"]
        state, w, h = run["details"]
        require((w, h) == SIZE and state[0] == tag.split("/")[1], f"Unexpected view for {tag}")
        if state[0] == "race":
            require(state[2] == 0, f"{tag} advanced past the grid")
    return details


def expected(qa):
    main, cast, field = qa / "audit", qa / "cast", qa / "roam"
    a = verify_run(main, 69, 290)
    b = verify_run(cast, 48, 60)
    require(a["url"] == b["url"], "The main and picker runs used different hosts")
    require(len({r["tag"] for r in b["runs"]}) == 48, "Repeated driver selection")
    for i in range(12):
        modes = {(r["tag"].split("/")[0], r["tag"].split("/")[1])
                 for r in b["runs"] if int(r["tag"].split("/")[-1]) == i}
        grid_park = [p for p in PARKS if p != "SUCR"][i]
        require(modes == {(p, "drive") for p in VISITS} | {(grid_park, "race")},
                f"Wrong parks or modes for driver {i}")
    visits = report(field)["parks"]
    for park in VISITS:
        points = visits[park]
        require(points["sectors"] == list(range(16)), f"Missing sectors in {park}")
        require([row[0] for row in points["landed"]] == list(range(16)),
                f"Incomplete landings in {park}")
        require(points["photo"]["size"] == list(SIZE) and points["photo"]["delta"] < 8,
                f"Postcard mismatch in {park}")
        for square in range(16):
            yield field, f"{park}-field-{square:02d}", "Field map"
        yield field, f"{park}-return", "Field map"
        for view in ("drive", "drive1", "drive2", "drive3", "drive0", "air", "map", "walk"):
            yield main, f"{park}-{view}", "Explore"
        for j in range(5):
            yield main, f"{park}-guide{j}", "Guided stops"
    for park in PARKS:
        for weather in ("", "1", "2", "3", "0"):
            yield main, f"{park}-race{weather}", "Starting grids"
    for i in range(12):
        for j in range(8):
            yield main, f"driver-{i:02d}-{j}", "Studio"
        for j in range(1, 8):
            yield main, f"angle-{i:02d}-{j}", "Studio"
        for view in (*VISITS, "seat", "grid"):
            yield cast, f"cast-{i:02d}-{view}", "Driver selection"


def frame(path):
    with Image.open(path) as im:
        require(im.size == SIZE, f"Unexpected size in {path}")
        # Measure the central area. The browser has its own menu button.
        rgb = im.convert("RGB").resize((480, 272), Image.Resampling.LANCZOS)
        return np.asarray(rgb, np.float32)[32:240, 8:-8]


def compare(desktop, browser):
    ref, current = frame(desktop), frame(browser)
    weights = np.array([.2126, .7152, .0722], np.float32)
    actual = current @ weights
    require(actual.std() > 1, f"Blank capture at {browser}")
    # Structural similarity using non-overlapping 8 x 8 luma windows.
    def windows(pixels):
        h, w = pixels.shape
        return pixels.reshape(h // 8, 8, w // 8, 8).transpose(0, 2, 1, 3).reshape(-1, 64)
    x, y = windows(ref @ weights), windows(actual)
    mx, my = x.mean(axis=1), y.mean(axis=1)
    x -= mx[:, None]
    y -= my[:, None]
    light = (2 * mx * my + 6.5025) / (mx * mx + my * my + 6.5025)
    contrast = (2 * (x * y).mean(axis=1) + 58.5225) / (
        (x * x).mean(axis=1) + (y * y).mean(axis=1) + 58.5225)
    return {"luma_similarity": round(float((light * contrast).mean()), 4),
            "mean_absolute_rgb_delta": round(float(np.abs(current - ref).mean()), 3),
            "luma_bias": round(float((my - mx).mean()), 3)}


def drivers(qa):
    def crop(folder, i):
        path = qa / folder / f"cast-{i:02d}-{park}.png"
        with Image.open(path) as im:
            box = im.convert("RGB").crop((508, 290, 777, 605)).resize((74, 88))
            return np.asarray(box, np.float32)
    results = {}
    for park in VISITS:
        ref = np.stack([crop("desktop", i) for i in range(12)])
        active = np.stack([crop("cast", i) for i in range(12)])
        errors = np.abs(active[:, None] - ref[None]).mean(axis=(2, 3, 4))
        results[park] = errors.argmin(axis=1).tolist()
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path, nargs="?", default=Path("qa"))
    qa = parser.parse_args().directory
    groups = defaultdict(list)
    pairs = {}
    for folder, name, kind in expected(qa):
        pair = compare(qa / "desktop" / (name + ".png"), folder / (name + ".png"))
        groups[kind].append((pair["luma_similarity"], name))
        pairs[name] = {"group": kind, **pair}
    require(len(pairs) == 395, "Incomplete comparison")
    matches = drivers(qa)
    (qa / "comparison.json").write_text(json.dumps(
        {"closest_desktop_driver": matches, "pairs": pairs}, indent=2) + "\n")
    for kind, entries in groups.items():
        median = np.median([x for x, name in entries])
        print(f"{kind:20} {len(entries):3} pairs, median {median:.3f}, inspect {sorted(entries)[:3]}")
    for park, nearest in matches.items():
        require(nearest == list(range(12)), f"Review driver choices in {park}, closest matches {nearest}")
    print("All 36 chase views matched the corresponding desktop driver.")


if __name__ == "__main__":
    main()
