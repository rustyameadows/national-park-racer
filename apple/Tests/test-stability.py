"""Reject shimmering, missing footage and featureless frames on the reference routes."""
import json
import math
from pathlib import Path
import sys


def check(report, all_courses=False):
    parks = {"JOTR", "YOSE", "OLYM"}
    if all_courses:
        parks.update("BRCA ROMO WHSA GRSM YELL ACAD REDW MORA LAVO SUCR".split())
    expected = {(park, test) for park in parks for test in ("fixed", "moving")}
    errors = []
    seen = set()
    for row in report:
        key = row["code"], row["test"]
        label = " ".join(key)
        if key in seen:
            errors.append(f"{label} duplicate")
        seen.add(key)
        if key not in expected:
            continue
        if row["pairs"] != (16 if key[1] == "fixed" else 32):
            errors.append(f"{label} incomplete sample")
        # The fraction fields are percentages. Keep the brightness tail and
        # the high-frequency detail check separate from average noise.
        # Sparse courses can have less contrast than tree canopies. Keep a floor even there.
        detail = 2 if key[0] in ("JOTR", "YOSE", "OLYM") else 1.5
        for field, low, high in (("over12", 0, 3), ("over32", 0, 1), ("p99", 0, 30),
                                 ("rms", 0, 6), ("meanEdge", detail, 255)):
            value = row[field]
            if not math.isfinite(value) or not low <= value <= high:
                errors.append(f"{label} {field} = {value:.3f} outside {low}…{high}")
    errors += [f"{park} {test} missing" for park, test in sorted(expected - seen)]
    if errors:
        raise SystemExit("\n".join(errors))
    print(f"PASS • Image stability on {len(parks)} races, stationary and in motion")


if __name__ == "__main__":
    check(json.loads(Path(sys.argv[1]).read_text()), "--all-courses" in sys.argv[2:])
