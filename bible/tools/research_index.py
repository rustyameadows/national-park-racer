#!/usr/bin/env python3
"""Serve the same local catalogue and registers as the offline park lookup."""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "geography/fieldwork/index"))
import lookup  # noqa: E402


def collect():
    atlas = lookup.game_atlas()
    places = {}
    for key in [*lookup.PARKS, *lookup.TOPICS]:
        info = lookup.describe(key, False)
        files = info["files"]
        if key in lookup.PARKS:
            files["game"] = list(dict.fromkeys([*info["catalogues"], *files.get("game", [])]))
        places[key] = files
    # The label on the map and the spot where the kart spawns can differ.
    # Use actual atlas labels, including alphanumeric sites, in both searches.
    keys = {v["camp"]: k for k, v in lookup.TOPICS.items() if "camp" in v}
    # Join by file and data row, so a site number can't match a year, a
    # different campground or a coordinate in an unrelated photo record.
    sources = list(lookup.registers())
    source_id = {(path, at): i for i, (path, at, _) in enumerate(sources)}
    matches = {}
    for camp, key in keys.items():
        for path, number, row in lookup.site_rows(key):
            ident = ("G" if camp == "sheep" else "") + row["site"]
            matches.setdefault((key, ident), []).append(source_id[path, f"row {number}"])
    camps = [[keys[v["camp"]], v["id"], v["label"], v["arrival"],
              matches.get((keys[v["camp"]], v["id"]), [])] for v in atlas["camps"]]
    return {"places": places, "camps": camps, "starts": [s["name"] for s in atlas["stops"]],
            "sources": sources}


if __name__ == "__main__":
    print(json.dumps(collect(), ensure_ascii=False, separators=(",", ":"), allow_nan=False))
