"""Reject shimmering, missing footage and featureless frames on the reference routes."""
import json
import math
from pathlib import Path
import sys


DISTRICTS = {"VOGS": 10, "AMBO": 12, "KELS": 11, "ARTD": 10,
             "SHEN": 9, "ABBT": 8, "LINN": 7, "SMKY": 14,
             "AKAK": 11, "HILO": 13, "HAVO": 15, "COCR": 14,
             "BOQU": 15, "CHIS": 15, "ROSS": 15, "ELEN": 15,
             "WACA": 15, "BONI": 15, "WUPA": 15, "GRCA": 15,
             "BALD": 15, "MEND": 15, "PSUR": 18, "LEOC": 18,
             "AMPH": 17, "HOGB": 17, "LCYN": 17, "BURR": 17,
             "GOOS": 17, "VALL": 17, "MOKI": 17, "NABR": 17,
             "DIAB": 17, "DECP": 17, "EBEY": 17, "SEQU": 17, "KICA": 17, "TIOG": 17}
CANYON_COUNTRY = {"GOOS", "VALL", "MOKI", "NABR"}
BIG_BEND = {"BOQU", "CHIS", "ROSS", "ELEN"}
STAGES = {"SEQU", "KICA", "TIOG", "DIAB", "DECP", "AMBO", "KELS", "ARTD", "SHEN", "LINN", "HAVO", "COCR", "WACA", "WUPA", "GRCA", "PSUR", "LEOC", "HOGB", "LCYN", "BURR"} | BIG_BEND | CANYON_COUNTRY


def check(report, all_courses=False, require_4k=False, utah=False, district=None, stages=False, ridge=False, island=False, views=None, bend=False, canyon=False, california=False, staircase=False, mesa=False, passage=False, sierra=False):
    parks = {"JOTR", "YOSE", "OLYM"}
    if utah:
        district = "VOGS"
    if district:
        count = DISTRICTS[district] if views is None else len(views[district])
        if not count:
            raise SystemExit(f"{district} empty camera list")
        parks = {f"{district}-{i:02d}" for i in range(count)}
        require_4k = True
    elif sierra:
        parks = {"SEQU", "KICA", "YOSE", "TIOG"}
        require_4k = True
    elif passage:
        parks = {"DIAB", "DECP", "EBEY", "OLYM"}
        require_4k = True
    elif mesa:
        parks = CANYON_COUNTRY
        require_4k = True
    elif staircase:
        parks = {"BRCA", "HOGB", "LCYN", "BURR"}
        require_4k = True
    elif california:
        parks = {"REDW", "MEND", "PSUR", "LEOC"}
        require_4k = True
    elif canyon:
        parks = {"WACA", "SUCR", "WUPA", "GRCA"}
        require_4k = True
    elif bend:
        parks = BIG_BEND
        require_4k = True
    elif island:
        parks = {"AKAK", "HILO", "HAVO", "COCR"}
        require_4k = True
    elif ridge:
        parks = {"SHEN", "ABBT", "LINN", "GRSM"}
        require_4k = True
    elif stages:
        parks = STAGES
        require_4k = True
    elif all_courses:
        parks.update("BRCA ROMO WHSA GRSM YELL ACAD REDW MORA LAVO SUCR".split())
        parks.update(STAGES | {"EBEY", "ABBT", "AKAK", "HILO", "MEND"})
    tests = ("panorama",) if views is not None else ("fixed", "moving")
    expected = {(park, test) for park in parks for test in tests}
    errors = []
    seen = set()
    for row in report:
        key = row["code"], row["test"]
        label = " ".join(key)
        if key in seen:
            errors.append(f"{label} duplicate")
        seen.add(key)
        if key not in expected:
            if views is not None:
                errors.append(f"{label} unexpected panorama")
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
        if views is not None:
            # An open bay and a close bank have different amounts of water
            # and sky. Always check detail on scenery beyond five metres.
            if "skyPercent" not in row:
                errors.append(f"{label} missing depth buffer")
            detail = 1.0
        if district and "skyPercent" in row:
            sky = row["skyPercent"]
            land = row.get("sceneryPercent", -1)
            if not (0 <= sky <= 100 and 0 <= land <= 100 and sky+land <= 100.000001):
                errors.append(f"{label} invalid depth coverage")
            # A steep climb can leave most of this area above the horizon.
            # Require measurable landscape. Judge the same detail floor on
            # actual far surfaces, excluding the kart and horizon edge.
            if sky > 50 or views is not None:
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
    if views is not None:
        print(f"PASS • {len(parks)} panning {district} cameras with 32 full-frame pairs each")
        return
    category = district+" starts" if district else "races"
    print(f"PASS • Image stability on {len(parks)} {category}, stationary and in motion")


if __name__ == "__main__":
    views = None
    if "--view-sweep" in sys.argv[2:]:
        if "--district" not in sys.argv[2:]:
            raise SystemExit("Specify --district CODE with --view-sweep CAMERAS.json")
        views = json.loads(Path(sys.argv[sys.argv.index("--view-sweep")+1]).read_text())
    check(json.loads(Path(sys.argv[1]).read_text()), "--all-courses" in sys.argv[2:],
          "--4k" in sys.argv[2:], "--utah" in sys.argv[2:],
          sys.argv[sys.argv.index("--district")+1] if "--district" in sys.argv[2:] else None,
          "--stages" in sys.argv[2:], "--blue-ridge" in sys.argv[2:], "--island-time" in sys.argv[2:], views,
          "--big-bend" in sys.argv[2:], "--grand-canyon" in sys.argv[2:], "--california" in sys.argv[2:],
          "--grand-staircase" in sys.argv[2:], "--canyon-country" in sys.argv[2:], "--pacific-passage" in sys.argv[2:],
          "--high-sierra" in sys.argv[2:])
