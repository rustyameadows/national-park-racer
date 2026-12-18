"""Run independent 60 Hz Godot races and save observations as JSON Lines."""
import argparse
import concurrent.futures
import itertools
import json
import os
from pathlib import Path
import subprocess
import sys
import zlib

PARKS = "JOTR OLYM YOSE BRCA ROMO WHSA GRSM YELL ACAD REDW MORA LAVO SUCR"
ROOT = Path(__file__).resolve().parents[1]


def run(case):
    if case[-1]=="auto":
        # Vary the draw stream by grid but keep it paired across strategies.
        key = "/".join(case[i] for i in (0, 1, 2, 4))
        case = (*case[:-1], str(zlib.crc32(key.encode())))
    command = [os.getenv("GODOT", "godot"), "--headless", "--path", str(ROOT),
               "--single-threaded-scene", "--script", "res://tests/race_runs.gd", "--", *case]
    proc = subprocess.run(command, capture_output=True, text=True, timeout=105)
    rows = [json.loads(line[4:]) for line in proc.stdout.splitlines() if line.startswith("RUN ")]
    if proc.returncode or "ERROR" in proc.stderr or len(rows) != 1 or not rows[0]["finish"]:
        raise RuntimeError(f"{case} failed\n{proc.stderr[:1000]}\n{proc.stdout[:400]}")
    return rows[0]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--parks", default=PARKS, help="Space-separated course codes (default: all 13)")
    parser.add_argument("--drivers", default="0", help="Driver indices 0–11, starting with Maple")
    parser.add_argument("--levels", default="1", help="0 Friendly, 1 Rally, 2 Expert")
    parser.add_argument("--styles", default="cruise line attack", help="cruise, casual, coast, lift, slide, save_lap, line, hold, reserve, attack, plain, items, drift, late")
    parser.add_argument("--start", default="12", help="Grid position 5 or 12")
    parser.add_argument("--delay", default="0", help="Seconds to wait after green")
    parser.add_argument("--surface", default="dry", help="Grip preset dry, wet, snow or grit")
    parser.add_argument("--rules", default="standard", help="Space-separated race rules: standard, boosts, driving")
    parser.add_argument("--seeds", default="2026", help="Integer item seeds or auto for a different seed per grid")
    parser.add_argument("--jobs", type=int, default=4)
    args = parser.parse_args()
    groups = [args.parks, args.drivers, args.levels, args.styles, args.start, args.delay, args.surface, args.rules, args.seeds]
    if args.jobs < 1 or any(not group.split() for group in groups):
        parser.error("Choose at least one worker and one value per dimension.")
    cases = itertools.product(*(group.split() for group in groups))
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.jobs) as pool:
        for n, result in enumerate(pool.map(run, cases), 1):
            print(json.dumps(result, separators=(",", ":")), flush=True)
            print(n, *(result[k] for k in ("park", "level", "driver", "style", "start",
                                          "delay", "surface", "rules", "finish", "time", "lead", "laps", "boosts",
                                          "spins", "recovery")), file=sys.stderr, flush=True)


if __name__ == "__main__":
    main()
