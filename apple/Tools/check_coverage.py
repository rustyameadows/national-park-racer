#!/usr/bin/env python3
"""Read-only audit of a native product against the locked main GPU and gameplay data.

Python 3.11+. The default gate validates the current native subset. A passing
subset is not a whole-world parity claim. Use --require-full as a gap detector.
"""
import argparse
import gzip
import hashlib
import io
import json
from pathlib import Path
import struct
import tempfile
import os
import shutil
import subprocess
import sys
import zipfile
import zlib

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from stage_explore import contacts
from stage_races import near_track
from stage import DISTRICTS
import stage_ridge

STAGES = tuple(code for code in DISTRICTS if code != "VOGS")
REGIONAL = {f"{code}-{suffix}" for code in ["JOTR", *DISTRICTS] for suffix in ("region", "stands", "kit")}


def read(path):
    return json.loads(path.read_bytes())


def sha(data):
    return hashlib.sha256(data).hexdigest()


def projection(tag, original, parks):
    """Expected stage.py, stage_races.py and stage_explore.py output."""
    if tag in parks:
        roads = [d for d in original["draws"] if d[0] == 3]
        out = {k: v for k, v in original.items() if k != "crowns"}
        out["pages"] = [p for p in original["pages"] if near_track(p, roads)]
        return out
    if tag.endswith("-ridge"):
        return {k: v for k, v in original.items() if k not in ("pin", "race", "atlas", "guides")}
    if tag in REGIONAL or tag in STAGES:
        return original
    if tag in ("cast", "textures", "JOTR-skull") or tag.endswith("-walk"):
        return original
    return None


def native_blocks(tag, data, parks):
    """Static read paths, not a renderer trace. Keep in sync with PARK_DATA.md."""
    if tag == "cast":
        for actor in data["drivers"]:
            keys = ["vb", "ib", "morph"]
            if actor["guides"]:
                keys += ["roots", "nap"]
            for k in keys:
                yield actor["files"][k]
    elif tag == "textures":
        for k in ("stone", "loom", "nap", "spray", "cedar"):
            yield data[k]
    elif tag.endswith("-ridge"):
        yield data
    elif tag in REGIONAL:
        # Regional streaming reads the catalogues directly. The terrain
        # worker walks per-cell records and nested survey/placement blocks.
        yield data
    elif tag in STAGES:
        # The pin is the only resident mesh. The stage and Explore use
        # the same journal, validated while the atlas is built.
        for key in ("journal", "vb", "ib"):
            yield data["files"][key]
    elif tag.endswith("-walk") and tag[:-5] in DISTRICTS:
        # The worker uses visit.extent and scale. The offline atlas validates
        # the complete reference path and projects its length and point count.
        yield data["files"]["journal"]
    elif tag in parks or tag == "JOTR-skull" or tag.endswith("-walk"):
        keys = ["vb", "ib", "objects", "light"]
        if tag == "JOTR-skull":
            keys += ["bed", "type", "lookup", "cap", "draws", "leaves", "signs", "sky",
                     "tour", "pace", "look", "slow"]
        else:
            keys.append("exposure")
        if tag.endswith("-walk"):
            yield data["visit"]["field"]
            yield data["visit"]["trail"]
        for key in keys:
            yield data["files"][key]
        for page in data["pages"]:
            yield page["files"]["vb"]
            yield page["files"]["ib"]


def check_aux(a, resources, errors):
    """Trace staged derivatives to the support packs, even if names differ."""
    bundle = resources / "bundles"
    index = read(a.SUPPORT / "index.json")
    verified = []
    def match(path, data):
        if not path.is_file() or path.read_bytes() != data:
            errors.append(f"Missing or stale {path.relative_to(resources)}")
        else:
            verified.append(str(path.relative_to(resources)))

    for name in a.PNG:
        match(bundle / name, (a.BUNDLES / name).read_bytes())
    for code in a.PARKS:
        with zipfile.ZipFile(io.BytesIO(a.read_support(code+"play", index=index))) as z:
            src = {"JOTR": "trace.dat", "BRCA": "bryce/trace.dat"}.get(code, f"atlas/{code}/line.dat")
            match(resources / "routes" / (code+".dat"), z.read(src))
            if code == "JOTR":
                for fork in ("sand.dat", "jump.dat"):
                    match(resources / "routes" / fork, z.read(fork))
    if set(a.STAGES) != set(STAGES):
        errors.append("The upstream and Mac lists of point-to-point races differ")
    for code in STAGES:
        with zipfile.ZipFile(io.BytesIO(a.read_support(code+"play", index=index))) as z:
            match(resources / "routes" / (code+".dat"), z.read(f"atlas/{code}/line.dat"))
            match(resources / "routes" / (code+".json"), z.read(f"atlas/{code}/profile.dat"))
        if a.catalogue(code)["files"]["journal"] != a.catalogue(code+"-walk")["files"]["journal"]:
            errors.append("Stage and Explore journals have diverged for " + code)
    for code in a.EXPLORE:
        base = bundle / code
        def dest(suffix):
            return base.with_name(code+"-"+suffix)
        ground = bytearray()
        for suffix in ("floor", "landing"):
            raw = gzip.decompress(a.read_support(code+suffix, index=index))
            a.check(raw[:8] == b"PBG2\0\0\0\0", "Unknown ground format in " + code)
            ground.extend(raw[8:])
        match(dest("ground.bin"), ground)
        with zipfile.ZipFile(io.BytesIO(a.read_support(code+"field", index=index))) as z:
            prefix = "explore/"+code+"_"
            match(dest("finds.json"), z.read(prefix+"finds.dat"))
            line = z.read(prefix+"line.dat")
            match(dest("line.bin"), zlib.decompress(line[8:]))
            obstacles, stops = contacts(z.read(prefix+"support.dat"))
            match(dest("solids.bin"), obstacles)
            driving = z.read(prefix+"driving.dat")
            mapping = struct.unpack_from("<50i", driving, 12)
            nav = {"lookouts": stops, "mapping": mapping}
            path = dest("views.json")
            if not path.is_file() or a.canonical(read(path)) != a.canonical(nav):
                errors.append(f"Missing or stale {path.name} lookout/GPS mapping")
            else:
                verified.append(str(path.relative_to(resources)))
            offset = 212
            for _ in range(2):
                offset += 8 + struct.unpack_from("<I", driving, offset+4)[0]
            length, packed = struct.unpack_from("<II", driving, offset)
            water = zlib.decompress(driving[offset+8:offset+8+packed])
            a.check(len(water) == length, "Invalid shoreline in "+code)
            match(dest("water.bin"), water)
    return verified


def check_ridge(a, resources, errors, require_blue, require_island, require_bend, require_arizona, require_california, require_staircase, require_country, require_passage):
    """Match the decoded guide, timing and banking data, plus the atlas and pins."""
    repo = a.HERE.parents[1]
    bundle = resources / "bundles"
    result = {}
    def match(path, data):
        if not path.is_file() or path.read_bytes() != data:
            errors.append(f"Missing or stale {path.relative_to(resources)}")
    def chart(path, data):
        if not path.is_file() or a.canonical(read(path)) != a.canonical(data):
            errors.append(f"Missing or stale {path.relative_to(resources)}")
    for tag in a.RIDGE:
        source = a.catalogue(tag)
        code, atlas = source["code"], source["atlas"]
        chart(bundle / (code+"-atlas.json"), atlas)
        trace = stage_ridge.unpack(a.BUNDLES, source["guides"])
        a.check(sha(trace) == atlas["sha256"], "Stale guide fingerprint for "+code)
        match(bundle / (code+"-guides.bin"), trace)
        race = source["race"]
        if race:
            chart(bundle / (code+".json"), source["pin"])
            routes = resources / "routes"
            chart(routes / (code+".json"), race["profile"])
            match(routes / (code+".dat"), stage_ridge.unpack(a.BUNDLES, race["trace"]))
            match(routes / (code+"-bank.dat"), stage_ridge.unpack(a.BUNDLES, race["bank"]))
        include_art = (require_passage if tag in a.PACIFIC_PASSAGE else require_country if tag in a.CANYON_COUNTRY else require_staircase if tag in a.STAIRCASE else require_california if tag in a.CALIFORNIA else require_arizona if tag in a.ARIZONA else require_bend if tag in a.BIG_BEND
                       else require_island if tag in a.ISLANDS else require_blue)
        if include_art:
            art = repo / "web/ui/art"
            cards = [art/(code+".webp")] + [art/"places"/f"{code}-{s['i']}.webp" for s in atlas["stops"]]
            for card in cards:
                match(resources / "Desk" / card.name, card.read_bytes())
        result[code] = {"starts":len(atlas["stops"]), "guides":len(atlas["guides"]),
                        "guide_sha256":atlas["sha256"],
                        "race_m":race["profile"]["length_gps"] if race else None}
    match(resources / "IslandTimeSurveys.bin", (repo / "apple/Assets/IslandTimeSurveys.bin").read_bytes())
    match(resources / "BlueRidgeSurveys.bin", (repo / "apple/Assets/BlueRidgeSurveys.bin").read_bytes())
    match(resources / "BigBendSurveys.bin", (repo / "apple/Assets/BigBendSurveys.bin").read_bytes())
    match(resources / "ArizonaSurveys.bin", (repo / "apple/Assets/ArizonaSurveys.bin").read_bytes())
    match(resources / "CaliforniaSurveys.bin", (repo / "apple/Assets/CaliforniaSurveys.bin").read_bytes())
    match(resources / "PassageSurveys.bin", (repo / "apple/Assets/PassageSurveys.bin").read_bytes())
    match(resources / "CountrySurveys.bin", (repo / "apple/Assets/CountrySurveys.bin").read_bytes())
    match(resources / "StaircaseSurveys.bin", (repo / "apple/Assets/StaircaseSurveys.bin").read_bytes())
    if require_blue or require_island or require_bend or require_arizona or require_california or require_staircase or require_country or require_passage:
        clips = ["ridge_flow.m4a","ridge_shore.m4a","road.wav","sand.wav","wash_run.wav","snow_run.wav"]
        if require_island:
            clips.extend(["island_surf.m4a","island_vents.m4a"])
        if require_arizona:
            clips.extend(["grandview_pines.m4a","grandview_pulse.m4a","grandview_point.m4a"])
        for file in clips:
            root = repo / ("apple/Audio" if file.endswith(".m4a") else "sounds")
            match(resources / file, (root/file).read_bytes())
    return result


def check_region(repo, bundle, rows, errors, codes):
    # A complete package contains both the upstream data and reproducible,
    # offline derivatives. Verify the latter against the selected checkout
    # independently of Xcode's incremental build.
    for code in codes:
        suffixes = ["walk", "region", "stands", "kit"]
        if code == "JOTR":
            suffixes.append("skull")
        tags = [code + "-" + suffix for suffix in suffixes]
        if code in STAGES:
            tags.append(code)
        for tag in tags:
            row = rows.get(tag, {})
            if row.get("projection") != "complete" or row.get("reader") != row.get("source"):
                errors.append("Incomplete regional catalogue: " + tag)
    node = shutil.which("node", path=os.environ.get("PATH", "") + ":/opt/homebrew/bin:/usr/local/bin")
    if not node:
        raise ValueError("Node 22.7+ required to regenerate regional data")
    with tempfile.TemporaryDirectory(prefix="parkbound-atlas-") as directory:
        dest = Path(directory)
        subprocess.run([node, "--no-warnings", str(HERE / "stage_atlas.mjs"), str(repo), directory], check=True)
        subprocess.run([sys.executable, "-B", str(HERE / "bundle_region.py"), str(repo / "web/gpu"),
                        str(dest / "region-worker.js")], check=True)
        verified = {}
        for code in codes:
            found = {}
            expected = {code + "-" + suffix: dest / (code + "-" + suffix)
                        for suffix in ["atlas.json", "guides.bin", "contacts.json", "lod.json"]}
            expected["region-worker.js"] = dest / "region-worker.js"
            if code in STAGES:
                name = code+".webp"
                expected["Desk/" + name] = repo / "web/ui/art" / name
            if code in DISTRICTS:
                for i in range(DISTRICTS[code]):
                    name = f"{code}-{i}.webp"
                    expected["Desk/" + name] = repo / "web/ui/art/places" / name
            for name, reference in expected.items():
                out = (bundle.parent if name.startswith("Desk/") else bundle) / name
                if not out.is_file() or reference.read_bytes() != out.read_bytes():
                    errors.append("Missing or stale regional data: " + name)
                else:
                    found[name] = sha(out.read_bytes())
            print(f"Matched {len(found)}/{len(expected)} {code} regional derivatives and artwork.")
            verified[code] = found
        return verified


def revision_lock(repo, revision):
    """Read a previous lock without switching branches or touching the working tree."""
    def git(*args):
        return subprocess.run(["git", "-C", str(repo), *args], check=True, capture_output=True,
                              text=True).stdout.strip()

    commit = git("rev-parse", "--verify", "--end-of-options", revision+"^{commit}")
    return commit, json.loads(git("show", commit+":web/gpu/asset-lock.json"))


def compare_revision(repo, revision, new, rows):
    previous, old = revision_lock(repo, revision)

    def differences(family):
        left, right = old[family], new[family]
        return [key for key in sorted(left.keys() | right.keys()) if left.get(key) != right.get(key)]

    changed = differences("catalogues")
    runtime = differences("runtime")
    other = [key for key in ("rig", "gameplay") if old.get(key) != new.get(key)]
    print("Compared with", previous, "•", len(changed), "changed catalogues")
    changes = {}
    for name in changed:
        before = old["catalogues"].get(name, {})
        after = new["catalogues"].get(name, {})
        status = rows.get(name, {}).get("projection", "shared image" if after and name.endswith(".png") else "removed")
        changes[name] = {"previous": before, "current": after, "projection": status}
        print(f"  {name:16} {before.get('pages', 0):5} → {after.get('pages', 0):5} source pages   {status}")
    if runtime:
        print("Review changed runtime files:", ", ".join(runtime))
    if other:
        print("Review changed shared data:", ", ".join(other))
    return {"base": previous, "world": old["world"], "combined": old["combined"],
            "catalogues": changes, "runtime": runtime, "other": other}


def audit(args):
    sys.path.insert(0, str(args.repo.resolve() / "web" / "gpu"))
    import assetio as a
    product = args.product.resolve()
    resources = product / "Contents" / "Resources" if product.suffix == ".app" else product
    if resources.name == "bundles":
        resources = resources.parent
    bundle = resources / "bundles"
    if not (bundle / "pages").is_dir():
        raise FileNotFoundError("Expected a built .app, Resources, or bundles directory: " + str(product))
    lock = read(a.HERE / "asset-lock.json")
    source_commit = None
    if args.source:
        source_commit, expected_lock = revision_lock(args.repo, args.source)
        a.check(lock == expected_lock, "Local asset lock differs from " + source_commit)
        print("Selected asset source", source_commit)
    if args.world and args.world != lock["world"]:
        raise ValueError("Source world differs from pinned world " + args.world)
    if not args.quick:
        # Includes all gzip extents, support chunks, rig transforms, runtime
        # placement/shading modules and both complete source fingerprints.
        a.check(a.revision() == lock, "Source revision differs from asset-lock.json")
    print("Source world", lock["world"])
    print("Source combined", lock["combined"])
    print("Product", bundle)
    errors, warnings = [], []
    if set(lock["catalogues"]) != set(a.TAGS) | set(a.PNG):
        raise ValueError("The source catalogue list changed. Update assetio and native coverage together.")
    source_meta, app_meta = {}, {}
    source_set, app_set, readers = set(), set(), set()
    rows = {}

    def pages(data, meta):
        refs = set()
        for block in a.records(data):
            for name, _, n, width, size, digest, _ in a.chunks(block):
                info = (size, digest, n*width)
                a.check(meta.setdefault(name, info) == info, "Conflicting reference " + name)
                refs.add(name)
        return refs

    def size(refs, meta):
        return sum(meta[key][0] for key in refs)

    print("Catalogue        source   app  reader    app bytes   detail tiles     projection")
    for tag in a.TAGS:
        src = a.catalogue(tag)
        src_refs = pages(src, source_meta)
        source_set.update(src_refs)
        digest = sha(a.canonical(src))
        a.check({"sha256": digest, "bytes": size(src_refs, source_meta), "pages": len(src_refs)}
                == lock["catalogues"][tag], "Stale source catalogue " + tag)
        expected = projection(tag, src, a.PARKS)
        expected_hash = sha(a.canonical(expected)) if expected is not None else None
        path = bundle / (tag+".json")
        actual = read(path) if path.is_file() else None
        actual_hash = sha(a.canonical(actual)) if actual is not None else None
        shape = "complete" if expected_hash == digest else "subset" if expected else "absent"
        if actual_hash != expected_hash:
            shape = "MISMATCH"
            errors.append(f"{tag} catalogue differs, expected {expected_hash}, found {actual_hash}")
        app_refs = pages(actual, app_meta)
        # The atlas and the pin are separate native catalogues. Packed
        # timing, bank and guide pages are decoded into ordinary files.
        extra_refs = set()
        if tag in a.RIDGE:
            code = src["code"]
            for name in [code+"-atlas"] + ([code] if src["pin"] else []):
                extra_refs.update(pages(read(bundle / (name+".json")), app_meta))
            app_refs.update(extra_refs)
        app_set.update(app_refs)
        used = set()
        if actual is not None and expected is not None:
            used = pages(list(native_blocks(tag, actual, a.PARKS)), app_meta)
            used.update(extra_refs)
            readers.update(used)
        tiles, total_tiles = len((actual or {}).get("pages", [])), len(src.get("pages", []))
        row = {"source": len(src_refs), "app": len(app_refs), "reader": len(used),
               "source_bytes": size(src_refs, source_meta), "app_bytes": size(app_refs, app_meta),
               "reader_bytes": size(used, app_meta), "detail_tiles": [tiles, total_tiles],
               "projection": shape, "source_sha256": digest, "app_sha256": actual_hash}
        rows[tag] = row
        tile_count = f"{tiles}/{total_tiles}" if total_tiles else "—"
        print(f"{tag:16} {len(src_refs):6} {len(app_refs):5} {len(used):7} {row['app_bytes']:12,} {tile_count:>14}     {shape}")

    # A missing or stale reference fails even when another valid copy of
    # that page happens to be present elsewhere in the product.
    valid = set()
    for name in sorted(app_set):
        path = bundle / name
        count, digest, _ = app_meta[name]
        if source_meta.get(name) != app_meta[name]:
            errors.append("Page identity absent from main " + name)
        elif not path.is_file() or path.stat().st_size != count or sha(path.read_bytes()) != digest:
            errors.append("Missing or corrupt staged page " + name)
        else:
            valid.add(name)
    disk = {p.relative_to(bundle).as_posix() for p in (bundle/"pages").rglob("*.bin")}
    extras = sorted(disk - app_set)
    if extras:
        warnings.append(f"{len(extras)} unreferenced .bin files left in product, e.g. {extras[0]}")
    stamp = resources / "ParkData.json"
    if stamp.is_file() or product.suffix == ".app":
        expected = {"world": lock["world"], "combined": lock["combined"], "stagedPages": len(app_set)}
        if not stamp.is_file() or read(stamp) != expected:
            errors.append("Missing or stale ParkData.json in the Mac product")
    comparison = compare_revision(args.repo, args.since, lock, rows) if args.since else None
    native = readers & valid
    def stat(refs):
        return {"pages": len(refs), "bytes": size(refs, source_meta)}
    totals = {"source": stat(source_set), "verified": stat(valid), "reader": stat(native),
              "not_staged": stat(source_set - valid), "staged_without_reader": stat(valid - native)}
    for name, item in totals.items():
        print(f"{name:24} {item['pages']:6,} distinct pages, {item['bytes']:12,} packed bytes")
    print("Native reader figures are a static inventory, not observed draws or gameplay parity.")
    requested = [code for code, enabled in [("JOTR", args.require_joshua_tree), ("VOGS", args.require_utah)] if enabled]
    if args.require_mojave:
        requested.extend(STAGES)
    regional = check_region(args.repo.resolve(), bundle, rows, errors, requested) if requested else {}
    districts = check_ridge(a, resources, errors, args.require_blue_ridge, args.require_island_time,
                            args.require_big_bend, args.require_grand_canyon, args.require_california, args.require_grand_staircase, args.require_canyon_country, args.require_pacific_passage)
    def series(name, tags):
        entries = {tag.removesuffix("-ridge"):districts[tag.removesuffix("-ridge")] for tag in tags}
        total = sum(v["race_m"] is not None for v in entries.values())
        print(f"{name} • {sum(v['starts'] for v in entries.values())} starts, "
              f"{sum(v['guides'] for v in entries.values())} guides, {total} fitted races" +
              (" plus Navajo Loop" if "AMPH" in entries else " plus Fighting Creek" if "SMKY" in entries else " plus Lady Bird Johnson Grove" if "BALD" in entries else " plus Lava Flow Trail" if "BONI" in entries else ""))
        return entries
    ridge = series("Blue Ridge", a.MOUNTAINS)
    islands = series("Island Time", a.ISLANDS)
    texas = series("Far West Texas", a.BIG_BEND)
    arizona = series("Grand Canyon Country", a.ARIZONA)
    california = series("California Dreamin’", a.CALIFORNIA)
    staircase = series("The Grand Staircase", a.STAIRCASE)
    country = series("Canyon Country", a.CANYON_COUNTRY)
    passage = series("Pacific Passage", a.PACIFIC_PASSAGE)
    aux = check_aux(a, resources, errors)
    print(f"Matched {len(aux)}/41 derivatives (18 race traces, 3 stage profiles, 18 visit files and 2 PNGs).")
    if args.require_full and (native != source_set or any(row["app_sha256"] != row["source_sha256"] for row in rows.values())):
        errors.append("Full source catalogue and reader coverage has not been reached")
    if args.require_clean:
        errors.extend(warnings)
    if args.json:
        report = {"world": lock["world"], "combined": lock["combined"], "source_verified": not args.quick,
                  "rows": rows, "totals": totals, "orphan_pages": extras, "warnings": warnings, "errors": errors,
                  "verified_derivatives": aux, "unread_pages": sorted(valid-native),
                  "missing_pages": sorted(source_set-valid)}
        report["source_commit"] = source_commit
        report["blue_ridge"] = ridge
        report["island_time"] = islands
        report["big_bend"] = texas
        report["grand_canyon"] = arizona
        report["california"] = california
        report["canyon_country"] = country
        report["pacific_passage"] = passage
        report["grand_staircase"] = staircase
        if "JOTR" in regional:
            report["joshua_tree"] = regional["JOTR"]
        if "VOGS" in regional:
            report["utah"] = regional["VOGS"]
        if args.require_mojave:
            report["mojave"] = {code: regional[code] for code in STAGES}
        if comparison:
            report["changes"] = comparison
        args.json.write_text(json.dumps(report, indent=2, sort_keys=True)+"\n")
    for issue in warnings:
        print("WARNING", issue, file=sys.stderr)
    for issue in errors[:12]:
        print("ERROR", issue, file=sys.stderr)
    if errors:
        print(f"FAIL • {len(errors)} native coverage errors", file=sys.stderr)
        return 1
    print("PASS • current native staging contract and referenced bytes match the selected source")
    return 0


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("product", nargs="?", type=Path, default=HERE.parent / ".build/DerivedData/Build/Products/Release/Parkbound.app")
    ap.add_argument("--repo", type=Path, default=HERE.parents[1], help="Game source root (default: checkout containing apple/)")
    ap.add_argument("--source", help="Require the complete source lock at a specific Git revision, e.g. origin/main")
    ap.add_argument("--since", help="Compare this source with the locked catalogues and runtime at a Git revision")
    ap.add_argument("--world", help="Require a specific source world SHA-256")
    ap.add_argument("--json", type=Path, help="Write a machine-readable inventory and omission lists")
    ap.add_argument("--quick", action="store_true", help="Skip full source decoding; still hash app pages and source catalogues")
    ap.add_argument("--require-clean", action="store_true", help="Reject unreferenced page files in incremental products")
    ap.add_argument("--require-joshua-tree", action="store_true", help="Require all five Joshua Tree Explore catalogues and regenerate the offline atlas and runtime")
    ap.add_argument("--require-utah", action="store_true", help="Verify Utah terrain, kit, stands, journal, artwork, generated atlas, guides and worker")
    ap.add_argument("--require-mojave", action="store_true", help="Verify Amboy, Kelso and Artists Drive stages, all district data and card artwork")
    ap.add_argument("--require-blue-ridge", action="store_true", help="Also match every ridge card and surface and water clip")
    ap.add_argument("--require-big-bend", action="store_true", help="Match every Texas card, terrain preview, surface and river sound")
    ap.add_argument("--require-island-time", action="store_true", help="Match every Island Time card, surface, surf and vent clip")
    ap.add_argument("--require-pacific-passage", action="store_true", help="Match the three Washington districts and their Metal cards")
    ap.add_argument("--require-canyon-country", action="store_true", help="Match all four Canyon Country stages and Explore cards")
    ap.add_argument("--require-grand-staircase", action="store_true", help="Match the four Utah destinations, visits, relief and sounds")
    ap.add_argument("--require-california", action="store_true", help="Match the California cards, preview terrain and road sounds")
    ap.add_argument("--require-grand-canyon", action="store_true", help="Match every Grand Canyon Country card, terrain preview, surface sound and finish cue")
    ap.add_argument("--require-full", action="store_true", help="Also reject missing source catalogues, fields and reader coverage")
    try:
        sys.exit(audit(ap.parse_args()))
    except subprocess.CalledProcessError as exc:
        print("FAIL • external check failed:", exc.stderr.strip() if exc.stderr else str(exc), file=sys.stderr)
        sys.exit(1)
    except (OSError, ValueError, ImportError, KeyError, TypeError, IndexError, struct.error, zipfile.BadZipFile, zlib.error) as exc:
        print("FAIL •", exc, file=sys.stderr)
        sys.exit(1)
