"""Extract precise collision and stop data without loading the GL scene at play time."""
import os
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import zipfile
import zlib

import numpy as np
from meshcodec import MeshArchive, positions

HERE = Path(__file__).resolve().parent / "gpu/build"
STAGE = Path("packed")
GODOT = os.environ.get("GODOT", "godot")


def split_fields(code, raw, name):
    # Keep wet-ground, vegetation and road samples read by physics.
    # The 2x painted path and dress layers are GL shader inputs.
    def block(offset):
        return offset + 8 + struct.unpack_from("<I", raw, offset+4)[0]
    p = 212
    body = bytearray(raw[:p])
    for index in range(8):
        end = block(p)
        if index in (0, 1, 3, 4, 7):
            body.extend(raw[p:end])
        elif index == 5:
            side, = struct.unpack_from("<I", raw, 8)
            colors = np.frombuffer(zlib.decompress(raw[p+8:end]), 'u1').reshape(side, side, 3)
        p = end
    if p != len(raw):
        raise ValueError(f"Invalid field metadata for {code}")
    name.write_bytes(body)
    return colors


def capture(code, temp):
    path = f"explore/{code}_path.dat"
    field = f"explore/{code}_field.dat"
    grid = Path("geometry") / (code+"walk.bin")
    full = temp/"original.dat"
    pack = temp/"world.zip"
    output = temp/"support.bin"
    subprocess.run(["node", HERE/"floor.cjs", grid, STAGE/path, full], check=True)
    with zipfile.ZipFile(pack, "w") as z:
        z.write(full, path)
        z.write(STAGE/field, field)
        z.write(STAGE/"materials/survey.dat", "materials/survey.dat")
    measure(code, pack, output)
    raw = (STAGE/path).read_bytes()
    # The last channel is a GL-only paint mask. All path and GPS points stay.
    length, compressed = struct.unpack_from("<II", raw, 0)
    samples = zlib.decompress(raw[8:8+compressed])
    n, = struct.unpack_from("<I", samples)
    boards, = struct.unpack_from("<I", samples, 16)
    cut = 20 + 8*boards + 20*n
    assert cut + 2048*2048 == len(samples) == length
    line = zlib.compress(samples[:cut], 6)
    (STAGE/f"explore/{code}_line.dat").write_bytes(struct.pack("<II", cut, len(line)) + line)
    chart = split_fields(code, (STAGE/field).read_bytes(), STAGE/f"explore/{code}_driving.dat")
    arrival = np.fromfile(str(output)+".starts", "<f4")
    return output.read_bytes(), chart, arrival


def measure(code, pack, output, *args):
    proc = subprocess.run([GODOT, "--headless", "--path", "dev", "--script",
                           HERE/"contacts.gd", "--", code, pack, output, *args],
                          timeout=100, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    print(proc.stdout, flush=True)
    if proc.returncode or "ERROR:" in proc.stdout:
        raise RuntimeError("Unable to build "+code+" driving surface")
    if Path(str(output)+".drive").stat().st_size != 24 * 240 * 8 * 4:
        raise RuntimeError("Missing driving test recording")


def check(code, temp):
    grid = Path("geometry") / (code+"floor.bin")
    stub = f"explore/{code}_support.dat"
    pack = temp/"physics.zip"
    full = temp/"playable.dat"
    subprocess.run(["node", HERE/"floor.cjs", grid, STAGE/stub, full, "support"], check=True)
    with zipfile.ZipFile(pack, "w") as z:
        z.write(full, stub)
        for path in (f"explore/{code}_driving.dat", f"explore/{code}_line.dat", "materials/survey.dat"):
            z.write(STAGE/path, path)
    measure(code, pack, temp/"restored.bin", "gpu")
    for ext in ("", ".drive"):
        if (temp/("restored.bin"+ext)).read_bytes() != (temp/("support.bin"+ext)).read_bytes():
            raise RuntimeError(f"Changed contacts or motion in {code} {ext}")
    print(f"{code} matched geometry, obstacles, views and 5,760 simulated frames")


def chart_planes(rgb):
    # A park's shaded-relief chart has nearly equal red and green levels.
    # Reversible decorrelation, then vertical and horizontal differences.
    delta = rgb.copy()
    delta[:, :, 0] -= rgb[:, :, 1]
    delta[:, :, 2] -= rgb[:, :, 1]
    delta[:, 1:] -= delta[:, :-1]
    delta[1:] -= delta[:-1]
    return delta.transpose(2, 0, 1).tobytes()


def store(code, raw, chart, arrival):
    # Tile positions have the same reversible format and decoded hash checks
    # as the original survey, with no triangulation or reduction of height data.
    archive, landing = MeshArchive(), MeshArchive()
    centers = arrival[1:].reshape(2, 2)
    reach = arrival[0] * 96
    count, = struct.unpack_from("<I", raw)
    patch = []
    offset = 4
    for _ in range(count):
        side, = struct.unpack_from("<I", raw, offset)
        offset += 4
        xyz = np.frombuffer(raw, "<f4", side*side*3, offset).reshape(side, side, 3)
        offset += xyz.nbytes
        lower, upper = xyz[1, 1, ::2], xyz[-2, -2, ::2]
        immediate = np.any(np.all((lower-reach <= centers) & (centers <= upper+reach), axis=1))
        bucket = landing if immediate else archive
        if (not patch or patch[-1][0] != side or patch[-1][2] is not bucket or
                len(patch[-1][1])*side*side >= 20000):
            patch.append((side, [], bucket))
        patch[-1][1].append(xyz)
    size, = struct.unpack_from("<I", raw, offset)
    if not count or not size or offset + 4 + size != len(raw):
        raise ValueError("Invalid contact data")
    meta = bytearray(struct.pack("<I", len(patch)))
    for i, (side, samples, bucket) in enumerate(patch):
        data = np.stack(samples)
        meta.extend(struct.pack("<II", side, len(samples)))
        meta.extend(bucket.store(i+1, 0, len(samples), side, positions(data), data.tobytes()))
    meta.extend(raw[offset:])
    if not landing.hashes or not archive.hashes:
        raise ValueError("Invalid landing zone for "+code)
    meta.extend(archive.store(len(patch)+1, 3, 1, len(chart), chart_planes(chart), chart.tobytes()))
    landing.write(Path("geometry") / (code+"landing.bin"))
    (STAGE/f"explore/{code}_support.dat").write_bytes(meta)
    archive.write(Path("geometry") / (code+"floor.bin"))


if __name__ == "__main__":
    for tag in (sys.argv[1:] or ("JOTR", "OLYM", "YOSE")):
        with tempfile.TemporaryDirectory(prefix="parkbound-contact-") as directory:
            temp = Path(directory).resolve()
            store(tag, *capture(tag, temp))
            check(tag, temp)
