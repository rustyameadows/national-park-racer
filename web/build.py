"""Build a static PARKBOUND distribution from an unmodified desktop checkout."""
import hashlib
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
    subprocess.run(["patch", "-p1", "--batch", "--forward", "--fuzz=0", "-i",
                    HERE / "compatibility.patch"], cwd=dev, check=True)
    shutil.copytree(HERE / "overlay", dev, dirs_exist_ok=True)
    for f in [dev / "carved.wav.import", *(dev / "sounds").glob("*.wav.import")]:
        f.write_text(f.read_text().replace("force/max_rate=false", "force/max_rate=true")
                     .replace("force/max_rate_hz=44100", "force/max_rate_hz=24000"))
    for name in ["cork.png.import", "sunrise.png.import"]:
        f = dev / name
        f.write_text(f.read_text().replace("compress/mode=0", "compress/mode=1")
                     .replace("process/size_limit=0", "process/size_limit=512"))


def bake_drivers(cars):
    # Run the desktop mesh generators using their opponent detail setting.
    stage = cars / "stage"
    stage.mkdir(parents=True)
    for name in ("raw", "far"):
        (cars / name).mkdir()
    for folder in ("lighting", "materials"):
        shutil.copytree(REPO / folder, stage / folder)
    for name in ("project.godot", "racer_acting.gd", "elevation.dat", "camp_*.gd", "trail_*.gd"):
        for file in REPO.glob(name):
            shutil.copyfile(file, stage / file.name)
    source = (REPO / "maple.gd").read_text()
    flag = "_hero = not cars is Array or cars.is_empty()"
    if source.count(flag) != 1:
        raise RuntimeError("Update the browser driver bake for the new hero selection.")
    (stage / "maple.gd").write_text(source.replace(flag, "_hero = false"))
    shutil.copyfile(HERE / "cars/dump.gd", stage / "dump.gd")
    subprocess.run([GODOT, "--headless", "-s", "dump.gd"], cwd=stage, check=True)
    subprocess.run([sys.executable, HERE / "cars/bake.py"], cwd=cars, check=True)


def credits(dist):
    for f in ["Godot-Notices.txt", "Lato-licence.txt"]:
        shutil.copyfile(REPO / f, dist / f)
    g = REPO / "geography"
    refs = [REPO / "references.md", g / "README.md"]
    refs += [g / "explore" / f for f in ("README.md", "jotr.md", "olym.md", "yose.md")]
    refs.append(g / "tour/README.md")
    (dist / "sources.txt").write_bytes(b"".join(p.read_bytes() for p in refs))


def verify(dist):
    manifest = (dist / "packs.js").read_text()
    packs = json.loads(manifest.split("=", 1)[1].rstrip(";"))
    required = {"pck", "wasm", "caravan", "track", "summit"}
    for route in "JOTR OLYM YOSE BRCA ROMO WHSA GRSM YELL ACAD REDW MORA LAVO SUCR".split():
        required.update([route, route + "race"])
    for park in ("JOTR", "OLYM", "YOSE"):
        required.add(park + "visit")
        required.update(f"{park}z{zone}" for zone in range(16))
    missing = required.difference(packs)
    if missing:
        raise RuntimeError(f"Missing packs: {sorted(missing)}")
    for path, size, digest in packs.values():
        payload = (dist / path).read_bytes()
        if len(payload) != size or hashlib.sha256(payload).hexdigest() != digest:
            raise RuntimeError(f"Incorrect manifest entry for {path}")
    with zipfile.ZipFile(dist / packs["caravan"][0]) as models:
        if set(models.namelist()) != {f"cars/{i}.dat" for i in range(12)}:
            raise RuntimeError("Incomplete racer bake")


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
    bake_drivers(root / "cars")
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
    python("bundle.py")
    shutil.copyfile(HERE / "worker.js", root / "worker.js")
    python("swbuild.py")
    verify(dist)
    shutil.copytree(dist, OUTPUT, dirs_exist_ok=True)
    print("Built", OUTPUT)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="parkbound-web-") as tmp:
        build(Path(tmp))
