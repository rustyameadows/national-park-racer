#!/usr/bin/env python3
"""Restore public source windows to an external cache, or check a cache offline."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
import json
from pathlib import Path
from urllib.request import Request, urlopen
import shutil
from tempfile import TemporaryFile

HERE = Path(__file__).resolve().parent
DATA = HERE / "data"
REGISTRY = json.loads((DATA / "rasters.json").read_text())
REPO = HERE.parents[2]


def check(ok, msg):
    if not ok:
        raise ValueError(msg)


def download(url, start=None, end=None):
    headers = {"User-Agent": "ParkboundFieldwork/1 (https://github.com/rustyameadows/national-park-racer)"}
    if start is not None:
        headers["Range"] = f"bytes={start}-{end}"
    with urlopen(Request(url, headers=headers), timeout=120) as response:
        if start is not None:
            check(response.status == 206 and response.headers["Content-Range"].startswith(
                f"bytes {start}-{end}/"), f"Server did not honor byte range for {url}")
        return response.read()


def raster(folder, key, spec, verify):
    file = folder / (key + ".tif")
    check(not file.is_symlink(), f"Refusing a symlink at {file}")
    if not file.exists() and not verify:
        with file.open("xb") as stream:
            stream.truncate(spec["file_bytes"])
    check(file.stat().st_size == spec["file_bytes"], f"Size changed for {file}")
    with file.open("rb" if verify else "r+b") as stream:
        for start, end, digest in spec["ranges"]:
            stream.seek(start)
            block = stream.read(end - start + 1)
            if sha256(block).hexdigest() == digest:
                continue
            check(not verify, f"Missing or changed {file} at {start}")
            check(not any(block), f"Refusing to replace nonempty data in {file} at {start}. Use a fresh cache.")
            data = download(spec["url"], start, end)
            check(sha256(data).hexdigest() == digest, f"Provider changed {key} at {start}")
            stream.seek(start)
            stream.write(data)
    print(f"{key} · {len(spec['ranges'])} verified ranges")


def whole(file, spec, verify):
    if file.exists() or verify:
        with file.open('rb') as stream:
            h = sha256()
            for block in iter(lambda: stream.read(2**20), b''):
                h.update(block)
        check(h.hexdigest()==spec['sha256'], f"Check cached copy of {file}")
    else:
        request = Request(spec["url"], headers={"User-Agent":"ParkboundFieldwork/1"})
        # Bound memory on the optional 300+ MB laser sources. Only install verified bytes.
        h = sha256()
        with TemporaryFile(dir=file.parent) as pending:
            with urlopen(request,timeout=120) as response:
                for block in iter(lambda: response.read(2**20), b''):
                    h.update(block)
                    pending.write(block)
            check(h.hexdigest()==spec["sha256"], f"Source changed for {file}. Keep the committed study.")
            pending.seek(0)
            with file.open("xb") as out:
                shutil.copyfileobj(pending, out)
    print(file.name, "verified")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cache", type=Path, help="dedicated directory outside the project")
    parser.add_argument("--check", action="store_true", help="do not use the network")
    parser.add_argument("--group", choices=['near','horizon','aerial','cloud','queries','metadata'], default="near")
    parser.add_argument("--only", nargs='+', help="select specific keys in this group")
    a = parser.parse_args()
    folder = a.cache.resolve() / {"near":"heights","metadata":"heights"}.get(a.group,a.group)
    check(not folder.is_symlink() and REPO not in folder.resolve().parents and folder.resolve()!=REPO,
          "Use an external directory for the survey cache")
    if not a.check:
        folder.mkdir(parents=True,exist_ok=True)
    if a.group in ("near","metadata"):
        specs = REGISTRY["near"]["tiles"]
    elif a.group == "queries":
        specs = json.loads((DATA / "queries.json").read_text())
    else:
        specs = REGISTRY[a.group]
    keys = a.only or list(specs)
    check(len(keys)==len(set(keys)) and set(keys)<=set(specs), f"Choose unique keys from {list(specs)}")

    def recover(key):
        s = specs[key]
        check(Path(key).name==key, "Unexpected key")
        if a.group=="near":
            return raster(folder,key,s,a.check)
        if a.group=="metadata":
            s = {"url":s["metadata"],"sha256":s["metadata_sha256"]}
        ext = {"horizon":"tif","metadata":"xml","aerial":"jpg","queries":"json","cloud":"laz"}[a.group]
        return whole(folder / f"{key}.{ext}",s,a.check)

    with ThreadPoolExecutor(max_workers=3) as workers:
        list(workers.map(recover,keys))


if __name__ == "__main__":
    main()
