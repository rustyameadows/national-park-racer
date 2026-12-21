#!/usr/bin/env python3
"""Restore pinned sparse GeoTIFF inputs into a private build cache. Python 3.10+."""
from __future__ import annotations

import argparse
import concurrent.futures
import hashlib
import json
import os
from pathlib import Path
import time
from urllib.request import Request, urlopen
from urllib.parse import urlparse

BASE = Path(__file__).resolve().parent
HOSTS = {"prd-tnm.s3.amazonaws.com", "naipeuwest.blob.core.windows.net"}


def fetch(record, start, end, digest):
    url = record["url"]
    parsed = urlparse(url)
    if parsed.scheme != "https" or parsed.hostname not in HOSTS:
        raise ValueError(f"Unknown host for {record['key']}")
    tag = f"bytes {start}-{end - 1}/{record['bytes']}"
    headers = {"Range": f"bytes={start}-{end - 1}", "User-Agent": "PARKBOUND terrain survey / 1.0"}
    for attempt in range(4):
        try:
            with urlopen(Request(url, headers=headers), timeout=95) as response:
                if response.status != 206 or response.headers.get("Content-Range") != tag:
                    raise ValueError(f"Unexpected byte interval, expected {tag}")
                blob = response.read(end - start + 1)
            if len(blob) != end - start or hashlib.sha256(blob).hexdigest() != digest:
                raise ValueError(f"{url} no longer matches the pinned bytes at {start}")
            return blob
        except OSError:
            if attempt == 3:
                raise
            time.sleep(2 ** (attempt + 1))


def restore(cache, file, record, check, regional):
    path = (cache / file).resolve()
    if cache not in path.parents or path.suffix != ".tif":
        raise ValueError(f"Bad cache name {file}")
    ranges = record["ranges"]
    if regional:
        ranges = ranges[:1]  # Verified IFD prefix including the 4x page
    if check and not path.exists():
        raise FileNotFoundError(path)
    if not check:
        path.parent.mkdir(exist_ok=True, parents=True)
    mode = "rb" if check else ("r+b" if path.exists() else "x+b")
    loaded = 0
    with path.open(mode) as stream:
        if mode == "x+b":
            stream.truncate(record["bytes"])
        if os.fstat(stream.fileno()).st_size != record["bytes"]:
            raise ValueError(f"Unexpected file size at {path}. Use a fresh cache.")
        for start, end, digest in ranges:
            if not (0 <= start < end <= record["bytes"]):
                raise ValueError(f"Bad byte range in {file}")
            stream.seek(start)
            if hashlib.sha256(stream.read(end - start)).hexdigest() == digest:
                continue
            if check:
                raise ValueError(f"Missing or changed interval {start}-{end} in {file}")
            blob = fetch(record, start, end, digest)
            stream.seek(start)
            stream.write(blob)
            stream.seek(start)
            if hashlib.sha256(stream.read(end - start)).hexdigest() != digest:
                raise OSError(f"Cache write mismatch at {path} byte {start}")
            loaded += len(blob)
    return loaded


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cache", required=True, type=Path, help="Dedicated external folder supporting sparse files")
    parser.add_argument("--region", choices=["amboy", "kelso", "artists"], action="append")
    parser.add_argument("--include-ortho", action="store_true", help="Include advisory NAIP reference imagery for local use only")
    parser.add_argument("--regional", action="store_true", help="Fetch headers and 4x overviews only")
    parser.add_argument("--check", action="store_true", help="Check the selected ranges offline without writing")
    parser.add_argument("--jobs", type=int, default=2, choices=range(1, 5))
    args = parser.parse_args()
    cache = args.cache.expanduser().resolve()
    if BASE in cache.parents or BASE == cache:
        parser.error("Supply a dedicated scratch path outside this directory.")
    index = json.loads((BASE / "rasters.json").read_text())
    selected = {f: r for f, r in index.items() if (not args.region or f.split("/")[0] in args.region)
                and (args.include_ortho or r["kind"] == "h")}
    if not selected:
        parser.error("Nothing selected.")
    length = sum(b - a for r in selected.values() for a, b, _ in (r["ranges"][:1] if args.regional else r["ranges"]))
    print(f"Checking {len(selected)} sparse sources, {length:,} pinned bytes", flush=True)
    with concurrent.futures.ThreadPoolExecutor(args.jobs) as pool:
        jobs = {name: pool.submit(restore, cache, name, r, args.check, args.regional)
                for name, r in selected.items()}
        loaded = sum(job.result() for job in jobs.values())
    print(f"Verified. Downloaded {loaded:,} bytes.")


if __name__ == "__main__":
    main()
