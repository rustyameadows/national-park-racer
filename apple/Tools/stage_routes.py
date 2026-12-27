#!/usr/bin/env python3
"""Copy native circuits and the original open Play traces, with grid and runoff."""
import argparse
import hashlib
import io
import json
import shutil
import zipfile
from pathlib import Path


def stage_straights(repo: Path, destination: Path) -> None:
    root = repo / "web/gpu/support"
    index = json.loads((root/"index.json").read_bytes())
    for code in ("AMBO", "KELS", "ARTD"):
        path, size, digest = index[code+"play"]
        if path != f"data/{code}play-{digest[:16]}.bin":
            raise ValueError("Invalid Play entry for " + code)
        data = (root/path).read_bytes()
        if len(data) != size or hashlib.sha256(data).hexdigest() != digest:
            raise ValueError("Damaged Play data for " + code)
        with zipfile.ZipFile(io.BytesIO(data)) as archive:
            profile = archive.read(f"atlas/{code}/profile.dat")
            trace = archive.read(f"atlas/{code}/line.dat")
        info = json.loads(profile)
        world = json.loads((repo/f"web/gpu/bundles/{code}.json").read_bytes())
        n = info["apron"] + info["count"] + 1 + info["after"]
        if (not info["stage"] or not world["stage"] or len(trace) != n*28 or
                info["apron"]*info["step"] <= 32 or info["after"]*info["step"] <= 28 or
                info["length_gps"] != world["loopLength"] or info["scale"] != world["scale"]):
            raise ValueError("Mismatched open course " + code)
        (destination/f"{code}.dat").write_bytes(trace)
        (destination/f"{code}.json").write_bytes(profile)


def stage_routes(repo: Path, destination: Path) -> None:
    sources = {"JOTR": repo / "trace.dat", "BRCA": repo / "bryce/trace.dat"}
    for code in "YOSE OLYM ROMO WHSA GRSM YELL ACAD REDW MORA LAVO SUCR".split():
        sources[code] = repo / "atlas" / code / "line.dat"
    destination.mkdir(parents=True, exist_ok=True)
    stage_straights(repo, destination)
    import stage_ridge
    stage_ridge.routes(repo, destination)
    for code, source in sources.items():
        if source.stat().st_size < 32 * 28 or source.stat().st_size % 28:
            raise ValueError(f"Invalid race line: {source}")
        shutil.copyfile(source, destination / f"{code}.dat")
    for name in ("sand.dat", "jump.dat"):
        source = repo / name
        if source.stat().st_size < 32 * 32 or source.stat().st_size % 32:
            raise ValueError(f"Invalid Joshua Tree alternate path: {source}")
        shutil.copyfile(source, destination / name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("repo", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    stage_routes(args.repo, args.destination)
