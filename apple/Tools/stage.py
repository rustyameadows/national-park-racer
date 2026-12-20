#!/usr/bin/env python3
"""Copy the offline drive into a build product, leaving the complete source bundle intact."""
import hashlib
import json
import re
from pathlib import Path
import shutil
import sys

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
    for name in ("cast", "textures", "JOTR-skull", "JOTR-region"):
        path = source / (name + ".json")
        catalogue = json.loads(path.read_bytes())
        if name == "cast":
            maple = catalogue["drivers"][0]
            if maple["name"] != "Maple":
                raise ValueError("Expected Maple at driver 0")
            catalogue = dict(catalogue, drivers=[maple])
        if name == "JOTR-region":
            # The skyline only needs the coarse elevation grid.
            grid = {k:catalogue[k] for k in ("version","code","bounds","utm","coarse")}
            grid["files"] = {"ridges":catalogue["files"]["ridges"]}
            catalogue = grid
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

if __name__ == "__main__":
    stage(Path(sys.argv[1]),Path(sys.argv[2]))
