"""PARKBOUND source bundles. Read a WebGPU buffer without Godot or a GPU.

Use the standard library for verification. Only read_block needs NumPy.
Paths in a catalogue are relative to its containing directory.
"""
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import re

HERE = Path(__file__).resolve().parent
BUNDLES = HERE / 'bundles'
SUPPORT = HERE / 'support'
PARKS = 'JOTR OLYM YOSE BRCA ROMO WHSA GRSM YELL ACAD REDW MORA LAVO SUCR'.split()
EXPLORE = PARKS[:3]
STAGES = ['AMBO', 'KELS', 'ARTD']
# Regional districts keep race, Explore, contact and art together.
# Historical GRSM, SUCR and REDW still have their own standalone race packs.
MOUNTAINS = [key+'-ridge' for key in ('SHEN','ABBT','LINN','SMKY')]
ISLANDS = [key+'-ridge' for key in ('AKAK','HILO','HAVO','COCR')]
BIG_BEND = [key+'-ridge' for key in ('BOQU','CHIS','ROSS','ELEN')]
ARIZONA = [key+'-ridge' for key in ('WACA','BONI','WUPA','GRCA')]
CALIFORNIA = [key+'-ridge' for key in ('BALD','MEND','PSUR','LEOC')]
STAIRCASE = [key+'-ridge' for key in ('AMPH','HOGB','LCYN','BURR')]
CANYON_COUNTRY = [key+'-ridge' for key in ('GOOS','VALL','MOKI','NABR')]
PACIFIC_PASSAGE = [key+'-ridge' for key in ('DIAB','DECP','EBEY')]
HIGH_SIERRA = [key+'-ridge' for key in ('SEQU','KICA','TIOG')]
RIDGE_GROUPS = (MOUNTAINS, ISLANDS, BIG_BEND, ARIZONA, CALIFORNIA, STAIRCASE, CANYON_COUNTRY, PACIFIC_PASSAGE, HIGH_SIERRA)
RIDGE = [tag for group in RIDGE_GROUPS for tag in group]
if len(RIDGE) != len(set(RIDGE)):
    raise ValueError('A regional catalogue belongs to more than one road trip')
TAGS = ['cast', 'textures', *PARKS, *STAGES, *RIDGE, 'JOTR-skull'] + [
    code + '-' + suffix for code in [*EXPLORE,'VOGS',*STAGES] for suffix in ('walk', 'region', 'stands', 'kit')]
AUX = ['gauge'] + [p+'play' for p in PARKS+STAGES] + [
    p + suffix for p in EXPLORE for suffix in ('field', 'landing', 'floor')]
PNG = ['icons.png', 'sunrise.png']


def sha(data):
    return hashlib.sha256(data).hexdigest()


def canonical(data):
    return json.dumps(data, sort_keys=True, separators=(',', ':'), allow_nan=False).encode()


def write_json(path, data):
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2, allow_nan=False)+'\n')


def check(valid, detail):
    if not valid:
        raise ValueError(detail)


def catalogue(tag, root=BUNDLES):
    check(tag in TAGS, 'Unknown GPU catalogue ' + tag)
    return json.loads((root / (tag+'.json')).read_bytes())


def records(value):
    if isinstance(value, dict):
        if 'chunks' in value and 'size' in value:
            yield value
        else:
            for entry in value.values():
                yield from records(entry)
    elif isinstance(value, list):
        for entry in value:
            yield from records(entry)


def chunks(desc):
    offset = 0
    masks = desc.get('steps', [0]*len(desc['chunks']))
    for chunk, mask in zip(desc['chunks'], masks, strict=True):
        path, start, rows, width, size, digest = chunk
        check(re.fullmatch(r'[0-9a-f]{64}', digest) and path == 'pages/'+digest[:24]+'.bin',
              'Bad page identity '+path)
        check(start == offset and width > 0 and rows > 0 and 0 < size <= 4194304,
              'Bad dimensions '+path)
        check(not mask or (width <= 32 and 0 < mask < 1 << width), 'Bad step mask '+path)
        offset += rows*width
        yield path, start, rows, width, size, digest, mask
    check(offset == desc['size'], 'Buffer extent mismatch')


def plane_bytes(root, path, size, digest, count):
    packed = (root/path).read_bytes()
    check(len(packed) == size and sha(packed) == digest, 'Damaged GPU page '+path)
    raw = gzip.decompress(packed)
    check(len(raw) == count, 'Wrong decompressed size '+path)
    return raw


def read_block(desc, root=BUNDLES):
    """Return bytes in the original little-endian, interleaved layout."""
    import numpy as np
    out = bytearray(desc['size'])
    for path, start, n, w, size, digest, mask in chunks(desc):
        data = plane_bytes(root, path, size, digest, n*w)
        planes = np.frombuffer(data, 'u1').reshape(w, n)
        if mask:
            planes = planes.copy()
            for i in range(w):
                if mask & (1 << i):
                    np.cumsum(planes[i], dtype='u1', out=planes[i])
        out[start:start+n*w] = planes.T.tobytes()
    return out


def verify_catalogues(root=BUNDLES, tags=TAGS):
    """Check the content closure, including tables nested inside page sets."""
    seen, summary, files = {}, {}, set()
    for tag in tags:
        desc = catalogue(tag, root)
        files.add(tag+'.json')
        refs = set()
        for block in records(desc):
            for name, _, n, w, size, digest, mask in chunks(block):
                meta = n*w, size, digest
                if name in seen:
                    check(seen[name] == meta, 'Conflicting GPU page '+name)
                else:
                    plane_bytes(root, name, size, digest, n*w)
                    seen[name] = meta
                refs.add(name)
        check(refs, 'Empty catalogue '+tag)
        summary[tag] = {'sha256': sha(canonical(desc)), 'pages': len(refs),
                        'bytes': sum(seen[p][1] for p in refs)}
    files.update(seen)
    if 'textures' in tags:
        for name in PNG:
            data = (root/name).read_bytes()
            check(data.startswith(b'\x89PNG\r\n\x1a\n'), 'Missing texture '+name)
            files.add(name)
            summary[name] = {'sha256': sha(data), 'bytes': len(data)}
    print(f'{len(tags)} GPU catalogues, {len(seen):,} distinct pages, {sum(v[1] for v in seen.values()):,} packed bytes')
    return summary, files


def support_manifest(game):
    # Keep the exact entries selected by supportFiles() in ../ui/run.js,
    # except the engine itself. This data has a different codec from the GPU.
    raw = (game/'packs.js').read_text().split('=', 1)[1].strip().rstrip(';')
    index = json.loads(raw)
    return {k: index[k] for k in AUX}


def read_support(name, root=SUPPORT, index=None):
    if index is None:
        index = json.loads((root/'index.json').read_bytes())
    entry = index[name]
    rows = entry[3] if len(entry) == 4 else [entry]
    out = bytearray()
    for path, length, digest in rows:
        check(path == f'data/{name}-{digest[:16]}.bin' and re.fullmatch(r'[0-9a-f]{64}', digest),
              'Invalid support file '+path)
        data = (root/path).read_bytes()
        check(len(data) == length and sha(data) == digest, 'Damaged support file '+path)
        out.extend(data)
    check(len(out) == entry[1] and sha(out) == entry[2], 'Incomplete support pack '+name)
    return out


def verify_support(root=SUPPORT, index=None):
    if index is None:
        index = json.loads((root/'index.json').read_bytes())
    check(set(index) == set(AUX), 'Wrong support packs')
    files = set()
    for name in AUX:
        read_support(name, root, index)
        entry = index[name]
        for row in entry[3] if len(entry) == 4 else [entry]:
            files.add(row[0])
    print(f'{len(index)} gameplay packs, {len(files)} files, {sum(e[1] for e in index.values()):,} bytes')
    return files


def copy_files(source, dest, files):
    for key in sorted(files):
        target = dest / key
        target.parent.mkdir(parents=True, exist_ok=True)
        data = (source / key).read_bytes()
        if not target.exists() or target.read_bytes() != data:
            target.write_bytes(data)


def stage_game(game, output):
    """Export a complete replacement to an empty directory. Never erase a release."""
    if output.exists() and any(output.iterdir()):
        raise ValueError('Choose an empty staging directory')
    _, used = verify_catalogues(game/'gpu')
    support = support_manifest(game)
    pieces = verify_support(game, support)
    copy_files(game/'gpu', output/'bundles', used)
    copy_files(game, output/'support', pieces)
    write_json(output/'support/index.json', support)

def assemble(rows, local):
    # Compose 3-by-4 affine transforms. Validate all 468 mesh poses using
    # ordinary Python so the checkout can be verified without a GPU or SDK.
    return [sum(rows[r*4+k]*local[k*4+c] for k in range(3)) + (rows[4*r+3] if c == 3 else 0)
            for r in range(3) for c in range(4)]


def verify_rig():
    cast = catalogue('cast')
    rig = json.loads((HERE/'rig.json').read_bytes())
    check(rig['version'] == 1 and len(rig['drivers']) == 12, 'Wrong rig version or cast')
    first = weight = 0
    for i, (d, pose) in enumerate(zip(cast['drivers'], rig['drivers'], strict=True)):
        label = 'Rig mismatch for ' + d['name']
        check(pose['id'] == i and d['name'] == pose['name'] and d['parts'] == len(pose['parts'])
              and first == pose['start'] == d['start'] and pose['weightStart'] == weight, label)
        transforms = []
        for j, node in enumerate(pose['joints']):
            parent = node['parent']
            check((-1 == parent and j == 0) or 0 <= parent < j, label)
            tf = node['local']
            transforms.append(tf if parent == -1 else assemble(transforms[parent], tf))
        shapes = []
        for index, part in enumerate(pose['parts']):
            check(part['actor'] == first+index and 0 <= part['joint'] < len(transforms), label)
            actual = transforms[part['joint']]
            check(len(part['matrix']) == 12 and all(abs(a-b) < .00001 for a, b in
                  zip(part['matrix'], actual, strict=True)), label + ' matrix')
            if part.get('channels'):
                n = len(part['channels'])
                shapes.append([index, weight, n])
                check(part['firstWeight'] == weight, label + ' shape')
                weight += n
        first += d['parts']
        check(d['shapes'] == shapes and len(pose['weights']) == weight-pose['weightStart'], label)
    check(first == cast['actors'] == rig['actors'] and weight == cast['weights'] == rig['weights'],
          'Global part or morph count changed')
    print(f'{first} part transforms, {weight} shape weights')
    return sha(canonical(rig))


def files_in(folder):
    return {f.relative_to(folder).as_posix() for f in folder.rglob('*.bin')}


def verify_tracked():
    """Ensure a second checkout will actually receive the assets being verified."""
    import subprocess
    root = HERE.parents[1]
    art = root/'art'
    checked = set()
    for line in (art/'SHA256SUMS').read_text().splitlines():
        digest, name = line.split('  ', 1)
        path = art/name
        check(path.resolve().is_relative_to(art) and path.suffix.lower() == '.png'
              and name not in checked, 'Invalid art record ' + name)
        check(sha(path.read_bytes()) == digest, 'Changed master art ' + name)
        checked.add(name)
    masters = {p.relative_to(art).as_posix() for p in art.rglob('*') if p.suffix.lower() == '.png'}
    check(checked == masters and checked, 'Check art/SHA256SUMS for missing or extra masters')
    roots = ['art', 'geography', 'atlas', 'explore', 'lighting', 'materials', 'sounds',
             'paddock', 'postcards', 'bryce', 'web/gpu', 'web/ui/art']
    def git(*args):
        return subprocess.check_output(['git', *args, '--', *roots], cwd=root).split(b'\0')[:-1]
    index = {s.decode() for s in git('ls-files', '--cached', '-z')}
    # Also catch accidental ignore rules. Ignore only local housekeeping files.
    absent = set()
    for folder in roots:
        for path in (root/folder).rglob('*'):
            if (path.name in {'.DS_Store', 'Thumbs.db'} or '__pycache__' in path.parts
                    or not path.is_file()):
                continue
            name = path.relative_to(root).as_posix()
            if name not in index or path.is_symlink():
                absent.add(name)
    check(not absent, 'Assets missing from Git or symlinked: ' + ', '.join(sorted(absent)[:8]))
    dirty = git('diff', '--no-ext-diff', '--name-only', '-z')
    check(not dirty, 'Unstaged asset changes: ' + ', '.join(x.decode() for x in dirty[:8]))
    print(f'{len(checked)} art masters verified, {len(index):,} indexed files in shared directories')


def revision():
    # Include all placement code. A terrain patch depends on its runtime,
    # including roadside adjustments, plant exclusions and contact queries.
    summary, files = verify_catalogues()
    check(files_in(BUNDLES/'pages') == {p[6:] for p in files if p.startswith('pages/')},
          'Unused or missing GPU pages')
    check({p.stem for p in BUNDLES.glob('*.json')} == set(TAGS), 'Check catalogue list')
    support = json.loads((SUPPORT/'index.json').read_bytes())
    check(files_in(SUPPORT) == verify_support(), 'Unused or missing gameplay bytes')
    rig = verify_rig()
    runtime = {p.name: sha(p.read_bytes().replace(b'\r\n', b'\n'))
               for p in sorted((HERE/'runtime').iterdir()) if p.suffix in {'.wgsl', '.js'}}
    terrain = {key: summary[key]['sha256'] for key in TAGS if key not in ('cast', 'textures')}
    data = {'catalogues': summary, 'rig': rig, 'gameplay': sha(canonical(support)), 'runtime': runtime}
    fields = {'geometry': terrain, 'gameplay': data['gameplay'], 'runtime': runtime}
    return {'version': 1, 'world': sha(canonical(fields)), 'combined': sha(canonical(data)), **data}


def compare_game(game):
    # Compare the actual bytes, not a version label or the number of files.
    for name in [tag+'.json' for tag in TAGS]+PNG:
        check((game/'gpu'/name).read_bytes() == (BUNDLES/name).read_bytes(), 'Game differs at '+name)
    check(files_in(game/'gpu/pages') == files_in(BUNDLES/'pages'), 'Different GPU page list')
    verify_catalogues(game/'gpu')
    index = support_manifest(game)
    check(index == json.loads((SUPPORT/'index.json').read_bytes()), 'Different gameplay packs')
    verify_support(game, index)
    for src in (HERE/'runtime').iterdir():
        if src.suffix in {'.js', '.wgsl'}:
            check(src.read_bytes() == (game/'gpu'/src.name).read_bytes(), 'Game differs at '+src.name)
    print('Game GPU assets, placement code and gameplay packs match this checkout')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='action', required=True)
    inspect = sub.add_parser('verify', help='Check a checkout and optionally its exported game')
    inspect.add_argument('--game', type=Path, help='Game folder containing gpu/, data/ and packs.js')
    inspect.add_argument('--tracked', action='store_true',
                         help='Require the master art and game assets to match the Git index')
    sub.add_parser('record', help='Record a reviewed change in asset-lock.json')
    stage = sub.add_parser('stage', help='Extract a new set from a reviewed build into an empty directory')
    stage.add_argument('game', type=Path)
    stage.add_argument('output', type=Path)
    args = parser.parse_args()
    if args.action == 'stage':
        stage_game(args.game, args.output)
    else:
        lock = HERE/'asset-lock.json'
        live = revision()
        if args.action == 'record':
            write_json(lock, live)
        else:
            saved = json.loads(lock.read_bytes())
            check(live == saved, 'Checkout differs from asset-lock.json. Review the bundle and runtime revisions.')
            if args.tracked:
                verify_tracked()
            if args.game is not None:
                compare_game(args.game)
        print('World', live['world'])
        print('Full asset set', live['combined'])
