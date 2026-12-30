#!/usr/bin/env python3
"""Copy the offline game into a build product, leaving the complete source bundle intact."""
import hashlib
import json
import re
from pathlib import Path
import shutil
import subprocess
import os
import sys

DISTRICTS = {"VOGS": 10, "AMBO": 12, "KELS": 11, "ARTD": 10}

def blocks(item):
    if isinstance(item, dict):
        if "chunks" in item:
            yield from item["chunks"]
        else:
            for part in item.values():
                yield from blocks(part)
    if isinstance(item, list):
        for part in item:
            yield from blocks(part)

def stage(source, destination):
    source, destination = source.resolve(), destination.resolve()
    if source == destination or source in destination.parents or destination in source.parents:
        raise ValueError("The app's resources and source bundle must be separate")
    (destination / "pages").mkdir(exist_ok=True, parents=True)
    files = {}
    districts = [code + "-" + part for code in DISTRICTS for part in ("region","stands","kit","walk")]
    stages = [code for code in DISTRICTS if code != "VOGS"]
    for name in ("cast", "textures", "JOTR-skull", "JOTR-region", "JOTR-stands", "JOTR-kit", *districts, *stages):
        path = source / (name + ".json")
        catalogue = json.loads(path.read_bytes())
        if name == "cast":
            maple = catalogue["drivers"][0]
            if maple["name"] != "Maple":
                raise ValueError("Expected Maple at driver 0")
            if len(catalogue["drivers"]) != 12:
                raise ValueError("Incomplete driver roster")
        if name == "textures":
            catalogue = {key:catalogue[key] for key in ("stone", "loom", "nap", "cedar")}
        for relative, _, _, _, size, digest in blocks(catalogue):
            relative = relative[1:] if relative.startswith("/") else relative
            if relative != "pages/" + digest[:24] + ".bin" or not re.fullmatch(r"[a-f0-9]{64}", digest):
                raise ValueError("Unexpected path in " + name)
            files[relative] = (size, digest)
        (destination/path.name).write_text(json.dumps(catalogue, separators=(",",":")))
    for relative, (size, digest) in files.items():
        src, dst = source / relative, destination / relative
        if not src.is_file():
            raise FileNotFoundError(f"Missing {src}. Fetch web/gpu/bundles including pages.")
        if src.stat().st_size != size or hashlib.sha256(src.read_bytes()).hexdigest() != digest:
            raise ValueError("Invalid page " + str(src))
        if not dst.exists() or dst.stat().st_size != size or hashlib.sha256(dst.read_bytes()).hexdigest() != digest:
            shutil.copy2(src, dst)
    print(f"Parkbound • {len(files)} verified pages, {sum(s for s,_ in files.values())/1048576:.1f} MiB")

def stage_desk(root, dest):
    art = root / "web" / "ui" / "art"
    # Blue Ridge signs still use outlines from Lato. Keep the original
    # attribution with the scenery even though the UI now uses Parkbound.
    items = [root / "web" / "gpu" / "bundles" / "icons.png", root / "Lato-licence.txt"]
    # Incremental builds reuse the staged Desk. Retire the old menu assets
    # from this product only. All the original masters stay in the repository.
    for stale in ("Lato-Black.ttf", "Lato-HeavyItalic.ttf", "parkbound.png"):
        (dest / stale).unlink(missing_ok=True)
    # Keep namespaced sources intact, including the case of the new sign.
    sunset = root / "art" / "sunset"
    catalog = json.loads((sunset / "Icons.json").read_bytes())
    portable = (["Menu.webp", "Brand/Parkbound.png", "Icons.json"]
        + ["Race/" + icon + ".png" for icon in ("Rival", "Finish", "Player-arrow")]
        + ["Fonts/Parkbound" + face + ".ttf" for face in ("Sans", "Postcard", "Trail", "Serif", "Serif-Italic")]
        + [icon["file"] for icon in catalog])
    for name in portable:
        src, dst = sunset / name, dest / "Sunset" / name
        dst.parent.mkdir(exist_ok=True, parents=True)
        if not dst.exists() or dst.read_bytes() != src.read_bytes():
            shutil.copyfile(src, dst)
    for postcard in (root / "postcards").glob("*.jpg"):
        # A native frame can supersede a course still for this edition.
        local = sunset / "Courses" / postcard.name
        items.append(local if local.is_file() else postcard)
    items.extend(art / f"{key}_{i}.webp" for key in ("face","kart") for i in range(12))
    for code, count in DISTRICTS.items():
        items.extend(art / "places" / f"{code}-{i}.webp" for i in range(count))
        if code != "VOGS":
            items.append(art / f"{code}.webp")
    items.extend((art / "pads").glob("*-front.webp"))
    dest.mkdir(exist_ok=True)
    for src in items:
        dst = dest / src.name
        if not dst.exists() or dst.read_bytes() != src.read_bytes():
            shutil.copyfile(src, dst)

def finish_product(source, destination):
    """Xcode preserves old resources between builds. Retire superseded
    content-addressed pages only inside the generated app after all copies."""
    if tuple(destination.parts[-3:]) != ("Contents", "Resources", "bundles"):
        return
    pages = destination / "pages"
    if pages.is_symlink() or destination.is_symlink():
        raise ValueError("The app bundle must own its generated pages")
    keep = set()
    for path in destination.glob("*.json"):
        for block in blocks(json.loads(path.read_bytes())):
            keep.add(Path(block[0]).name)
    if not keep or not all((pages / name).is_file() for name in keep):
        raise ValueError("Incomplete native catalogue projection")
    for page in pages.glob("*.bin"):
        if re.fullmatch(r"[0-9a-f]{24}\.bin",page.name) and page.name not in keep:
            page.unlink()
    lock = source.parent / "asset-lock.json"
    identity = json.loads(lock.read_bytes())
    stamp = {"world":identity["world"],"combined":identity["combined"],"stagedPages":len(keep)}
    (destination.parent / "ParkData.json").write_text(json.dumps(stamp,indent=2)+"\n")
    print(f"Parkbound • {len(keep)} distinct product pages • World {stamp['world']}")


if __name__ == "__main__":
    source, dest = Path(sys.argv[1]), Path(sys.argv[2])
    stage(source, dest)
    stage_desk(source.parents[2], dest.parent / "Desk")
    from stage_routes import stage_routes
    stage_routes(source.parents[2], dest.parent / "routes")
    from stage_races import stage_races
    stage_races(source, dest)
    from stage_explore import stage_explore
    stage_explore(source.parents[2], dest)
    import stage_ridge
    stage_ridge.deploy(source.parents[2], dest)

    shutil.copyfile(source / "icons.png", dest / "icons.png")
    # These build tools only consume the checked-out production data. Node
    # and the module bundler are never launched by the installed game.
    tools = Path(__file__).resolve().parent
    root = source.resolve().parents[2]
    env = dict(os.environ)
    env["PATH"] = env.get("PATH","") + ":/opt/homebrew/bin:/usr/local/bin"
    node = os.environ.get("NODE") or shutil.which("node",path=env["PATH"])
    if not node:
        raise RuntimeError("Node 22.7+ required to stage the park atlas")
    subprocess.run([node,"--no-warnings",str(tools/"stage_atlas.mjs"),str(root),str(dest.resolve())],env=env,check=True)
    subprocess.run([sys.executable,"-B",str(tools/"bundle_region.py"),str(source.resolve().parent),
                    str(dest.resolve()/"region-worker.js")],env=env,check=True)
    finish_product(source.resolve(), dest)
