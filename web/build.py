"""Build a static PARKBOUND distribution from an unmodified desktop checkout."""
import hashlib
import io
import gzip
import re
from pigments import convert
from gpu.assetio import PARKS,STAGES
import json
import os
import zipfile
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = Path(os.environ.get("PARKBOUND_ROOT", HERE.parent)).resolve()
GODOT = shutil.which(os.environ.get("GODOT", "godot"))
OUTPUT = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else HERE / "dist"


def copy_game(dev):
    for folder in ("atlas", "bryce", "explore", "materials", "lighting", "paddock", "postcards", "sounds"):
        shutil.copytree(REPO / folder, dev / folder)
    for file in REPO.iterdir():
        if file.suffix in (".gd", ".gdshader", ".gdshaderinc", ".tscn", ".dat", ".png", ".ttf", ".import", ".wav", ".uid"):
            shutil.copyfile(file, dev / file.name)
    convert(dev)
    subprocess.run(["patch", "-p1", "--batch", "--forward", "--fuzz=0", "-i",
                    HERE / "compatibility.patch"], cwd=dev, check=True)
    subprocess.run(["patch", "-p1", "--batch", "--forward", "--fuzz=0", "-i",
                    HERE / "gpu/game.patch"], cwd=dev, check=True)
    subprocess.run(["patch", "-p1", "--batch", "--forward", "--fuzz=0", "-i",
                    HERE / "gpu/region.patch"], cwd=dev, check=True)
    shutil.copytree(HERE / "overlay", dev, dirs_exist_ok=True)
    shutil.copyfile(HERE / "ui/art/park-buttons.ttf", dev / "park-buttons.ttf")


def credits(dist):
    for f in ["Godot-Notices.txt", "Lato-licence.txt"]:
        shutil.copyfile(REPO / f, dist / f)
    g = REPO / "geography"
    refs = [REPO / "references.md", g / "README.md"]
    refs += [g / "explore" / f for f in ("README.md", "jotr.md", "olym.md", "yose.md", "lost-found.md")]
    refs.extend([g / "tour/README.md", HERE / "controller-art.md", HERE / "gpu/parks/sources.md"])
    (dist / "sources.txt").write_bytes(b"\n\n".join(p.read_bytes() for p in refs))


def verify(dist):
    manifest = (dist / "packs.js").read_text()
    packs = json.loads(manifest.split("=", 1)[1].rstrip(";"))
    required = {"pck", "wasm", "caravan", "track", "summit", "gauge", "legacy"}
    required.update(name+'play'for name in STAGES)
    for route in PARKS:
        required.update([route, route + "road", route + "race", route + "play"])
    for park in ("JOTR", "OLYM", "YOSE"):
        required.update([park + "visit",park + "walk",park + "field",park + "floor",park + "landing"])
        required.update(f"{park}z{zone}" for zone in range(16))
    missing = required.difference(packs)
    if missing:
        raise RuntimeError(f"Missing packs: {sorted(missing)}")
    files = set()
    for key, record in packs.items():
        url, size, digest, *segments = record
        parts = segments[0] if segments else [record]
        payload = bytearray()
        for part, length, check in parts:
            files.add(part)
            data = (dist / part).read_bytes()
            if len(data) != length or length > 4*1024*1024 or hashlib.sha256(data).hexdigest() != check:
                raise RuntimeError(f"Corrupt sector {part}")
            payload.extend(data)
        if url != parts[0][0] or len(payload) != size or hashlib.sha256(payload).hexdigest() != digest:
            raise RuntimeError(f"Corrupt package {key}")
        if key in ("wasm", "pck"):
            expected = b"\x00asm" if key == "wasm" else b"GDPC"
            if not gzip.decompress(payload).startswith(expected):
                raise RuntimeError(f"Unavailable {key}")
        elif re.fullmatch(r"[A-Z]{4}(walk|road|floor|landing|z[0-9]+)", key):
            if gzip.decompress(payload)[:4] != b"PBG2":
                raise RuntimeError(f"Unrecognized zone {key}")
        else:
            with zipfile.ZipFile(io.BytesIO(payload)) as z:
                if z.testzip():
                    raise RuntimeError(f"Bad ZIP payload in {key}")
                if key[-4:]=="play" and key[:4] in STAGES:
                    root='atlas/'+key[:4]+'/'
                    rec=json.loads(z.read(root+'profile.dat'))
                    target=json.loads((dist/'gpu'/(key[:4]+'-region.json')).read_bytes())
                    assert rec['stage'] and abs(target['distance']-rec['length_gps'])<.01
                    assert rec['origin']==target['utm'][:2] and rec['datum']==target['utm'][2]
                    assert len(z.read(root+'line.dat'))==28*(1+rec['apron']+rec['count']+rec['after'])
                if key.endswith(("visit","field")):
                    path = "explore/" + key[:4] + "_finds.dat"
                    # The game reads the same surveyed locations on both targets.
                    if z.read(path) != (REPO / path).read_bytes():
                        raise RuntimeError(f"Mismatched Lost & Found locations in {key}")
                if key == "legacy":
                    for name in ("cork", "sunrise"):
                        if z.read("legacy/"+name+".ctex")[:4]!=b"GST2":
                            raise RuntimeError("Missing imported "+name)
                if key == "caravan":
                    wanted = {"materials/survey.dat", "materials/nap.dat", "materials/loom.dat"}
                    if wanted.difference(z.namelist()):
                        raise RuntimeError(f"Missing kart materials: {wanted.difference(z.namelist())}")
    if files != {f.relative_to(dist).as_posix() for f in (dist/"data").glob("*.bin")}:
        raise RuntimeError("Unexpected data files")


def build(root):
    def python(script):
        subprocess.run([sys.executable, HERE / script], cwd=root, check=True)

    if not GODOT or not subprocess.check_output([GODOT, "--version"], text=True).startswith("4.5.1."):
        raise SystemExit("Select Godot 4.5.1 using GODOT=/path/to/godot")
    if OUTPUT.exists() and any(OUTPUT.iterdir()):
        raise SystemExit(f"Choose an empty destination. {OUTPUT} already contains files.")
    dev, export, dist = root / "dev", root / "export", root / "site/dist"
    export.mkdir()
    copy_game(dev)
    shutil.copytree(HERE / "ui", dist)
    credits(dist)
    python("art.py")
    python("repack.py")
    python("terrainpack.py")
    # Avoid a Godot 4.5.1 editor race during parallel font import on a cold cache.
    config = dev / "project.godot"
    original = config.read_text()
    config.write_text(original + "\n[editor]\nimport/use_multiple_threads=false\n")
    subprocess.run([GODOT, "--headless", "--import"], cwd=dev, check=True)
    config.write_text(original)
    subprocess.run([GODOT, "--headless", "--export-release", "Web", export / "park.html"],
                   cwd=dev, check=True)
    python("contactpack.py")
    subprocess.run(["node", HERE / "check.cjs", HERE / "ui/survey.js"], cwd=root, check=True)
    python("bundle.py")
    python("gpu/build/release.py")
    shutil.copyfile(HERE / "worker.js", root / "worker.js")
    python("swbuild.py")
    verify(dist)
    shutil.copytree(dist, OUTPUT, dirs_exist_ok=True)
    print("Built", OUTPUT)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="parkbound-web-") as tmp:
        build(Path(tmp))
