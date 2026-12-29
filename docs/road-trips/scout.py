#!/usr/bin/env python3
"""Look up an assignment, playable content and research before starting a study."""
import argparse
import json
import re
import sys
import unicodedata
from pathlib import Path

import board

ROOT = board.ROOT
REPO = ROOT.parents[1]
ARCHIVE = REPO / 'geography/fieldwork'


def norm(name):
    text = unicodedata.normalize('NFKD', name.lower()).encode('ascii', 'ignore').decode()
    return ' '.join(re.findall('[a-z0-9]+', text.replace("'", "")))


def query_slug(text):
    return norm(text).replace(' ', '-')


def read(file):
    return json.loads(file.read_text(encoding='utf8'))


def study_codes(source, catalog, parks):
    """Read the launch keys in RoadStudy.allCases order, as the game and Game Guide do."""
    body = re.search(r'enum\s+RoadStudy\b[^{]*\{(.*?)\bvar\s+index\s*:', source, re.S)
    board.check(body, "Check the RoadStudy case list in RoadSurvey.swift")
    table = re.search(r'\bvar\s+code\s*:\s*String\s*\{\s*\[([^]]+)\]\s*\[\s*index\s*\]', source[body.end():])
    board.check(table, "Check the RoadStudy code table in RoadSurvey.swift")
    ids = re.findall(r'\b\w+\s*=\s*"([a-z0-9-]+)"', body[1])
    codes = json.loads('[' + table[1].rstrip().rstrip(',') + ']')
    board.check(all(isinstance(c, str) and re.fullmatch('[A-Z0-9]{4}', c) for c in codes),
                'Expected four-character RoadStudy codes')
    board.check(ids and len(ids) == len(set(ids)) == len(codes) == len(set(codes)),
                "Expected one distinct RoadStudy code per stop")
    stops = {s['id']: s for trip in catalog['trips'] for s in trip['stops']}
    for slug, code in zip(ids, codes):
        stop = stops.get(slug)
        board.check(stop and stop.get('explore', code) == code, f"Check RoadStudy order at {slug} ({code})")
        # Bryce, Redwood, the Smokies and Sunset Crater use separate race and Explore codes. The archive is keyed by race.
        park = parks.get(stop.get('race', code))
        board.check(park and park['race'] and park['explore'], f"Check RoadStudy and archive for {code}")
    return dict(zip(ids, codes))


def lookup(place):
    query = norm(place)
    board.check(query, "Enter a name, park code or catalog ID.")
    catalog = read(ROOT / 'catalog.json')
    index = read(ARCHIVE / 'index/catalog.json')
    claim = board.records(ROOT, board.tasks(ROOT))
    # Preserve explicit catalog launches. The Mojave stops use the game fallback.
    source = (REPO / 'apple/Platform/RoadSurvey.swift').read_text(encoding='utf8')
    override = study_codes(source, catalog, index['parks'])
    matches = []
    def hit(*labels):
        return any(label and ' '+query+' ' in ' '+norm(label)+' ' for label in labels)

    # Search the canonical catalog first. Aliases can identify a parent
    # park, but should never change the scope of a specific stop request.
    exact_trips = {t['id'] for t in catalog['trips']
                   if query in (norm(t['id']), norm(t['name']))}
    parent_codes = {k for k, park in index['parks'].items()
                    if hit(k, park['name'], park['race'], park['explore'], *park['aliases'])}
    exact = {k for k in index['parks'] if query==norm(k)}
    if exact:
        parent_codes = exact
    topics = {} if exact else {k: v for k, v in index['topics'].items() if hit(k, v['name'], *v['aliases'])}
    parent_codes.update(topic.get('park', 'JOTR') for topic in topics.values())
    units, aliases = {}, {}
    for file in sorted(ARCHIVE.glob('*/study.json')):
        if not (file.parent / 'README.md').is_file():
            continue
        study = read(file)
        if 'trip' in study and any(query == norm(a) for a in study.get('tripAliases', [])):
            exact_trips.add(study['trip'])
        for key, names in study.get('aliases', {}).items():
            aliases.setdefault(key, []).extend(names)
        for unit in study.get('units', []):
            for key in unit['stops']:
                units[key] = dict(unit=unit['name'], code=unit['code'],
                                  study=str((file.parent / 'README.md').relative_to(REPO)))
    def row(kind, item, lane, **detail):
        slug = item['id']
        task = f'{kind}.{slug}.{lane}'
        state = claim.get(task, {'status':'open'})
        folder = Path(slug) if kind == 'stop' else Path(kind) / slug
        path = ROOT / 'research' / folder / 'brief.md'
        rec = dict(task=task, name=item['name'], assignment=state['status'],
                   brief=str(Path('docs/road-trips') / path.relative_to(ROOT)), saved=path.is_file(), **detail)
        if state.get('owner'):
            rec['owner'] = state['owner']
        for key in ('focus','race','explore'):
            if key in item:
                rec[key] = item[key]
        if kind == 'stop':
            if slug in override:
                rec.setdefault('race', override[slug])
                rec.setdefault('explore', override[slug])
            rec.update(units.get(slug, {}))
        matches.append(rec)
    for trip in catalog['trips']:
        whole = trip['id'] in exact_trips if exact_trips else hit(trip['id'], trip['name'])
        if whole:
            row('trip', trip, 'continuity')
        for i, stop in enumerate(trip['stops'], 1):
            u = units.get(stop['id'], {})
            if whole or hit(stop['id'], stop['name'], stop.get('race'), stop.get('explore'),
                            override.get(stop['id']), u.get('unit'), u.get('code'),
                            *aliases.get(stop['id'], [])):
                row('stop', stop, 'research', order=i, trip=trip['id'])
    for item in catalog['areas']:
        if hit(item['id'],item['name'],item.get('explore')):
            row('area', item, 'survey')
    if parent_codes and not matches:
        for trip in catalog['trips']:
            for i, stop in enumerate(trip['stops'],1):
                if parent_codes.intersection([stop.get('race'), stop.get('explore'), override.get(stop['id'])]):
                    row('stop',stop,'research',order=i,trip=trip['id'])
        for item in catalog['areas']:
            if item.get('explore') in parent_codes:
                row('area',item,'survey')
    for lead in read(ROOT / 'leads.json'):
        if hit(lead['id'], lead['name'], lead['focus']):
            row('lead', lead, 'research')
    related = {r[k] for r in matches for k in ('race','explore') if r.get(k)}
    evidence = []
    for code, park in index['parks'].items():
        if code in related or code in parent_codes:
            evidence.append(dict(code=code, name=park['name'], race=park['race'],
                                 explore=park['explore'], detail=park['detail'], evidence=park['evidence']))
    for key, topic in topics.items():
        evidence.append(dict(name=topic['name'], lookup=key))
    assigned = {r['brief'] for r in matches}
    for brief in sorted((ROOT / 'research/lead').glob('*/brief.md')):
        path = str(Path('docs/road-trips') / brief.relative_to(ROOT))
        title = brief.read_text(encoding='utf8').split('\n')[0].lstrip('# ')
        if path not in assigned and hit(brief.parent.name, title):
            evidence.append(dict(name=title, detail=path))
    return dict(place=place, tasks=matches, archive=evidence)


def start(rec, owner, root=ROOT):
    board.check(rec.get('owner') == owner and rec['assignment']=='claimed',
                'Check the board and claim your task before starting a new brief.')
    path = root / Path(rec['brief']).relative_to('docs/road-trips')
    template = (root / 'brief-template.md').read_text(encoding='utf8')
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open('x', encoding='utf8') as file:
        file.write('# '+rec['name']+'\n\n')
        file.write('Assignment `'+rec['task']+'` · '+owner+'\n\n')
        file.write(template.split('\n',1)[1])
    return rec['brief']


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('place')
    group = parser.add_mutually_exclusive_group()
    group.add_argument('--json', action='store_true')
    group.add_argument('--start', metavar='TASK', help="open a new brief for one claimed ID")
    parser.add_argument('--owner')
    args = parser.parse_args()
    result = lookup(args.place)
    if args.json:
        print(json.dumps(result, ensure_ascii=False, indent=2))
        return
    if args.start:
        rec = next((r for r in result['tasks'] if r['task']==args.start),None)
        board.check(rec and args.owner,'Specify a matching task ID and --owner.')
        print(start(rec,args.owner))
        return
    print('Start here · docs/road-trips/field-guide.md')
    stops = [r for r in result['tasks'] if 'order' in r]
    known = {r['unit'] for r in stops if 'unit' in r}
    if len(stops)>1 and len(known) and all('unit' in r for r in stops):
        print(f"{len(known)} park unit(s) · {len(stops)} local stops · travel between stops is untimed")
    for r in result['tasks']:
        print(r['task'], '·', r['name'], '·', r['assignment'],r.get('owner',''))
        if 'order' in r:
            print('  ',r['trip'],r['order'],'·',r.get('unit','Confirm park unit'),
                  '· Race',r.get('race','—'),'· Explore',r.get('explore','—'))
        if r.get('focus'):
            print('  ',r['focus'])
        if 'study' in r:
            print('  ',r['study'])
        print('  ', 'Read' if r['saved'] else 'Brief path',r['brief'])
    for r in result['archive']:
        print('Existing ·',r['name'],'·',r.get('detail') or 'python3 -B geography/fieldwork/index/lookup.py '+r['lookup'])
    if not result['tasks']:
        if result['archive']:
            print('Use existing research. No separate board task found.')
        else:
            print('Check alternate names and agency records. If new, start '
                  'docs/road-trips/research/lead/'+query_slug(args.place)+'/brief.md')
    print('Read-only lookup. A match in a lead is context only. Check the actual game before claiming coverage.')


if __name__ == '__main__':
    try:
        main()
    except (OSError, KeyError, ValueError, TypeError) as exc:
        sys.exit(f'scout: {exc}')
