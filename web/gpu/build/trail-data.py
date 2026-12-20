"""Translate the original three Explore surveys into documented arrays.

The .bin payloads come from the versioned support and rendering packs. This
runs offline. It never executes GDScript, decodes arbitrary objects or updates
game files. See explore/ground.gd, web/gpu/game.patch and web/ui/survey.js.
"""
import argparse
import gzip
import io
import json
import math
from pathlib import Path
import re
import struct
import sys
import zipfile
import zlib

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from assetio import EXPLORE, HERE, catalogue, check, read_support, read_block, sha, write_json


def unpack_line(a):
    count, length, width, datum, bridges = struct.unpack_from('<IfffI', a, 0)
    j = 20 + 8 * bridges
    check(j + count*20 == len(a), 'Trail length mismatch')
    return (length, width, datum, list(struct.iter_unpack('<ff', a[20:j])),
            a[j:j+12*count], a[j+12*count:])


def parts(a, offset, n):
    for _ in range(n):
        length, packed = struct.unpack_from('<II', a, offset)
        offset += 8
        raw = zlib.decompress(a[offset:offset+packed])
        check(len(raw) == length, 'Bad driving layer')
        yield raw
        offset += packed
    check(offset == len(a), 'Unexpected driving bytes')


def decode_mesh(data):
    """Losslessly undo meshcodec.positions and contactpack.chart_planes."""
    import numpy as np
    b = gzip.decompress(data)
    check(b[:8] == b'PBG2\0\0\0\0', 'Invalid support header')
    cursor = 8
    while cursor < len(b):
        number, kind, count, side, size = struct.unpack_from('<IBHII', b, cursor)
        cursor += 15
        body = memoryview(b)[cursor:cursor+size]
        cursor += size
        check(len(body) == size, 'Short contact group')
        if kind == 0:
            # Y values were differenced as unsigned integers preserving float32 bits.
            axes = np.frombuffer(body, '<u4', count*side*2).reshape(2, count, side)
            delta = np.frombuffer(body, 'u1', offset=axes.nbytes).reshape(4, count, side, side)
            delta = np.ascontiguousarray(delta.transpose(1, 2, 3, 0)).view('<u4')[..., 0]
            xyz = np.empty((count, side, side, 3), '<u4')
            xyz[..., 0] = axes[0, :, None, :]
            xyz[..., 2] = axes[1, :, :, None]
            np.cumsum(delta, axis=2, dtype='<u4', out=xyz[..., 1])
            check(np.isfinite(xyz.view('<f4')).all(), 'Invalid elevation')
            yield number, xyz.tobytes()
        else:
            check(kind == 3 and count == 1, 'Unexpected contact codec')
            rgb = np.frombuffer(body, 'u1').reshape(3, side, side)
            rgb = rgb.cumsum(1, dtype='u1').cumsum(2, dtype='u1')
            rgb[0] += rgb[1]
            rgb[2] += rgb[1]
            yield number, rgb.transpose(1, 2, 0).tobytes()


def measurements(data):
    """Read the small, closed set of scalar and vector types in contacts.gd.

    Return dictionaries as pairs, since cells and footprints have vector keys.
    Preserve insertion order and repeated entries in adjacent cells.
    """
    b = io.BytesIO(data)

    def read(fmt):
        return struct.unpack('<'+fmt, b.read(struct.calcsize('<'+fmt)))

    def item(depth=0):
        check(depth < 16, 'Unexpected record depth')
        kind, = read('I')
        if kind == 1:
            return bool(read('I')[0])
        if kind in (2, 3, 65538, 65539):
            return read({2:'i', 3:'f', 65538:'q', 65539:'d'}[kind])[0]
        if kind in (4, 21):
            n, = read('I')
            return b.read((n+3)//4*4)[:n].decode('utf8')
        if kind in (5, 6, 9, 12):
            return read({5:'ff', 6:'ii', 9:'fff', 12:'ffff'}[kind])
        if kind in (27, 28):
            n, = read('I')
            check(n < len(data)//4, 'Bad contact count')
            if kind == 27:
                return [(item(depth+1), item(depth+1)) for _ in range(n)]
            return [item(depth+1) for _ in range(n)]
        raise ValueError(f'Unhandled survey variant {kind} at {b.tell()-4}')

    solids, pebbles, caps, count, stops = item()
    check(b.tell() == len(data), 'Unexpected survey metadata')
    check(all(enabled is True for _, enabled in caps), 'Invalid contact caps')
    return dict(cellMetres=6, count=count, solids=solids, chips=pebbles,
                caps=[p for p, _ in caps], viewpoints=[dict(stop) for stop in stops])


def archive(code, tag):
    with zipfile.ZipFile(io.BytesIO(read_support(code+'field'))) as z:
        return z.read(f'explore/{code}_{tag}.dat')


def entrance(code):
    """Home trail tangent from lost_found.gd, visit.gd and trail.gd."""
    packet, = parts(archive(code,'line'),0,1)
    length, _, _, _, path, _ = unpack_line(packet)
    scale = catalogue(code+'-walk')['scale']
    n = len(path)//12

    def at(station):
        t = (station % length)*n/length
        i = int(t)
        a = struct.unpack_from('<fff', path, i*12)
        b = struct.unpack_from('<fff', path, ((i+1)%n)*12)
        return tuple((a[j]+(b[j]-a[j])*(t-i))/scale for j in (0,2))

    station = length*.19-15 if code == 'OLYM' else 0.
    x,z = at(station)
    a,b = at(station-2),at(station+2)
    return dict(x=x,z=z,heading=math.atan2(b[0]-a[0],a[1]-b[1]),station=station)


def road_data(code):
    a = archive(code, 'driving')
    x, z, n = struct.unpack_from('<iii', a)
    tiles, division, water, cover, streets = parts(a, 212, 5)
    check(len(water) == len(cover) == n*n and len(tiles) == (n//16)**2*4, 'Invalid local field')
    return [x,z,n], a[12:212], tiles, division, water, cover, json.loads(streets)


def crossings(code):
    # Only project the span data. Deck profile and the extra east width of
    # Sentinel Bridge live in explore/crossings.gd.
    raw = (HERE.parents[1]/'explore/crossings.gd').read_text()
    out = []
    if code == 'JOTR':
        return out
    for line in raw.splitlines():
        if 'spans.append(Span.new(' not in line:
            continue
        txt = line.split('Span.new(', 1)[1][:-2]
        name, rest = txt[1:].split('",', 1)
        if (code == 'OLYM') != (name == 'Taft Creek'):
            continue
        a, b = re.findall(r'Vector3\(([^)]+)\)', rest)
        numbers = lambda s: list(map(float, s.split(',')))
        rise, width, road, parapet, *timber = rest.rsplit('),',1)[1].split(',')
        out.append(dict(name=name, start=numbers(a), end=numbers(b), crown=float(rise),
                        width=float(width), road=float(road), parapet=parapet=='true',
                        timber=timber==['true'], eastExtra=3.34 if name=='Sentinel Bridge' else 0))
    check(len(out) == (1 if code == 'OLYM' else 6), 'Check the bridge source')
    return out


def export(code, dest):
    import numpy as np
    walk = catalogue(code+'-walk')
    meta = {'version':1, 'code':code, 'origin':walk['origin'], 'scale':walk['scale'],
            'cellMetres':96 if code=='JOTR' else 32, 'files':{}}
    dest.mkdir()

    def write(key, data):
        with (dest/key).open('xb') as stream:
            stream.write(data)
        meta['files'][key] = {'bytes':len(data), 'sha256':sha(data)}

    def info(key, obj):
        write(key, json.dumps(obj, separators=(',', ':'), ensure_ascii=False, allow_nan=False).encode()+b'\n')

    source, = parts(archive(code,'line'),0,1)
    length, width, datum, decks, path, gps = unpack_line(source)
    extent, mapping, ids, routes, water, cover, streets = road_data(code)
    check(walk['visit']['extent'] == extent+[width] and walk['origin'] == datum, 'Map datum mismatch')
    meta.update(bounds=extent, entrance=entrance(code), length=length, width=width, decks=decks, spans=crossings(code))
    for name, value in [('trail',path),('gps',gps),('mapping',mapping),('shoreline',water),('cover',cover)]:
        write(name+'.bin',value)
    info('streets.json',streets)

    # Verify that the contact package and the ground mask used by the GPU agree.
    n = extent[-1]
    paint = np.frombuffer(read_block(walk['visit']['field']),'u1').reshape(n*2,n*2,4)
    check(paint[::2,::2,2].tobytes() == water, 'Different wet ground in scene and physics')
    for i, (off,) in enumerate(struct.iter_unpack('<i', ids)):
        j,k = divmod(i,n//16)
        chunk = paint[j*32:j*32+32,k*32:k*32+32,:2]
        if off < 0:
            check(not chunk.any(), 'Road exists outside contact mask')
        else:
            check(chunk.tobytes() == routes[off:off+2048], 'Different contact and drawing masks')
    write('field.bin',paint.tobytes())

    blocks = {}
    for name in ('floor','landing'):
        for k, data in decode_mesh(read_support(code+name)):
            check(k not in blocks, 'Duplicate landing group')
            blocks[k] = data
    raw = archive(code,'support')
    total, = struct.unpack_from('<I',raw)
    p = 4
    out = bytearray()
    groups = []
    for _ in range(total):
        side, count, index, size = struct.unpack_from('<IIiI',raw,p)
        p += 16
        block = blocks.pop(-index)
        check(size == len(block) == count*side*side*12, 'Invalid vertex count')
        groups.append(dict(side=side, tiles=count, byteOffset=len(out), group=-index))
        out.extend(block)
    meta.update(groups=groups, skirt=0 if code=='JOTR' else 1)
    write('xyz.bin',out)
    size, = struct.unpack_from('<I',raw,p)
    contacts = measurements(raw[p+4:p+4+size])
    info('contacts.json',contacts)
    p += 4+size
    index, size = struct.unpack_from('<iI',raw,p)
    chart = blocks.pop(-index)
    check(p+8 == len(raw) and not blocks and len(chart) == size == 3*n*n, 'Unexpected relief length')
    write('relief.bin',chart)
    write_json(dest/'index.json',meta)
    print(code,len(groups),'groups',sum(a['tiles'] for a in groups),'ground meshes',
          contacts['count'],'obstacles',len(contacts['viewpoints']),'views')


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('park',choices=EXPLORE)
    group=parser.add_mutually_exclusive_group(required=True)
    group.add_argument('--entry', action='store_true', help='Print the starting point only')
    group.add_argument('destination',type=Path,nargs='?',help='Path to a new directory outside the repository')
    args=parser.parse_args()
    if args.entry:
        print(json.dumps(entrance(args.park)))
    else:
        export(args.park,args.destination)
