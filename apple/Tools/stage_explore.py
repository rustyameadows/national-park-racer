#!/usr/bin/env python3
"""Stage original visit surveys, ranger props, trail maps and support grids."""
import gzip
import hashlib
import io
import json
from pathlib import Path
import re
import shutil
import struct
import sys
import zipfile
import zlib


def contacts(stub):
    # Godot 4 Variant array [solids, chips, caps, count, stops]. Retain the
    # cell index and insertion order of the original physics capture. There
    # are no script objects here, just dictionaries of Vector2i and Vector4.
    cursor = 4 + 16 * struct.unpack_from('<I', stub, 0)[0]
    def unpack(fmt):
        nonlocal cursor
        result = struct.unpack_from(fmt,stub,cursor)
        cursor += struct.calcsize(fmt)
        return result
    size, tag, count = unpack('<III')
    if (tag, count) != (28,5) or cursor + size - 8 > len(stub):
        raise ValueError("Invalid visit collisions")
    cells = {}
    for pebble in (False,True):
        kind, n = unpack('<II')
        if kind != 27 or n > 200000:
            raise ValueError("Expected a cell dictionary")
        for _ in range(n):
            key,x,z,tag,nodes = unpack('<IiiII')
            if key != 6 or tag != 28 or nodes>4096:
                raise ValueError("Invalid contact cell")
            entries = cells.setdefault((x,z),[])
            for _ in range(nodes):
                typ,v = unpack('<I16s')
                if typ != 12:
                    raise ValueError("Expected a contact vector")
                entries.append((pebble,v))
    kind, n = unpack('<II')
    if kind != 27 or n > 500000:
        raise ValueError("Expected stone lookup")
    caps = set()
    for _ in range(n):
        typ,v,boolean,value = unpack('<I16sII')
        if (typ,boolean,value)!=(12,1,1):
            raise ValueError("Invalid stone record")
        caps.add(v)
    output = bytearray()
    for (x,z), entries in cells.items():
        output.extend(struct.pack('<iiI',x,z,len(entries)))
        for pebble,v in entries:
            output.extend(v)
            output.append(2 if pebble else int(v in caps))
    integer, total, array, n = unpack('<IiII')
    if (integer, array, n) != (2, 28, 5) or total <= 0:
        raise ValueError("Missing visit lookouts")
    def scalar():
        nonlocal cursor
        tag, = unpack('<I')
        if tag in (4, 21):
            length, = unpack('<I')
            if length > 1024:
                raise ValueError("Invalid lookout text")
            text = stub[cursor:cursor+length].decode('utf-8')
            cursor += (length + 3) & ~3
            return text
        if tag == 9:
            return unpack('<fff')
        if tag in (3, 0x10003):
            return unpack('<f' if tag == 3 else '<d')[0]
        raise ValueError("Unknown lookout value")
    stops = []
    for _ in range(n):
        typ, fields = unpack('<II')
        if typ != 27 or fields != 8:
            raise ValueError("Invalid lookout record")
        row = {}
        for _ in range(fields):
            key = scalar()
            row[key] = scalar()
        if set(row) != {"d", "s", "eye", "target", "note", "source", "title", "fov"}:
            raise ValueError("Incomplete lookout")
        stops.append(row)
    if cursor + 8 != len(stub):
        raise ValueError("Unexpected lookout trailer")
    return output, stops

def stage_explore(root, destination):
    root, destination = Path(root).resolve(), Path(destination).resolve()
    gpu = root / 'web' / 'gpu'
    source = gpu / 'bundles'
    if destination == source or source in destination.parents or destination in source.parents:
        raise ValueError("Separate visit staging directory required")
    (destination / "pages").mkdir(parents=True, exist_ok=True)
    support = gpu / 'support'
    index = json.loads((support / 'index.json').read_bytes())
    def asset(name):
        entry = index[name]
        data = bytearray()
        for path, size, digest in (entry[3] if len(entry) == 4 else [entry]):
            if not re.fullmatch(r'data/\w+-[a-f0-9]{16}\.bin', path):
                raise ValueError("Bad asset path")
            part = (support / path).read_bytes()
            if len(part) != size or hashlib.sha256(part).hexdigest() != digest:
                raise ValueError("Damaged support " + path)
            data.extend(part)
        if len(data) != entry[1] or hashlib.sha256(data).hexdigest() != entry[2]:
            raise ValueError("Damaged support " + name)
        return data
    pages = {}
    def add(data):
        if isinstance(data, list):
            for entry in data:
                add(entry)
        elif isinstance(data, dict):
            if "chunks" in data:
                for path, _, _, _, size, digest in data["chunks"]:
                    path = path.lstrip("/")
                    if path != "pages/" + digest[:24] + ".bin" or not re.fullmatch("[a-f0-9]{64}", digest):
                        raise ValueError("Invalid visit page")
                    pages[path] = (size, digest)
            else:
                for entry in data.values():
                    add(entry)
    for code in ("JOTR", "OLYM", "YOSE"):
        name = code + "-walk.json"
        site = json.loads((source / name).read_bytes())
        if site["name"] != code + "-walk" or site["version"] != 3:
            raise ValueError("Unsupported visit catalogue")
        add(site)
        shutil.copyfile(source / name, destination / name)
        # floor + landing form a single lossless survey. Keep its native PBG2
        # records, so build hosts need neither Node nor a geometry library.
        archive = bytearray()
        for suffix in ("floor", "landing"):
            raw = gzip.decompress(asset(code + suffix))
            if raw[:8] != b'PBG2\0\0\0\0':
                raise ValueError("Invalid survey")
            archive.extend(raw[8:])
        (destination / (code + '-ground.bin')).write_bytes(archive)
        with zipfile.ZipFile(io.BytesIO(asset(code + 'field'))) as field:
            prefix = 'explore/' + code
            raw, stops = contacts(field.read(prefix + '_support.dat'))
            driving = field.read(prefix + '_driving.dat')
            mapping = struct.unpack_from('<50i', driving, 12)
            nav = {"lookouts": stops, "mapping": mapping}
            (destination / (code + '-views.json')).write_text(json.dumps(nav,separators=(',', ':')))
            # 1 m shoreline is the authoritative depth mask. Do not use the
            # filtered, artist-facing half-metre paint texture for placement.
            offset = 212
            for _ in range(2):
                offset += 8 + struct.unpack_from('<I',driving,offset+4)[0]
            length, compressed = struct.unpack_from('<II', driving, offset)
            water = zlib.decompress(driving[offset+8:offset+8+compressed])
            if len(water) != length or length != site['visit']['size']**2//4:
                raise ValueError("Invalid surveyed shoreline")
            (destination / (code + '-water.bin')).write_bytes(water)
            (destination / (code + '-solids.bin')).write_bytes(raw)
            line = field.read(prefix + '_line.dat')
            size, compressed = struct.unpack_from('<II', line)
            samples = zlib.decompress(line[8:])
            if len(samples) != size or len(line) != compressed + 8:
                raise ValueError("Invalid trail survey")
            (destination / (code + '-line.bin')).write_bytes(samples)
            (destination / (code + '-finds.json')).write_bytes(field.read(prefix + '_finds.dat'))
    for path, (size, digest) in pages.items():
        src, dst = source / path, destination / path
        if src.stat().st_size != size or hashlib.sha256(src.read_bytes()).hexdigest() != digest:
            raise ValueError("Damaged visit page " + path)
        if not dst.exists() or dst.stat().st_size != size or hashlib.sha256(dst.read_bytes()).hexdigest() != digest:
            shutil.copyfile(src, dst)
    print(f"Parkbound • 3 Explore surveys, {len(pages)} verified pages, {sum(s for s,_ in pages.values())/1048576:.1f} MiB")


if __name__ == '__main__':
    stage_explore(sys.argv[1], sys.argv[2])
