"""Extract the full Skull Rock and Jumbo Rocks insert for a renderer comparison.

The output is an unpacked view of JOTR-skull, never a new terrain source.
Run from a checked-out revision with Python 3.11+ and NumPy. No GIS downloads.
"""
import argparse
import json
from pathlib import Path
import sys

import numpy as np

GPU = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(GPU))
from assetio import canonical, catalogue, check, read_block, sha, write_json

TAG = 'JOTR-skull'
STRIDE = 28


def mesh(rows, vb, ib, bits, poses):
    """Verify the indexed draws exactly as bound in Formation.draw."""
    check(bits in (16, 32) and len(vb) % STRIDE == 0, 'Invalid geometry format')
    indices = np.frombuffer(ib, '<u'+str(bits//8))
    vertices = len(vb)//STRIDE
    triangles = 0
    for row in rows:
        kind, size, start, base, first, count, *_ = row
        check(len(row) == 15 and kind in (1, 2, 4, 5, 7, 11), 'Unknown draw format')
        check(0 <= first < first + count <= poses, 'Object range outside the pose buffer')
        check(0 <= start < start + size <= len(indices) and size % 3 == 0, 'Bad index range')
        check(base >= 0 and base + int(indices[start:start+size].max()) < vertices,
              'Bad vertex range')
        triangles += size//3
    return {'vertices': vertices, 'triangles': triangles, 'draws': len(rows)}


def extract(out):
    lock = json.loads((GPU/'asset-lock.json').read_bytes())
    desc = catalogue(TAG)
    check(sha(canonical(desc)) == lock['catalogues'][TAG]['sha256'], 'Asset lock is stale')
    check(desc['version'] == 2 and desc['origin'] == [10320, 46, 1800], 'Unexpected local origin')
    files = {}
    out.mkdir()
    (out/'detail').mkdir()

    def save(name, data):
        with (out/name).open('xb') as stream:
            stream.write(data)
        files[name] = {'bytes': len(data), 'sha256': sha(data)}

    # Preserve the original draw order. The instance offsets, index starts
    # and vertex bases are relative to each owning buffer.
    body = {key: read_block(block) for key, block in desc['files'].items()}
    base, detail, course = json.loads(body['draws'])
    check(len(detail) == len(desc['pages']), 'Missing detail rows')
    check(len(course['campIds']) == len(course['camp']) == 25, 'Missing campground roads')
    check(len(body['light']) == desc['irr']**2*4 and len(body['objects']) % 64 == 0,
          'Bad lighting or instance extent')
    poses = len(body['objects'])//64
    summary = mesh(base, body['vb'], body['ib'], desc['bits'], poses)
    # The game integrates the height deltas row by row after restoring
    # byte planes. The quarter metre cap and lookup are already absolute.
    left, north, width, height = desc['bounds']
    x, y, z = desc['origin']
    shape = (2*height+1, 2*width+1)
    bed = np.frombuffer(body['bed'], '<i2').reshape(shape)
    np.cumsum(bed, axis=1, dtype='<i2', out=bed)
    check(len(body['type']) == bed.size, 'Missing surface codes')
    lookup = np.frombuffer(body['lookup'], '<i2').reshape(height//16, width//16)
    check(np.all(lookup >= -1), 'Invalid upper-surface lookup')
    cap = np.frombuffer(body['cap'], '<i2').reshape(-1, 64, 64)
    check(np.array_equal(np.sort(lookup[lookup >= 0]), np.arange(len(cap))), 'Broken cap pages')
    for key, data in body.items():
        extension = 'png' if key in ('leaves', 'sky', 'signs') else 'json' if key == 'draws' else 'bin'
        save(key+'.'+extension, data)
    save('course.json', canonical(course))
    groups = [[r[14] for r in base if r[0] == 2], [], []]
    pages = []
    for i, (page, rows) in enumerate(zip(desc['pages'], detail, strict=True)):
        layer = page['layer']
        check(i == page['id'] and layer in (0, 1) and all(r[0] == 2 for r in rows),
              'Unknown detail page')
        groups[1+layer].extend(r[14] for r in rows)
        vb, ib = (read_block(page['files'][key]) for key in ('vb', 'ib'))
        page_info = mesh(rows, vb, ib, page['bits'], poses)
        for key, buf in [('vb', vb), ('ib', ib)]:
            name = f'detail/{i:03d}-{key}.bin'
            save(name, buf)
            page_info[key] = name
        pages.append({**{k: v for k, v in page.items() if k != 'files'}, **page_info})
    for ids in groups:
        check(sorted(ids) == list(range(desc['sets'])), 'Incomplete or duplicate rock tier')
    info = {k: v for k, v in desc.items() if k not in ('pages', 'files')}
    info.update(catalogue=TAG, expectedWorld=lock['world'], sha256=sha(canonical(desc)),
                vertexStride=STRIDE, objectStride=64, objects=poses,
                base=summary, pages=pages, files=files,
                contact={'northwest': [left+x, north+z], 'heightOffset': y, 'unitsPerMetre': 128,
                         'bed': [shape[1], shape[0], .5], 'cap': [4*width, 4*height, .25],
                         'lookup': [lookup.shape[1], lookup.shape[0]], 'blocks': len(cap)})
    # Directory completion marker. Never write an index for a partial transfer.
    write_json(out/'index.json', info)
    print(TAG, len(base), 'base draws,', len(pages), 'detail pages,',
          desc['sets'], 'rock groups at each tier,', len(cap), 'contact blocks')
    print('World', lock['world'])


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('directory', type=Path, help='New temporary output directory')
    extract(cli.parse_args().directory)
