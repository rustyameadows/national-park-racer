#!/usr/bin/env python3
"""Read the park archive from this checkout. No downloads, rebakes or local catalogue cache."""

import argparse
import csv
import json
import math
from pathlib import Path
import re
import subprocess
import sys
import unicodedata

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
FIELD = "geography/fieldwork/"
JT = FIELD + "joshua-tree/"
CAMPS = JT + "camps/"
GPU = ROOT / "web/gpu"
# Reuse the game's catalogue decoder. No NumPy is needed for reference lookups.
sys.dont_write_bytecode = True
sys.path.insert(0, str(GPU))
import assetio


def load(path):
    return json.loads((ROOT / path).read_bytes())


def rows(path):
    with (ROOT / path).open(encoding="utf-8-sig", newline="") as handle:
        yield from csv.DictReader(handle)


DATA = load(HERE / "catalog.json")
PARKS, TOPICS = DATA["parks"], DATA["topics"]
LOCK = load("web/gpu/asset-lock.json")
SUPPORT = load("web/gpu/support/index.json")
SECTIONS = ("read", "evidence", "build", "game", "review", "guide")


def require(ok, explanation):
    if not ok:
        raise ValueError(explanation)


def normalized(text):
    ascii_text = unicodedata.normalize("NFKD", text).encode("ascii", "ignore").decode()
    return " ".join(re.findall(r"[a-z0-9]+", ascii_text.lower().replace("'", "")))


def identify(query):
    term = normalized(query)
    require(term, "Enter a place, feature or game code.")
    exact, partial = [], []
    for items in [TOPICS, PARKS]:
        for key, row in items.items():
            names = [key, row["name"], *row["aliases"], row.get("race"), row.get("explore")]
            words = [normalized(name) for name in names if name]
            if term in words:
                exact.append(key)
            elif any(term in word for word in words):
                partial.append(key)
    # Use the specific feature for e.g. Hidden Valley and the code for the whole park.
    if len(exact) == 2 and exact[-1] == "JOTR" and exact[0] in TOPICS:
        return exact[0]
    results = exact or partial
    require(results, f"No indexed place for {query!r}. Run without a name to see the available places.")
    require(len(results) == 1, "Choose a specific place or code: " + ", ".join(results))
    return results[0]


def files(code, topic=None):
    """Expand only declared study patterns. No recursive sweep of a user's cache."""
    park = PARKS[code]
    out = {section: [] for section in SECTIONS}
    fmt = dict(code=code, lower=code.lower(), area=park.get("area", ""), district=park.get("district", code))

    def collect(record):
        for name in SECTIONS:
            for pattern in record.get(name, []):
                expression = pattern.format(**fmt)
                require(".." not in Path(expression).parts, expression)
                hits = [f for f in sorted(ROOT.glob(expression))
                        if f.is_file() and not f.name.startswith(".") and not f.is_symlink()]
                require(hits, f"{code} has no file matching {expression}")
                for item in hits:
                    out[name].append(item.relative_to(ROOT).as_posix())

    def add(record, feature=True):
        if feature:
            collect(record)
        for key in record["groups"]:
            collect(DATA["groups"][key])

    if topic:
        add(TOPICS[topic])
        collect({"evidence": [JT + "sources.csv", FIELD + "surveys.csv"]})
        if topic == "camps":
            for item in TOPICS.values():
                if item.get("camp"):
                    add(item)
    else:
        add(park, False)
        if code == "JOTR":
            for item in TOPICS.values():
                add(item)
    return {name: list(dict.fromkeys(paths)) for name, paths in out.items() if paths}


def layers(code, pages=False):
    """Return only the place-specific packs. Shared textures, drivers and gauge belong to the full game."""
    # Redwood, Sunset Crater and Fighting Creek keep their race packs.
    # Their visits have separate catalogues and survey origins.
    keys = {code, PARKS[code].get("district", code)}
    tags = [tag for tag in LOCK["catalogues"] if tag.split("-")[0] in keys]
    support = {name: entry for name, entry in SUPPORT.items() if name.startswith(code)}
    result = {"catalogues": ["web/gpu/bundles/" + tag + ".json" for tag in tags],
              "support": {name: ["web/gpu/support/" + row[0] for row in
                                 (entry[3] if len(entry) == 4 else [entry])] for name, entry in support.items()}}
    if pages:
        packed = set()
        for tag in tags:
            descriptor = assetio.catalogue(tag)
            expected = LOCK["catalogues"][tag]
            require(assetio.sha(assetio.canonical(descriptor)) == expected["sha256"], f"Changed {tag} catalogue")
            # assets use absolute draw offsets but page files are relative to the catalogue.
            parts = {chunk[0]: chunk[4] for block in assetio.records(descriptor) for chunk in block["chunks"]}
            require(len(parts) == expected["pages"] and sum(parts.values()) == expected["bytes"], tag)
            for part, size in parts.items():
                require((GPU / "bundles" / part).stat().st_size == size, f"{tag} missing or short: {part}")
                packed.add("web/gpu/bundles/" + part)
        result["pages"] = sorted(packed)
    return result


def by_region():
    """Partition only the recorded rows. Tile boxes never imply complete coverage."""
    groups = DATA["regional_sources"]
    assigned = {k: [] for k in groups}
    for row in rows(FIELD + "surveys.csv"):
        ident = row["source_id"]
        if ident == "region/orthos/usgs.json":
            for group in assigned.values():
                group.append(row)
            continue
        tile = re.fullmatch(r"region/ortho/(\d+)/(\d+)-(\d+)\.jpg", ident)
        stem = Path(ident).stem
        owners = []
        for code, spec in groups.items():
            hit = ident.startswith((f"region/{code}/", f"region/source/{code}-", f"region/orthos/{code}-"))
            if tile:
                level, i, j = tile.groups()
                if level in spec["tiles"]:
                    left, right, top, bottom = spec["tiles"][level]
                    hit = left <= int(i) <= right and top <= int(j) <= bottom
            elif ident.startswith("region/sight/"):
                hit = stem.split("-")[0] in spec["sight"]
            elif ident.startswith("region/classes/"):
                hit = any(f"_{box}_" in stem for box in spec["worldcover"])
            elif ident.startswith("region/elevation/"):
                hit = stem in spec["elevation"]
            if hit:
                owners.append(code)
        require(len(owners) == 1, f"Check registered park for {ident}: {owners}")
        assigned[owners[0]].append(row)
    return assigned


def registers():
    """The locator identifies a CSV record number (header excluded) or a JSON key/array index."""
    # Studies declare registers without adding unbuilt places to the playable inventory.
    for manifest in sorted((ROOT / FIELD).glob("*/study.json")):
        for key, sections in load(manifest).get("registers", {}).items():
            file = (manifest.parent / key).resolve()
            require(manifest.parent in file.parents, "Study register must be in its own folder")
            relative = str(file.relative_to(ROOT))
            if file.suffix == ".csv":
                for number, row in enumerate(rows(relative), 1):
                    yield relative, "row " + str(number), row
            else:
                content = load(relative)
                for section in sections:
                    entries = content
                    for field in section.split("/") if section else ():
                        entries = entries[field]
                    if isinstance(entries, list):
                        for number, feature in enumerate(entries):
                            if isinstance(feature, dict) and feature.get("type")=="Feature":
                                # Some Utah overlooks have both a numeric feature ID
                                # and an agency code in properties.id. Index both.
                                props = feature["properties"]
                                key = "feature_id" if "id" in props else "id"
                                feature = {key: feature.get("id"), **props}
                            yield relative, f"{section}/{number}", feature
                    elif isinstance(entries, str):
                        yield relative, section, entries
                    else:
                        for label, row in entries.items():
                            yield relative, "/".join(filter(None, [section, label])), row
    for relative in (FIELD + "surveys.csv", JT + "sources.csv", JT + "skull-rock/album.csv",
                     JT + "skull-rock/context.csv", JT + "skull-rock/views.csv",
                     FIELD + "mojave/photo-register.csv",
                     *(path.relative_to(ROOT).as_posix()
                       for folder in ("survey", "first-pass", "sources")
                       for path in sorted((ROOT / CAMPS / folder).glob("*.csv")))):
        for number, row in enumerate(rows(relative), 1):
            yield relative, "row " + str(number), row
    for relative, key in (("cedar-mesa/views.json", None), ("cedar-mesa/rasters.json", None),
                          ("mojave/sources.json", "captures"), ("mojave/rasters.json", None),
                          ("mojave/sources.json", "privateStudyOnlyNAIP"),
                          ("mojave/point-clouds.json", "files"), ("mojave/horizon.json", None),
                          ("joshua-tree/stations/geology.json", "sources"),
                          *((f"joshua-tree/stations/guides/{name}.json", key)
                            for name in ("corridor", "sheep") for key in ("features", "geospatial"))):
        source = load(FIELD + relative)
        if key:
            source = source[key]
        for label, row in (source.items() if isinstance(source, dict) else enumerate(source)):
            yield FIELD + relative, "/".join(filter(None, [key, str(label)])), row
    cloud = FIELD + "mojave/point-clouds.json"
    yield cloud, "ept", load(cloud)["ept"]
    for path in sorted((ROOT / CAMPS / "survey").glob("*.json")):
        data = load(path)
        if isinstance(data, dict):
            for key, row in data.items():
                if key.startswith("source") and isinstance(row, str) and row.startswith("http"):
                    yield path.relative_to(ROOT).as_posix(), key, row
    for relative in ("nps-images.json", "field-images.json"):
        src = CAMPS + "sources/" + relative
        for camp, data in load(src).items():
            for key, row in (data.items() if isinstance(data, dict) else enumerate(data)):
                yield src, f"{camp}/{key}", row
    for relative in ("geography/dem/hidden.json", "geography/dem/jtree.json",
                     "geography/ortho/naip.json", "geography/far/sources.json",
                     "game-guide/measurements/sources.json"):
        for name, item in load(relative).items():
            if isinstance(item, (dict, list)):
                yield relative, name, item
    yield FIELD + "cedar-mesa/roads.json", "source", load(FIELD + "cedar-mesa/roads.json")["source"]
    for path in sorted((ROOT / "geography/explore").glob("*-*.json")):
        data = load(path)
        for field in ("queries", "source"):
            if field in data:
                yield path.relative_to(ROOT).as_posix(), field, data[field]
    for path in sorted((ROOT / "geography/tour/routes").glob("*.json")):
        yield path.relative_to(ROOT).as_posix(), "route", load(path)
    for path in sorted((ROOT / "geography/tour/terrain").glob("*/info.json")):
        yield path.relative_to(ROOT).as_posix(), "grid", load(path)


def check_sources():
    """Each recorded geography URL must be discoverable, regardless of availability today."""
    def urls(value):
        if isinstance(value, str):
            yield from re.findall(r'https?://[^\\\s"<>]+', value)
        elif isinstance(value, (dict, list, tuple)):
            for item in (value.values() if isinstance(value, dict) else value):
                yield from urls(item)
    known, locators, observed = set(), set(), set()
    for path, label, row in registers():
        require((path,label) not in locators, f"Duplicate {path} {label}")
        locators.add((path,label))
        known.update(urls(row))
    roots = [ROOT/"geography"/folder for folder in ("dem","explore","far","ortho","regions","tour")]
    roots += [ROOT/FIELD/folder for folder in ("cedar-mesa","joshua-tree","mojave")]
    roots += [p.parent for p in (ROOT/FIELD).glob("*/study.json")]
    paths = set((ROOT/"geography").glob("*")) | set((ROOT/FIELD).glob("*"))
    paths.update(path for folder in roots for path in folder.rglob("*"))
    for path in paths:
        if not path.is_file() or path.suffix not in {".json",".geojson",".csv"}:
            continue
        entries = rows(path) if path.suffix==".csv" else [load(path)]
        found = {u for row in entries for u in urls(row)}
        require(not found-known, f"Unindexed URL in {path}: {sorted(found-known)[:2]}")
        observed.update(found)
    print(f"{len(locators)} source records · {len(observed)} geography URLs indexed offline")


def find_source(text):
    needle = text.strip().casefold()
    require(needle, "Enter an ID, URL fragment or credit.")
    hits = [{"path": path, "locator": locator, "record": item}
            for path, locator, item in registers()
            if needle in locator.casefold() or needle in json.dumps(item, ensure_ascii=False).casefold()]
    require(hits, "No matching register entry. Try a shorter ID or open the park's cited references.")
    return hits


def game_atlas():
    # Same atlas and arrival function used by apple/Tools/stage_atlas.mjs.
    script = """import {atlas,world} from './web/gpu/build/world-sample.mjs';
        const {camps,stops}=atlas(world('JOTR'));
        console.log(JSON.stringify({camps,stops}));"""
    try:
        return json.loads(subprocess.check_output(
            ["node", "--no-warnings", "--input-type=module", "-e", script], cwd=ROOT))
    except FileNotFoundError:
        raise ValueError("Node.js is needed to read the live camp atlas. Omit --site or --atlas to read files alone.")


def site_rows(topic):
    """Yield the campground's source records with their one-based data row."""
    camp = TOPICS[topic]["camp"]
    for path in files("JOTR", topic)["evidence"]:
        if not path.endswith(".csv") or ("/first-pass/" in path and not path.endswith("/" + camp + ".csv")):
            continue
        for number, row in enumerate(rows(path), 1):
            if row.get("site") and row.get("camp", camp) == camp:
                yield path, number, row


def site_info(topic, site):
    camp = TOPICS.get(topic, {}).get("camp")
    require(camp, "Choose one campground, for example 'Jumbo Rocks' or 'Hidden Valley Campground'.")
    label = site.strip().upper()
    if camp == "sheep":
        label = label.removeprefix("G")
    ident = "G" + label if camp == "sheep" else label
    current = next((row for row in game_atlas()["camps"]
                    if row["camp"] == camp and row["id"] == ident), None)
    require(current, "No such site in this camp's game atlas. Use its displayed identifier, such as A22 or G3.")
    x, z = current["label"]
    a, b, heading = current["arrival"]
    records = [{"path": path, "row": n, "record": row}
               for path, n, row in site_rows(topic) if row["site"] == label]
    return {"camp": camp, "site": ident, "world": LOCK["world"],
            "frame": "JOTR local metres east and south. In-game positions only.",
            "label": [x, z], "arrival": [a, b], "heading_radians": heading,
            "separation_m": round(math.hypot(x - a, z - b), 2),
            "site_records": records}


def validate(atlas):
    require(DATA["schema"] == 1, "Unknown park catalogue version")
    all_paths, all_pages = set(), set()
    circuits = set(assetio.PARKS)
    stages = set(assetio.STAGES)
    regions = {name[:4] for name in LOCK["catalogues"] if name.endswith("-region")}
    districts = {row["district"]: code for code,row in PARKS.items() if "district" in row}
    require(set(districts) == {tag.split("-")[0] for tag in assetio.RIDGE}, "Missing game district")
    regions.update(districts.values())
    for key, code in districts.items():
        race = assetio.catalogue(key+"-ridge")["race"]
        if race:
            (stages if race["profile"]["stage"] else circuits).add(code)
    require(set(PARKS) == circuits | stages | regions, "Reconcile park codes with assetio and the lock.")
    require({k for k, v in PARKS.items() if v["race"]} == circuits | stages, "Check race labels")
    require({k for k, v in PARKS.items() if v["explore"]} == regions, "Check Explore labels")
    for code, park in PARKS.items():
        require(identify(code) == code, code)
        inventory = {path for section in files(code).values() for path in section}
        require({park["evidence"], park["detail"]} <= inventory, code + " missing starting records")
        all_paths.update(inventory)
        packs = layers(code, True)
        all_pages.update(packs["pages"])
        require(all((ROOT / path).is_file() for parts in packs["support"].values() for path in parts),
                f"{code} driving data missing")
    for key, item in {**PARKS, **TOPICS}.items():
        for label in [item["name"], *item["aliases"]]:
            require(identify(label) == key, f"Ambiguous place or feature: {label}")
    trips = studied_trips()
    tested = set()
    for trip, manifest in trips.values():
        if trip["id"] not in tested:
            describe_trip(trip, manifest, False)
            tested.add(trip["id"])
    print(f"{len(tested)} complete itineraries checked against the race and Explore records")
    # Scope this audit to the original studies, independent of new research in progress.
    scopes = ["geography/" + key for key in ("dem", "ortho", "far", "regions", "tour", "explore")]
    scopes += [FIELD + key for key in ("cedar-mesa", "mojave", "joshua-tree", "blue-ridge", "island-time", "big-bend",
                                      "california-dreamin", "grand-staircase", "canyon-country", "pacific-passage", "high-sierra")]
    scopes += ["web/gpu/parks"]
    expected = {p.relative_to(ROOT).as_posix() for folder in scopes for p in (ROOT/folder).rglob("*")
                if p.is_file() and not p.name.startswith(".") and "__pycache__" not in p.parts}
    expected.update(p.relative_to(ROOT).as_posix() for p in (ROOT / "geography").glob("*")
                    if p.is_file() and not p.name.startswith("."))
    expected.add(FIELD + "surveys.csv")
    require(not expected - all_paths, "Unindexed records: " + ", ".join(sorted(expected - all_paths)))
    for guide in HERE.glob("*.md"):
        for ref in re.findall(r"\]\(([^)]+)\)", guide.read_text(encoding="utf-8")):
            if not ref.startswith(("http://", "https://", "#")):
                require((HERE / ref.split("#", 1)[0]).exists(), f"Broken link in {guide.name}: {ref}")
    for path in (FIELD+"surveys.csv", JT+"sources.csv"):
        source_ids = set()
        for item in rows(path):
            ident = item["source_id"]
            require(ident and ident not in source_ids, f"Duplicate source identifier: {ident}")
            require(item["url"] and re.fullmatch("[0-9a-f]{64}", item["sha256"]), f"Check source {ident}")
            source_ids.add(ident)
    by_region()
    check_sources()
    camps = {item["camp"] for item in TOPICS.values() if "camp" in item}
    require(camps == {row["camp"] for row in rows(CAMPS + "sources/sources.csv")}, "Check camp list.")
    if atlas:
        live = game_atlas()
        expected_sites = {(key, ("G" if key == "sheep" else "") + row["site"])
                          for key in camps for row in rows(CAMPS + "first-pass/" + key + ".csv")}
        current = {(v["camp"], v["id"]) for v in live["camps"]}
        require(len(current) == len(live["camps"]) and current == expected_sites,
                "Inspect camp ID changes: " + str(current ^ expected_sites))
        for row in live["stops"]:
            require(identify(row["name"]) in TOPICS, "Unmapped start " + row["name"])
        print(f"{len(live['stops'])} Joshua Tree starts, {len(current)} site IDs across {len(camps)} campgrounds")
    print(f"{len(PARKS)} places, {len(circuits | stages)} races, {len(regions)} Explore regions")
    print(f"Checked {len(expected)} study and park construction files, {len(all_pages)} referenced page sizes.")
    print("World", LOCK["world"])


def describe(key, include_pages):
    topic = key if key in TOPICS else None
    code = "JOTR" if topic else key
    park = PARKS[code]
    result = {"code": code, "name": park["name"], "race": park["race"], "explore": park["explore"],
              "world": LOCK["world"], "start": [park["evidence"], park["detail"]]}
    if "district" in park:
        result["exploreCode"] = park["district"]
    if topic:
        result["feature"] = TOPICS[topic]["name"]
    elif code == "JOTR":
        result["features"] = [t["name"] for t in TOPICS.values()]
    result["files"] = files(code, topic)
    result.update(layers(code, include_pages))
    return result


def studied_trips():
    """Exact itinerary names only. A park or feature still resolves on its own."""
    catalog = {row["id"]: row for row in load("docs/road-trips/catalog.json")["trips"]}
    names = {}
    for file in sorted((ROOT / FIELD).glob("*/study.json")):
        study = load(file)
        trip = catalog.get(study.get("trip"))
        # New research can precede a launch. Only join complete sets of game records.
        if not trip or not trip["stops"] or not all(s.get("race") in PARKS and s.get("explore")
                                                     for s in trip["stops"]):
            continue
        for name in (trip["id"], trip["name"], *study.get("tripAliases", [])):
            key = normalized(name)
            require(key not in names or names[key][1] == file, f"Ambiguous itinerary: {name}")
            names[key] = (trip, file)
    return names


def describe_trip(trip, file, include_pages):
    """Use race order and actual Explore codes, independent of administrative park units."""
    units = {stop: unit["name"] for unit in load(file)["units"] for stop in unit["stops"]}
    start = [f"docs/road-trips/research/trip/{trip['id']}/brief.md",
             str(file.with_name("README.md").relative_to(ROOT)), str(file.relative_to(ROOT))]
    require(all((ROOT / path).is_file() for path in start), "Missing trip references for " + trip["id"])
    stops = []
    for stop in trip["stops"]:
        entry = describe(stop["race"], include_pages)
        code = entry.get("exploreCode", entry["code"])
        require(code == stop["explore"], "Mismatched Explore area for " + stop["id"])
        stops.append(dict(entry, id=stop["id"], park=units[stop["id"]], exploreCode=code))
    return dict(trip=trip["id"], name=trip["name"], start=start, world=LOCK["world"], stops=stops)


def print_trip(trip, full):
    print(trip["name"], "·", len(trip["stops"]), "local races and Explore areas")
    for path in trip["start"]:
        print(path)
    seen = set()
    for number, stop in enumerate(trip["stops"], 1):
        print(f"{number:02} · {stop['park']} · {stop['code']} · {stop['race']} / {stop['exploreCode']} · {stop['explore']}")
        paths = list(stop["start"])
        if full:
            for group in (*stop["files"].values(), *stop["support"].values()):
                paths.extend(group)
        for path in [*paths, *stop.get("pages", [])]:
            if path not in seen:
                print(" ", path)
                seen.add(path)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("place", nargs="?", help="trip, park, place, campground, trail or game code")
    parser.add_argument("--site", help="look up one camp's site by displayed number, requires Node.js")
    parser.add_argument("--regional-sources", choices=DATA["regional_sources"],
                        help="show one park's rows from the shared regional survey register")
    parser.add_argument("--source", help="find literal ID, URL or text in the source registers")
    parser.add_argument("--files", action="store_true", help="show the full file list for a place")
    parser.add_argument("--pages", action="store_true", help="also resolve all catalogue binary pages")
    parser.add_argument("--json", action="store_true", help="emit complete machine-readable results")
    parser.add_argument("--check", action="store_true", help="validate the archive and page references")
    parser.add_argument("--atlas", action="store_true", help="with --check also test actual game sites using Node.js")
    args = parser.parse_args()
    if args.atlas and not args.check:
        parser.error("--atlas needs --check")
    if args.check:
        require(not (args.place or args.source or args.site or args.json or args.files or args.pages or args.regional_sources),
                "Use --check by itself or with --atlas")
        return validate(args.atlas)
    if args.regional_sources:
        require(not (args.place or args.site or args.files or args.pages or args.source is not None),
                "Use --regional-sources with a park code alone.")
        result = by_region()[args.regional_sources]
    elif args.source is not None:
        require(not (args.place or args.site or args.files or args.pages), "Use --source with a search string alone.")
        result = find_source(args.source)
    elif args.site is not None:
        require(args.place and not (args.files or args.pages), "Use --site with a campground name.")
        result = site_info(identify(args.place), args.site)
    elif args.place and (trip := studied_trips().get(normalized(args.place))):
        result = describe_trip(*trip, args.pages)
        if not args.json:
            return print_trip(result, args.files)
    elif args.place:
        result = describe(identify(args.place), args.pages)
        if not args.json:
            print(result["code"], "·", result["name"], "·", result.get("feature", "whole place"))
            print("Race:", result["race"] or "—", "  Explore:", result["explore"] or "—")
            print("World:", result["world"])
            for path in result["start"]:
                print(path)
            if result.get("features"):
                print("Features:", " · ".join(result["features"]))
            for label, entries in result["files"].items():
                print(label, f"({len(entries)})")
                for path in (entries if args.files else entries[:3]):
                    print(" ", path)
            print("Park catalogues:", " ".join(result["catalogues"]))
            print("Driving data:", " ".join(result["support"]) or "See the regional catalogues.")
            if args.files:
                for parts in result["support"].values():
                    for path in parts:
                        print(" ", path)
            for page in result.get("pages", []):
                print(page)
            if not args.files:
                print("Add --files for all paths or --json for the full record.")
            return
    else:
        require(not (args.pages or args.files), "Choose a place to list files.")
        result = PARKS
        if not args.json:
            for code, park in PARKS.items():
                print(code, "·", park["name"], "·", park["race"] or "Explore only",
                      " + Explore" if park["race"] and park["explore"] else "")
            return
    print(json.dumps(result, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    try:
        main()
    except (ValueError, KeyError, OSError, subprocess.CalledProcessError) as err:
        sys.exit(f"archive: {err}")
