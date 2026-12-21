"""Audit full guide coverage and abrupt changes at desert terrain publications."""
import argparse
import json
import math
from pathlib import Path
import struct


def require(ok, why):
    if not ok:
        raise SystemExit(why)


def read(folder, slug, length):
    rows = json.loads((folder / f"{slug}-crossings.json").read_text())
    for side in ("before", "after"):
        path = folder / f"{slug}-{side}.png"
        with path.open("rb") as frame:
            header = frame.read(24)
        require(header.startswith(b"\x89PNG\r\n\x1a\n") and header[12:16] == b"IHDR"
                and header[16:] == struct.pack(">II", 3840, 2160),
                f"{path} must be a native 4K PNG")
    previous = 0
    for row in rows:
        m = row["metres"]
        # A 64 m square is at most 91 m across. Allow some travel
        # around bends, plus the hysteresis on either side of the grid.
        require(0 < m-previous < 125 and m <= length and
                math.isfinite(row["x"]) and math.isfinite(row["z"]),
                f"{slug} missing or disordered crossing at {m:.1f} m")
        require(0 <= row["elevationChange"] < 0.05, f"{slug} ground shift at {m:.1f} m")
        require(0 <= row["changedPercent"] <= 100, f"{slug} invalid pixel delta at {m:.1f} m")
        previous = m
    require(rows and 0 <= length-previous < 125, f"{slug} ended early")
    return rows


def summary(rows):
    values = sorted(row["changedPercent"] for row in rows)
    return [values[math.ceil(len(values)*p/100)-1] for p in (50, 95, 99, 100)]


def main():
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("atlas", type=Path, help="Staged district atlas, e.g. VOGS-atlas.json")
    args.add_argument("captures", type=Path)
    args.add_argument("--baseline", type=Path, help="Reference run of these same guides")
    opt = args.parse_args()
    atlas = json.loads(opt.atlas.read_text())
    guides = {g["stop"]: g["span"] for g in atlas["guides"]}
    expected = {"VOGS": set(range(10)), "AMBO": {1, 2, 9, 10}, "KELS": {1, 2, 3}, "ARTD": set(range(1, 9))}
    require(set(guides) == expected.get(atlas["code"]) and len(guides) == len(atlas["guides"]),
            "Missing or duplicate district guides")
    all_rows, baseline = [], []
    for i, length in sorted(guides.items()):
        slug = f"{i:02d}"
        rows = read(opt.captures, slug, length)
        all_rows.extend(rows)
        if opt.baseline:
            old = read(opt.baseline, slug, length)
            require(len(old) == len(rows) and
                    all(abs(a[k]-b[k]) < 0.01 for a, b in zip(old, rows) for k in ("metres", "x", "z")),
                    f"{slug} does not cover the same locations as the baseline")
            baseline.extend(old)
        worst = max(rows, key=lambda q: q["changedPercent"])
        print(f"{slug} · {len(rows):3d} pairs · max {worst['changedPercent']:.3f}% at {worst['metres']:.1f} m")
    print("Native background pixels changing by >12 luma units · median / p95 / p99 / max")
    if baseline:
        print("Earlier", " / ".join(f"{p:.4f}%" for p in summary(baseline)))
    median, p95, p99, peak = summary(all_rows)
    print("Current", " / ".join(f"{p:.4f}%" for p in (median, p95, p99, peak)))
    require(median <= 0.15 and p95 <= 0.6 and p99 <= 1 and peak <= 2,
            "Inspect the route's worst native pair for a geometry, foliage or lighting jump")
    height = max(r["elevationChange"] for r in all_rows)
    print(f"PASS • {len(guides)} drives • {sum(guides.values()):.1f} m • {len(all_rows)} pairs • "
          f"max elevation shift {height:.4f} m")


if __name__ == "__main__":
    main()
