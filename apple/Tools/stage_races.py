#!/usr/bin/env python3
"""Stage the race worlds, with full-resolution terrain along the raceway."""
import hashlib
import json
from pathlib import Path
import re
import shutil
import sys

CODES = "JOTR OLYM YOSE BRCA ROMO WHSA GRSM YELL ACAD REDW MORA LAVO SUCR".split()


def near_track(page, roads):
    # Same definition as RaceLandscape. Each cell replaces its matching
    # coarse draw and includes the complete skirt at tile boundaries.
    low, high = page["low"], page["high"]
    return any(all(d[i + 6] + d[i + 9] + 15 >= low[i] and
                   d[i + 6] - d[i + 9] - 15 <= high[i] for i in (0, 2)) for d in roads)


def stage_races(source, destination):
    source, destination = Path(source).resolve(), Path(destination).resolve()
    if source == destination or source in destination.parents or destination in source.parents:
        raise ValueError("Race staging requires a separate destination")
    (destination / "pages").mkdir(exist_ok=True, parents=True)
    files = {}
    catalogues = {}

    def add(block):
        for path, _, _, _, size, digest in block["chunks"]:
            path = path[1:] if path.startswith("/") else path
            if not re.fullmatch("[a-f0-9]{64}", digest) or path != "pages/" + digest[:24] + ".bin":
                raise ValueError("Invalid race page path")
            files[path] = (size, digest)

    for code in CODES:
        name = code + ".json"
        course = json.loads((source / name).read_bytes())
        if course["name"] != code or course["version"] != 3:
            raise ValueError("Unexpected race catalogue " + name)
        roads = [d for d in course["draws"] if d[0] == 3]
        if not roads:
            raise ValueError("Missing track in " + name)
        course["pages"] = [p for p in course["pages"] if near_track(p, roads)]
        # The resident instances already include all their original tree models.
        course.pop("crowns", None)
        for mesh in [course] + course["pages"]:
            for block in mesh["files"].values():
                add(block)
        catalogues[name] = course

    maps = json.loads((source / "textures.json").read_bytes())
    for key in ("stone", "loom", "nap", "spray", "cedar"):
        add(maps[key])
    catalogues["textures.json"] = {key: maps[key] for key in ("stone", "loom", "nap", "spray", "cedar")}
    for path, (size, digest) in files.items():
        src, dst = source / path, destination / path
        if src.stat().st_size != size or hashlib.sha256(src.read_bytes()).hexdigest() != digest:
            raise ValueError("Damaged race page " + str(src))
        if not dst.exists() or dst.stat().st_size != size or hashlib.sha256(dst.read_bytes()).hexdigest() != digest:
            shutil.copy2(src, dst)
    shutil.copy2(source / "sunrise.png", destination / "sunrise.png")
    for name, catalogue in catalogues.items():
        (destination / name).write_text(json.dumps(catalogue, separators=(",", ":")))
    print(f"Parkbound • {len(CODES)} races, {len(files)} verified pages, {sum(s for s,_ in files.values())/1048576:.1f} MiB")


if __name__ == "__main__":
    stage_races(sys.argv[1], sys.argv[2])
