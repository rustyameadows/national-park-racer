#!/usr/bin/env python3
"""Check or recover point-cloud studies outside the fieldbook. Python 3.10+."""
import argparse
import concurrent.futures
import hashlib
import json
from pathlib import Path
from tempfile import NamedTemporaryFile
from urllib.request import Request, urlopen
from urllib.parse import urlparse
import time

BASE = Path(__file__).resolve().parent
SOURCES = {"usgs-lidar-public.s3.amazonaws.com", "rockyweb.usgs.gov"}


def verify(path, record):
    if not path.exists():
        return False
    if path.stat().st_size != record["bytes"]:
        return False
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        while chunk := stream.read(1048576):
            digest.update(chunk)
    return digest.hexdigest() == record["sha256"]


def recover(cache, name, record, check):
    path = (cache / name).resolve()
    url = urlparse(record["url"])
    if path.suffix != ".laz" or cache not in path.parents:
        raise ValueError(f"Invalid file {name}")
    if url.scheme != "https" or url.hostname not in SOURCES:
        raise ValueError(f"Invalid origin {name}")
    if verify(path, record):
        return 0
    if check:
        raise ValueError(f"Missing or incorrect source {name}")
    if path.exists():
        raise ValueError(f"Unexpected contents in {path}. Choose a fresh cache.")
    path.parent.mkdir(parents=True, exist_ok=True)
    size = record["bytes"]
    for attempt in range(4):
        temp = None
        try:
            with NamedTemporaryFile(dir=path.parent, suffix=".download", delete=False) as stream:
                temp = Path(stream.name)
                request = Request(record["url"], headers={"User-Agent": "PARKBOUND field survey",
                                                          "Range": f"bytes=0-{size-1}"})
                with urlopen(request, timeout=100) as incoming:
                    if incoming.status not in (200, 206):
                        raise ValueError(f"HTTP {incoming.status}")
                    while chunk := incoming.read(1048576):
                        if stream.tell() + len(chunk) > size:
                            raise ValueError(f"Source grew at {record['url']}")
                        stream.write(chunk)
            if not verify(temp, record):
                raise ValueError(f"USGS bytes differ for {name}")
            path.hardlink_to(temp)
            return size
        except OSError:
            if attempt == 3:
                raise
            time.sleep(2 ** (attempt + 1))
        finally:
            if temp:
                temp.unlink(missing_ok=True)


def clip(cache, names, groups, files, output):
    import laspy
    import numpy as np
    from pyproj import Transformer

    transformer = Transformer.from_crs(3857, 26911, always_xy=True)
    objects = {key: [] for key in names}
    for name, rec in files.items():
        requesters = [key for key in names if name in groups[key]["files"]]
        with laspy.open(cache / name) as stream:
            if stream.header.point_count != rec["pointCount"]:
                raise ValueError(f"LAZ count mismatch in {name}")
            for chunk in stream.chunk_iterator(250000):
                if rec["epsg"] == 3857:
                    x, y = transformer.transform(np.asarray(chunk.x), np.asarray(chunk.y))
                elif rec["epsg"] == 6340:
                    # Keep native NAD83(2011) values in the working UTM 11N grid.
                    x, y = np.asarray(chunk.x), np.asarray(chunk.y)
                else:
                    raise ValueError("Unexpected horizontal CRS")
                valid = (chunk.classification != 7) & (chunk.classification != 18)
                for key in requesters:
                    west, south, east, north = groups[key]["extent_EN_m"]
                    selected = valid & (x >= west) & (x < east) & (y >= south) & (y < north)
                    if selected.any():
                        rows = [np.asarray(v)[selected] for v in
                                [x, y, chunk.z, chunk.classification, chunk.intensity]]
                        objects[key].append(np.column_stack(rows))
    for key in names:
        target = output / (key + ".npz")
        if not objects[key]:
            raise ValueError(f"Empty window for {key}")
        data = np.concatenate(objects[key])
        if not np.isfinite(data).all():
            raise ValueError(f"Nonfinite returns in {key}")
        with target.open("xb") as out:
            np.savez_compressed(out, ENH_class_intensity=data)
        print(f"{key}  {len(data):,} returns written to {target}", flush=True)


def main():
    catalogue = json.loads((BASE / "point-clouds.json").read_text())
    groups = catalogue["groups"]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cache", type=Path, required=True)
    parser.add_argument("--group", choices=sorted(groups), action="append", help="Repeatable study ID.")
    parser.add_argument("--region", choices=["amboy", "kelso", "artists"])
    parser.add_argument("--check", action="store_true", help="Offline hash check, without downloading.")
    parser.add_argument("--export", type=Path, help="Directory for new local .npz studies.")
    parser.add_argument("--jobs", type=int, choices=[1, 2, 3, 4], default=2)
    args = parser.parse_args()
    cache = args.cache.expanduser().resolve()
    output = args.export.expanduser().resolve() if args.export else None
    for folder in [cache, output]:
        if folder and (BASE == folder or BASE in folder.parents):
            parser.error("Keep the cache and exports outside this fieldbook.")
    selected = [k for k, group in groups.items() if (not args.group or k in args.group)
                and (not args.region or args.region == group["region"])]
    if not selected:
        parser.error("No study matches this group and region combination.")
    if output:
        output.mkdir(parents=True, exist_ok=True)
        if any((output / f"{k}.npz").exists() for k in selected):
            parser.error("Export files already exist. Choose a fresh export location.")
    files = {name: catalogue["files"][name] for k in selected for name in groups[k]["files"]}
    print(f"{len(files)} source files, {sum(v['bytes'] for v in files.values()):,} bytes", flush=True)
    with concurrent.futures.ThreadPoolExecutor(args.jobs) as pool:
        jobs = [pool.submit(recover, cache, name, v, args.check) for name, v in files.items()]
        total = sum(f.result() for f in jobs)
    print(f"Verified. Downloaded {total:,} bytes.", flush=True)
    if output:
        clip(cache, selected, groups, files, output)


if __name__ == "__main__":
    main()
