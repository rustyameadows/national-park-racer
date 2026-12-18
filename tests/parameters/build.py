"""Build a read-only race parameter reference. No engine or browser required."""
from __future__ import annotations

import argparse
import ast
import base64
import hashlib
import json
import re
import struct
import subprocess
import textwrap
from collections import defaultdict
from pathlib import Path
from xml.etree.ElementTree import fromstring

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1]
FILES = {
    'r': 'race.gd', 'p': 'pilots.gd', 'd': 'drivetrain.gd', 'i': 'items.gd',
    'c': 'collisions.gd', 'k': 'kart_controls.gd', 'h': 'chase.gd',
    'l': 'explore/lookout.gd', 'u': 'hud.gd', 'm': 'music.gd',
    's': 'suspension.gd', 'o': 'corner.gd', 'v': 'verges.gd', 'f': 'forecast.gd',
    'j': 'route.gd', 'b': 'bryce/route.gd', 'a': 'atlas/route.gd',
    'w': 'web/ui/play.js', 'g': 'web/ui/gamepad.js', 't': 'trail_badges.gd',
}
TEXT = {k: (GAME / file).read_text() for k, file in FILES.items()}
LINES = {k: s.splitlines() for k, s in TEXT.items()}
MANIFEST = HERE / 'sources.json'
CATALOG = ['race', 'boost', 'drive', 'ai', 'items', 'collision', 'road', 'input', 'controls']
MENU = set('park driver difficulty grid format autogas weather night binding touch axes'.split())
PLAY = set('autotoggle toggles rumble cammode'.split())
FIXED = set('racers spacinggrid tick marks nose finish airule roll place hold gears assisted '
            'towbank rearm wakepad roadbend scale ratio forkentry buttons '
            'pedals autoitem'.split())
DATA = set('localweather stations sandpath jumppath'.split())
ITEM_IDS = ['canopy', 'firefly', 'gustspeed', 'stonerange', 'weedlife', 'aurora', 'sun']
WEIGHT_NAMES = ['FIRST', 'FRONT', 'MIDDLE', 'CHASE', 'TAIL']
BANDS = ['1st', '2nd–3rd', '4th–6th', '7th–9th', '10th–12th']


def uri(data, mime='image/svg+xml'):
    return 'data:' + mime + ';base64,' + base64.b64encode(data).decode()


def line(key, pattern):
    return next(i for i, s in enumerate(LINES[key], 1) if re.search(pattern, s))


def val(key, pattern):
    return re.search(pattern, TEXT[key]).group(1)


def arr(key, name):
    match = val(key, r'\b' + name + r'\s*:?=\s*(\[[^\]]+\])')
    return ast.literal_eval(match)


def picture(key):
    return val('t', r'const ' + key + r' := """([\s\S]*?)"""').strip()


def badges():
    art = re.findall(r'[A-Z]+', val('t', r'\bART := \[([^\]]+)\]'))
    base = picture('FRAME')
    data = []
    for i, name in enumerate(art):
        svg = base.format(art=picture(name), top=arr('t', 'TOP')[i], base=arr('t', 'BASE')[i])
        fromstring(svg)
        data.append(uri(svg.encode()))
    assert len(data) == len(ITEM_IDS)
    return data


def road_points(file):
    packed = (GAME / file).read_bytes()
    size = struct.calcsize('<7f')
    assert len(packed) % size == 0
    return round(struct.unpack_from('<7f', packed)[6], 4)


def circuits():
    signatures = dict(re.findall(r'"([A-Z]{4})":"([^"]+)"', TEXT['f']))
    routes = re.findall(r"([A-Z]{4}):\['([^']+)','([^']+)','([^']+)'\]", TEXT['w'])
    assert len(routes) == 13, routes
    for code, name, state, course in routes:
        hz = val('v', r'"' + code + r'":\[\s*([\s\S]*?\])\]')
        start = line('v', '"' + code + '"')
        hazards = [[int(x), int(y), int(side), kind.lower()]
                   for x, y, side, kind in re.findall(r'\[(\d+),(\d+),(-?1),(\w+)\]', hz)]
        assert hazards and len(hazards) == hz.count('[')
        refs = [f'v{start}-{start+1+hz.count(chr(10))}', f'f{line("f", code)}']
        if code == 'JOTR':
            rows = ast.literal_eval(val('j', r'func supplies[^[]+(\[[^\]]+\])'))
            length = road_points('trace.dat')
            refs += ['j5', 'j130-131']
            source, k = 'route.gd', 'j'
        elif code == 'BRCA':
            rows = arr('b', 'SUPPLY')
            length = road_points('bryce/trace.dat')
            refs += ['b6', 'b9-10']
            source, k = 'bryce/route.gd', 'b'
        else:
            source, k = f'atlas/{code}/profile.dat', 'a'
            rows = json.loads((GAME / source).read_text())['rows']
            length = road_points(f'atlas/{code}/line.dat')
            refs += ['a3', 'a129-130']
        assert all(0 < item < 1 for item in rows) and rows == sorted(set(rows))
        assert all(0 <= x < y <= length for x, y, _, _ in hazards), (code, length, hazards)
        yield dict(code=code, name=name, course=course, state=state, weather=signatures[code],
                   length=length, scale=float(val(k, r'const scale_m:=([0-9.]+)')),
                   rows=rows, hazards=hazards, source=source, refs=','.join(refs))


def branch(file):
    data = (GAME / file).read_bytes()
    assert len(data) % 32 == 0
    return [round(struct.unpack_from('<f', data, i)[0], 4) for i in (0, len(data)-32)]


def settings():
    curves = [arr('d', key) for key in ('UP', 'DOWN', 'PULL', 'END', 'RATIO')]
    top = float(val('d', r'TOP:=([\d.]+)'))
    up, down, pull, end, ratio = curves
    gs = list(zip([0, *up], [*up, top], [None, *down], pull, end, ratio, strict=True))
    kartdata = re.findall(r'Vector4\(([^)]*)\),?\s*# (\w+)', TEXT['r'])
    crew = arr('w', 'crew')
    styles = val('p', r'STYLE:=\[([^\]]+)\]').title().split(',')
    assert len(crew) == len(styles) == len(kartdata) == 12
    karts = []
    for i, (raw, name) in enumerate(kartdata):
        assert name == crew[i]
        tune = [round(float(n)*100, 2) for n in raw.split(',')]
        karts.append(dict(name=name, animal=arr('w', 'species')[i], trait=arr('w', 'handling')[i],
                          style=styles[i], tune=tune, ref=line('r', r'Vector4\(.*# '+name)))
    weights = [arr('i', key) for key in WEIGHT_NAMES]
    assert all(len(w) == 7 and w[5] == 0 for w in weights)
    return dict(gears=gs, karts=karts, weights=weights, bands=BANDS, names=arr('t', 'NAMES'),
                itemKeys=ITEM_IDS, parks=list(circuits()), refill=arr('i', 'ROAD_SECONDS'),
                kicks=list(zip(*(arr('i', n) for n in ['DRIFT_COST','KICK_TIME','KICK_SPEED']))),
                sand=branch('sand.dat'), jump=branch('jump.dat'))


def expand(key, values):
    if key == 'karts':
        for i, kart in enumerate(values['karts']):
            value = ' / '.join(f'{n:g}' for n in kart['tune']) + '%'
            name = kart['name'] + ' · ' + kart['animal'].lower()
            yield (f'kart{i}', f'r{kart["ref"]},p10,w9-11', name, value,
                   f'{kart["trait"]} kart. AI style is {kart["style"]}.',
                   'Top speed, engine pull, steering and drift work in that order. '
                   'All four are multipliers on the same physics used by every driver. '
                   'A value of 100% keeps that part of the base setup unchanged.',
                   'karttop,kartpull,kartsteer,kartdrift,kartstyle')
    elif key == 'gears':
        for i, (lo, hi, down, pull, end, freq) in enumerate(values['gears'], 1):
            change = f'Shift up at {hi:g} u/s.' if i < 5 else f'Fifth uses {hi:g} u/s as its rev reference.'
            change += f' Downshift below {down:g} u/s.' if down else ' No lower gear.'
            yield (f'gear{i}', 'd5-8,d15-16,d48-57,d62-73', f'Gear {i} · pull',
                   f'{pull:g} → {end:g} u/s²', change,
                   f'Pull tapers from {pull:g} to {end:g} over {lo:g}–{hi:g} u/s. '
                   f'Speed contributes {freq:g} per u/s to the engine note in this gear.',
                   'gears,entrypull,endpull,torque,soundratio')
    elif key == 'weights':
        for i, (band, weights) in enumerate(zip(BANDS, values['weights'])):
            meaning = ', '.join(f'{name} {n:g}' for name, n in zip(values['names'], weights))
            yield ('pool'+str(i), f'i{line("i", WEIGHT_NAMES[i])},i123-143,t121',
                   band + ' · base weights', ' / '.join(f'{n:g}' for n in weights),
                   meaning + '.', 'Increase one weight to favor that item relative to the rest '
                   'of this band. Aurora is checked separately before the ordinary draw. '
                   'Sunburst reserve and repeat rules modify the ordinary pool.',
                   'place,repeat,spare,auroragap')
    elif key == 'courses':
        for park in values['parks']:
            rows, sites = park['rows'], park['hazards']
            kinds = sorted({h[3] for h in sites})
            yield ('course' + park['code'].lower(), park['refs'], park['name'],
                   f'{len(rows)} rows · {len(sites)} edges',
                   f'{park["course"]} · {park["weather"]} · {", ".join(kinds)}.',
                   f'{park["state"]}. {park["scale"]:g} race units per meter. '
                   'Row positions are fractions of the full line. Edge sections are distances '
                   'along that line, measured on the left or right as you drive. '
                   'Edge and shortcut placements are gameplay choices.',
                   'stations,edgebounds,localweather,scale' + (',forkentry' if park['code']=='JOTR' else ''))
    elif key == 'paths':
        for path, label in [('sand', 'Sand lane'), ('jump', 'Wind Window')]:
            start, end = values[path]
            yield (path+'path', 'j88-99,r239-240,r707-716', label+' · boundary',
                   f'{start:.2f}–{end:.2f} u', 'First and last road stations in the Joshua Tree branch file.',
                   f'The main-road station stored in {path}.dat runs from {start} to {end} u. '
                   'These numbers describe the fork boundaries. Takeoff and landing use separate marks.',
                   'forkentry,forkwidth,ratio,' + ('sand' if path=='sand' else 'windarc'))
    else:
        raise ValueError(key)


def category(key):
    if key in MENU:
        return 'menu'
    if key in PLAY:
        return 'switch'
    if key in FIXED:
        return 'rule'
    if key in DATA or key.startswith('course'):
        return 'route'
    return 'code'


def compile_catalog(values):
    sections, entries, excerpts = {}, {}, {}
    for name in CATALOG:
        for no, row in enumerate((HERE/(name+'.txt')).read_text().splitlines(), 1):
            if not row:
                continue
            where = f'{name}.txt:{no}'
            if row.startswith('@'):
                section, title, helptext = row[1:].split('|')
                assert section not in sections, where
                sections[section] = dict(title=title, sub=helptext)
                group = None
                continue
            if row.startswith('#'):
                group = row[1:]
                continue
            if row.startswith('%'):
                rows = expand(row[1:], values)
            else:
                head, *parts = row.split('|')
                rows = [(*head.split(' '), *parts)]
            for key, refs, title, value, brief, detail, links in rows:
                assert group and key not in entries and key not in sections, (where, key)
                assert re.fullmatch('[a-z0-9]+', key)
                for ref in refs.split(','):
                    match = re.fullmatch(r'([a-z])(\d+)(?:-(\d+))?', ref)
                    assert match, (where, ref)
                    tag, start, end = match.groups()
                    lo, hi = int(start), int(end or start)
                    assert 0 < lo <= hi <= len(LINES[tag]), (where, ref)
                    excerpt = textwrap.dedent('\n'.join(LINES[tag][lo-1:hi])).expandtabs(2)
                    assert excerpt.strip(), (where, ref)
                    excerpts[ref] = [FILES[tag], lo, excerpt]
                entries[key] = dict(section=section, group=group, title=title, value=value,
                                    brief=brief, detail=detail, links=links.split(','),
                                    refs=refs.split(','), kind=category(key))
    missing = {key: sorted(set(item['links']) - entries.keys()) for key, item in entries.items()
               if not set(item['links']).issubset(entries)}
    assert not missing, missing
    assert all(key not in item['links'] for key,item in entries.items())
    assert all(len(v['links']) == len(set(v['links'])) for v in entries.values())
    assert (MENU | DATA | PLAY) <= entries.keys()
    # Chart values must also match the individually-addressable explanations.
    for i, t in enumerate(values['refill'], 1):
        assert entries['charge'+str(i)]['value'] == f'{t:g} s'
    for i, (work, dur, power) in enumerate(values['kicks'], 1):
        assert entries['tier'+str(i)]['value'] == f'{work:g} work'
        assert entries['kicktime'+str(i)]['value'] == f'{dur:g} s'
        assert entries['kick'+str(i)]['value'] == f'+{power:g} u/s'
    return dict(sections=sections, entries=entries, excerpts=excerpts, **values)


def audit(data):
    covered = defaultdict(set)
    for file, lo, text in data['excerpts'].values():
        covered[file].update(range(lo, lo+text.count('\n')+1))
    # Report candidates, including intentional exclusions such as indices and display math.
    for key in 'rdpic':
        print(FILES[key])
        for n, row in enumerate(LINES[key], 1):
            s = row.partition('#')[0].strip()
            if n not in covered[FILES[key]] and re.search(r'\.\d+|[2-9]\d*|1\d+',s):
                print(f' {n:4} {s}')


def verify_sources(data, stamp=False):
    paths = [*FILES.values(), 'trace.dat', 'bryce/trace.dat', 'sand.dat', 'jump.dat',
             'web/compatibility.patch', 'web/overlay/session.gd']
    for park in data['parks']:
        if park['source'].endswith('.dat'):
            paths += [park['source'], f"atlas/{park['code']}/line.dat"]
    sha = {s: hashlib.sha256((GAME / s).read_bytes()).hexdigest() for s in sorted(paths)}
    if stamp:
        MANIFEST.write_text(json.dumps(sha, indent=2)+'\n')
    expected = json.loads(MANIFEST.read_text())
    mismatches = [s for s in set(sha) | set(expected) if sha.get(s) != expected.get(s)]
    if mismatches:
        raise SystemExit('Review changed source and references first. Files: ' + ', '.join(mismatches))
    data['fingerprint'] = hashlib.sha256(MANIFEST.read_bytes()).hexdigest()[:8]
    data['revision'] = 'Snapshot ' + data['fingerprint']
    # Label a clean reference with its game commit. Viewer-only commits do not change this.
    try:
        clean = subprocess.run(['git', 'diff', '--quiet', 'HEAD', '--', *paths],
                               cwd=GAME, stderr=subprocess.DEVNULL).returncode == 0
        if clean:
            commit = subprocess.check_output(['git', 'log', '-1', '--format=%H', '--', *paths],
                                             cwd=GAME, text=True).strip()
            if commit:
                data['revision'] = commit[:7]
    except (OSError, subprocess.CalledProcessError):
        pass


def render(data, art):
    data['faces'] = [uri((art/f'face_{n}.webp').read_bytes(), 'image/webp') for n in range(12)]
    data['icons'] = badges()
    script = (HERE/'viewer.js').read_text()
    style = (HERE/'style.css').read_text()
    data['license'] = (GAME/'Lato-licence.txt').read_text()
    embed = {'STYLE': style, 'JS': script,
             'DATA': json.dumps(data, ensure_ascii=False, separators=(',', ':')).replace('<', r'\u003c'),
             'CREST': uri((GAME/'web/ui/art/crest.svg').read_bytes()),
             'TOPO': uri((GAME/'web/ui/art/contours.svg').read_bytes()),
             'BLACK': uri((GAME/'Lato-Black.ttf').read_bytes(), 'font/ttf'),
             'ITALIC': uri((GAME/'Lato-HeavyItalic.ttf').read_bytes(), 'font/ttf')}
    out = (HERE/'page.html').read_text()
    for token, source in embed.items():
        out = out.replace('@@'+token+'@@', source)
    assert not re.search('@@[A-Z]+@@', out)
    return out


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--art', type=Path, help='Web export art folder containing driver WebPs')
    parser.add_argument('--out', type=Path, help='New HTML output file outside the project')
    parser.add_argument('--stamp', action='store_true', help='Update the manifest AFTER reviewing rule changes')
    parser.add_argument('--audit', action='store_true', help='List numerical source lines outside cited ranges')
    params = parser.parse_args()
    if not __debug__:
        parser.error('Validation requires normal Python without -O.')
    data = compile_catalog(settings())
    verify_sources(data, params.stamp)
    print(f"{len(data['sections'])} sections, {len(data['entries'])} entries, "
          f"{len(data['excerpts'])} cited ranges. Game {data['revision']}, fingerprint {data['fingerprint']}")
    if params.audit:
        audit(data)
    if params.out:
        if not params.art:
            parser.error('Provide --art to produce a standalone viewer.')
        if (params.out.suffix.lower() != '.html' or params.out.is_symlink()
                or params.out.name.lower() in {'balance.html', 'race-lab.html', 'index.html'}
                or GAME in params.out.resolve().parents):
            parser.error('Choose a separate HTML destination outside the game.')
        if params.out.exists() and b'<!-- PARKBOUND RACE PARAMETER REFERENCE -->' not in params.out.read_bytes()[:128]:
            parser.error('Refusing to overwrite a different file.')
        params.out.write_text(render(data, params.art))
        print(params.out, params.out.stat().st_size, 'bytes')


if __name__ == '__main__':
    main()
