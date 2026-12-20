"""Package an existing static game folder with the Linux Firefox launcher."""
import argparse
from pathlib import Path
import shutil
import subprocess
from zipfile import ZipFile, ZIP_STORED, ZIP_DEFLATED

HERE = Path(__file__).resolve().parent


def prepare(game, folder):
    for key in ["sw.js", "index.html", "packs.js", "gpu/cast.json", "gpu/JOTR-skull.json",
                "gpu/JOTR-region.json", "gpu/OLYM-region.json", "gpu/YOSE-region.json"]:
        if not (game / key).is_file():
            raise SystemExit("Missing release file " + key)
    if game != folder / "game":
        shutil.copytree(game, folder / "game")
    for file in ["motion.py", "parkbound_flick.py", "play_local.py", "visit.py", "Play.c"]:
        shutil.copyfile(HERE / file, folder / file)
    shutil.copyfile(HERE / "linux.txt", folder / "Read me.txt")
    subprocess.run(["cc", "-Wall", "-Werror", "-O2", "Play.c", "-o", "Play"], cwd=folder, check=True)


def archive(folder):
    files = [folder / f for f in ["Play", "Play.c", "visit.py", "play_local.py", "motion.py", "parkbound_flick.py", "Read me.txt"]]
    files.extend(p for p in sorted((folder / "game").rglob("*")) if p.is_file())
    dest = folder.parent / (folder.name + ".zip")
    with ZipFile(dest, mode="x", allowZip64=True) as z:
        for path in files:
            if path.is_symlink() or not path.resolve().is_relative_to(folder):
                raise ValueError("Unexpected file " + str(path))
            method = ZIP_STORED if path.suffix in {".bin", ".png", ".webp", ".gz"} else ZIP_DEFLATED
            z.write(path, path.relative_to(folder.parent), method)
    with ZipFile(dest) as z:
        if z.testzip() is not None:
            raise RuntimeError("ZIP verification failed")
        if not (z.getinfo(folder.name + "/Play").external_attr >> 16) & 0o111:
            raise RuntimeError("Missing launcher execute bit")
    print(f"Verified {dest} with {len(files)} files")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("game", type=Path, help="Static web/build.py export")
    parser.add_argument("folder", type=Path, help="New destination or the parent of an existing game/ export")
    parser.add_argument("--zip", action="store_true")
    args = parser.parse_args()
    prepare(args.game.resolve(), args.folder.resolve())
    if args.zip:
        archive(args.folder.resolve())
