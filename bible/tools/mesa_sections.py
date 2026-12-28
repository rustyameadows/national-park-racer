"""Read the three Utah bridge profiles from the packed game surface.

Run with --write to refresh the book after a terrain build. Without that flag
the generated profile must match the committed measurement byte for byte.
"""
import argparse
from pathlib import Path
import json
import struct
import sys

HERE = Path(__file__).resolve().parents[1]
ROOT = HERE.parent
sys.path.insert(0, str(ROOT / 'apple/Tools'))
from stage_ridge import source, unpack, digest


def sections():
    folder = source(ROOT)
    chart = (folder / 'NABR-ridge.json').read_bytes()
    level = json.loads(chart)
    elevations = (ROOT / 'geography/fieldwork/canyon-country/data/openings.json').read_bytes()
    controls = json.loads(elevations)['bridges']
    e, n, h = level['utm']
    vertices = unpack(folder, level['geometry']['v'])
    faces = unpack(folder, level['geometry']['i'])
    result = {}

    def sample(index):
        x, height, z = struct.unpack_from('<3f', vertices, 32*index)
        if struct.unpack_from('<H', vertices, 32*index+28)[0] != 18:
            raise ValueError('Expected a rock span')
        return e+x, n-z, h+height

    for start, count, kind in level['banks']:
        if kind != 18:
            continue
        # stone.arch emits 301 closed sections, each with 120 edges.
        # The first and opposite vertices are the crown and the underside.
        ix = struct.unpack_from(f'<{count}I', faces, 4*start)
        base = min(ix)
        if count != 300*120*6 or set(ix) != set(range(base, base+301*121)):
            raise ValueError('Changed span topology')
        x, y, crest = sample(base+150*121)
        names = [k for k,c in controls.items() if
                 abs(crest-c['crest_m']) < .02 and
                 abs(x-c['anchor'][0]) < 20 and abs(y-c['anchor'][1]) < 20]
        if len(names) != 1 or names[0] in result:
            raise ValueError('Unregistered Utah span')
        key = names[0]
        control = controls[key]
        span = control['nps']['span']
        dx, dy = control['along']
        rows = []
        for ring in range(301):
            first = base+121*ring
            top, bottom = sample(first), sample(first+60)
            s = (top[0]-x)*dx + (top[1]-y)*dy
            if abs(s) <= span/2+.001:
                if top[2] <= bottom[2] or (rows and s <= rows[-1][0]):
                    raise ValueError('Invalid section at '+key)
                rows.append([round(s, 3), round(top[2], 3), round(bottom[2], 3)])
        mid = rows[len(rows)//2]
        if mid[0] != 0 or abs(mid[1]-mid[2]-control['nps']['thickness']) > .01:
            raise ValueError('Midspan changed at '+key)
        result[key] = rows
    if set(result) != set(controls):
        raise ValueError('Incomplete bridge set')
    return dict(source=digest(chart), register=digest(elevations),
                columns=['offset along span (m)', 'crown (m NAVD88)', 'underside (m NAVD88)'], bridges=result)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--write', action='store_true')
    target = HERE / 'measurements/mesa-bridges.json'
    text = json.dumps(sections(), separators=(',', ':'), allow_nan=False)+'\n'
    if parser.parse_args().write:
        target.write_text(text)
    elif text != target.read_text():
        raise SystemExit('Bridge profiles differ from the game. Review before refreshing.')
    print('Three bridge profiles match the packed game surfaces.')
