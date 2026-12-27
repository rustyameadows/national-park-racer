"""Reject shimmering, missing footage and featureless frames on the reference routes."""
import json
import math
from pathlib import Path
import sys


DISTRICTS = {"VOGS": 10, "AMBO": 12, "KELS": 11, "ARTD": 10,
             "SHEN": 9, "ABBT": 8, "LINN": 7, "SMKY": 14}
STAGES = {"AMBO", "KELS", "ARTD", "SHEN", "LINN"}


def check(report, all_courses=False, require_4k=False, utah=False, district=None, stages=False, ridge=False):
    parks = {"JOTR", "YOSE", "OLYM"}
    if utah:
        district = "VOGS"
    if district:
        parks = {f"{district}-{i:02d}" for i in range(DISTRICTS[district])}
        require_4k = True
    elif ridge:
        parks = {"SHEN", "ABBT", "LINN", "GRSM"}
        require_4k = True
    elif stages:
        parks = STAGES
        require_4k = True
    elif all_courses:
        parks.update("BRCA ROMO WHSA GRSM YELL ACAD REDW MORA LAVO SUCR".split())
        parks.update(STAGES | {"ABBT"})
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
        if require_4k and (row.get("width"), row.get("height")) != (3840, 2160):
            errors.append(f"{label} expected a native 3840 × 2160 capture")
        if row["pairs"] != (16 if key[1] == "fixed" else 32):
            errors.append(f"{label} incomplete sample")
        # The fraction fields are percentages. Keep the brightness tail and
        # the high-frequency detail check separate from average noise.
        # Sparse courses can have less contrast than tree canopies. Keep a floor even there.
        detail = 2 if key[0] in ("JOTR", "YOSE", "OLYM") else 1.5
        # Preserve the reference angular span. Adjacent UHD pixels sample
        # a smaller arc. Never mask the flicker, RMS or brightness checks.
        spatial = "meanEdge" if row.get("height", 900) == 900 else "meanEdgeAt900"
        if district and "skyPercent" in row:
            sky = row["skyPercent"]
            land = row.get("sceneryPercent", -1)
            if not (0 <= sky <= 100 and 0 <= land <= 100 and sky+land <= 100.000001):
                errors.append(f"{label} invalid depth coverage")
            # A steep climb can leave most of this area above the horizon.
            # Require measurable landscape. Judge the same detail floor on
            # actual far surfaces, excluding the kart and horizon edge.
            if sky > 50:
                if land < 10 or "sceneryEdgeAt900" not in row:
                    errors.append(f"{label} not enough distant scenery to check")
                else:
                    spatial = "sceneryEdgeAt900"
                    print(f"{label} • {sky:.1f}% sky • {land:.1f}% scenery • "
                          f"detail {row[spatial]:.3f} on land, {row['meanEdgeAt900']:.3f} overall")
        for field, low, high in (("over12", 0, 3), ("over32", 0, 1), ("p99", 0, 30),
                                 ("rms", 0, 6), (spatial, detail, 255)):
            value = row[field]
            if not math.isfinite(value) or not low <= value <= high:
                errors.append(f"{label} {field} = {value:.3f} outside {low}…{high}")
    errors += [f"{park} {test} missing" for park, test in sorted(expected - seen)]
    if errors:
        raise SystemExit("\n".join(errors))
    category = district+" starts" if district else "races"
    print(f"PASS • Image stability on {len(parks)} {category}, stationary and in motion")


if __name__ == "__main__":
    check(json.loads(Path(sys.argv[1]).read_text()), "--all-courses" in sys.argv[2:],
          "--4k" in sys.argv[2:], "--utah" in sys.argv[2:],
          sys.argv[sys.argv.index("--district")+1] if "--district" in sys.argv[2:] else None,
          "--stages" in sys.argv[2:], "--blue-ridge" in sys.argv[2:])
