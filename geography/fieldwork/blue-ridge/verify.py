#!/usr/bin/env python3
"""Offline integrity checks for the Blue Ridge Run study. Standard-library Python 3.9+."""
import csv
import gzip
from io import StringIO
from hashlib import sha256
import json
import math
from pathlib import Path
import re
from struct import iter_unpack, pack
from urllib.parse import unquote

from restore import HERE, REGISTRY, REPO, check


def read(path):
    return json.loads((HERE / path).read_text(encoding="utf-8"))


def rows(path):
    with (HERE / path).open(encoding="utf-8", newline="") as file:
        return list(csv.DictReader(file))


def verify_asset(path, digest, size=None):
    p = HERE / path
    check(size is None or p.stat().st_size==size, f"Unexpected size for {p}")
    check(sha256(p.read_bytes()).hexdigest()==digest, f"Changed {p}")


def check_sources():
    study = read("study.json")
    trips = read(REPO / "docs/road-trips/catalog.json")['trips']
    trip = next(t for t in trips if t['id']==study['trip'])
    stops = [s['id'] for s in trip['stops']]
    check(stops==[s for u in study['units'] for s in u['stops']], "Reconcile the trip and unit lists")
    courses=[(s.get('race'),s.get('explore')) for s in trip['stops']]
    check(courses==[('SHEN','SHEN'),('ABBT','ABBT'),('LINN','LINN'),('GRSM','SMKY')],"Course status changed")
    grotto=read('smokies/grotto.json')
    tile=REGISTRY['near']['tiles'][grotto['id']]
    check((tile['url'],tile['id'])==(grotto['url'],grotto['usgs']),"Grotto tile identity")
    x,y,X,Y=grotto['bounds']
    check(grotto['step_m']==1 and grotto['shape']==[Y-y,X-x]==[1450,1600] and
          grotto['crs']=='EPSG:26917' and all(re.fullmatch('[0-9a-f]{64}',grotto[k+'_sha256'])
            for k in ('tile','samples','tif')),"Grotto grid")
    verify_asset('terrain/grotto.tif',grotto['tif_sha256'])
    for filename in study["registers"]:
        check((HERE/filename).is_file(), filename)
    ids = {}
    queries = read('data/queries.json')
    for file in ('lines','approaches'):
        for f in read('data/'+file+'.geojson')['features']:
            fid, props = f['id'], f['properties']
            code, oid = map(int,fid.split('/'))
            src = props['query']
            check(src.endswith('tnm'+str(code)) and src in queries and props['objectid']==oid, fid)
            check(fid not in ids, "Duplicate feature "+fid)
            ids[fid] = f
    order = read("data/assembly.json")
    selected = [part['id'] for chain in order.values() for part in chain]
    check(len(selected)==len(set(selected))==188 and len(ids)==227, "Recheck the source inventory")
    gaps = {g['after']:g for g in read("profiles/results.json")['joins']}
    for axis, chain in order.items():
        last, end, previous = None,0.,None
        for part in chain:
            feature = ids[part['id']]
            coords = feature['geometry']['coordinates']
            if part['reverse']:
                coords = coords[::-1]
            if last and last!=coords[0]:
                gap = gaps.pop(previous)
                check(axis=='RFM' and gap['before']==part['id'], "Unexpected gap")
                end += gap['length_m']
            check(abs(part['from']-end)<.0003 and part['to']>part['from'], axis)
            end,last,previous = part['to'],coords[-1],part['id']
    check(not gaps and order['LAK'][-1]['id']=='37/2668277', "Check loop and backwards joins")
    for r in rows("parkway/access.csv"):
        props = ids[r['query'][-2:]+'/'+r['objectid']]['properties']
        source = props.get('permanent_identifier') or props['permanentidentifier']
        check(source.lower().strip('{}')==r['permanent_id'].lower().strip('{}'),r['objectid'])
    for name, spec in REGISTRY['near']['tiles'].items():
        for lo,hi,digest in spec['ranges']:
            check(0<=lo<=hi<spec['file_bytes'] and re.fullmatch('[0-9a-f]{64}',digest),name)
    for k, spec in REGISTRY['aerial'].items():
        verify_asset('orthos/'+k+'.jpg',spec['sha256'],spec['bytes'])
        records = read("data/footprints.json")[spec['catalog']]['tiles']
        dates = sorted({records[i]['acquired'] for i in spec['candidates']})
        check(dates and spec['date_candidates']==dates,k)
        w,h = map(int,spec['size'].split(','))
        x,y,X,Y = spec['bounds']
        check(w*spec['step']==X-x and h*spec['step']==Y-y,k)
    for k, spec in read("terrain/grids.json")['grids'].items():
        for ext in ('webp','tif'):
            verify_asset('terrain/'+k+'.'+ext,spec[ext+'_sha256'])
    for k,spec in read("data/photos.json")['photos'].items():
        check(spec['rights'] and spec['credit'] and spec['page'].startswith("https://"),k)
        verify_asset("plates/"+k+".webp",spec['webp_sha256'],spec['webp_bytes'])
    for doc in HERE.rglob("*.md"):
        for name in re.findall(r'\]\(([^ )]+)\)',doc.read_text()):
            if not name.startswith(('http:', 'https:', '#', 'mailto:')):
                p = (doc.parent / unquote(name.split('#')[0])).resolve()
                check(REPO in p.parents and p.exists(), f"{doc} points to {name}")
    return stops


def shipped():
    chart = rows(REPO/'geography/tour/charts/GRSM-line.csv')
    game = list(iter_unpack('<7f',(REPO/'atlas/GRSM/line.dat').read_bytes()))
    scale = read(REPO/'web/gpu/bundles/GRSM.json')['scale']
    check(len(game)==len(chart)==4633 and scale==1.65,'GRSM input changed')
    for row,packed in zip(chart,game):
        en = list(row.values())
        xyz = (packed[0]/scale+269920,3952080-packed[2]/scale,packed[1]/scale+459)
        check(all(abs(a-float(b))<.0001 for a,b in zip(xyz,en[1:4])),'GRSM chart mismatch')
    return game[0][6]/scale


def inside(box,x,y):
    return box[0]<=x<=box[2] and box[1]<=y<=box[3]

def deck():
    table = read('deck/results.json')
    counts = [s['points'] for _,s in sorted(REGISTRY['cloud'].items())]
    raw = StringIO(gzip.decompress((HERE/'deck/returns.csv.gz').read_bytes()).decode())
    points = csv.reader(raw)
    check(next(points)==['tile','ordinal','X','Y','Z'],'Check retained point fields')
    h = sha256()
    previous = (-1,-1)
    for i, row in enumerate(points,1):
        tile, ordinal, x, y, z = map(int,row)
        check(0<=tile<len(counts) and 0<=ordinal<counts[tile] and (tile,ordinal)>previous,'Point order')
        previous = (tile,ordinal)
        h.update(pack('<5q',tile,ordinal,x,y,z))
    check(i==table['returns'] and h.hexdigest()==table['raw_sha256'],'Changed bridge returns')
    sections = rows('deck/sections.csv')
    check([int(r['axis_m']) for r in sections]==list(range(12125,12521,5)),'Check bridge support')
    check(sum(int(r['held']) for r in sections)==table['held'],'Review withheld observations')
    for r in sections:
        check(abs(float(r['above_ground_m'])-float(r['H_fit_m'])+float(r['ground_m']))<.001,'Ground delta')
        check(float(r['held_p95_m'])<.05 and float(r['held_max_m'])<.1,'Review fitted deck')
    bank = [float(r['bank_pct']) for r in sections]
    check(sum(l*r<0 for l,r in zip(bank,bank[1:]))==2,'Recheck bank changes')


def check_visits(study):
    pins = {p['id']:p['properties'] for p in read('maps/explore.geojson')['features']}
    chart = [item for group in study['visits'].values() for item in group]
    check(set(study['visits'])==set(study['stops']), 'Explore stop order')
    check(len(pins)==len(chart)==20 and {r[0] for r in chart}==set(pins),'Explore references')
    for key, label, photo, width, note in chart:
        pin = pins[key]
        box = REGISTRY['aerial'][photo]['bounds']
        check(inside(box,pin['E_m'],pin['N_m']) and width<=box[2]-box[0] and
              width*.68<=box[3]-box[1], 'Explore crop '+key)
        check(label and note and (HERE/pin['source'].split()[0]).is_file(),key)
        angle = pin['grid_bearing_trial_deg']
        check(angle is None or 0<=angle<360,key+' orientation')

    # Independent check of directed joins and lengths from the original vertices.
    cove = read('cove/assembly.json')
    raw = read('smokies/observations.json')
    first = end = None
    length = 0.
    spans = cove['segments']
    check(len(spans)==len({r['id'] for r in spans})==51,'Cove segment count')
    check([s['id'] for s in spans if s['entrance_link']]==['RD675','RD112','RD97','RD87'],'Return path')
    for i,span in enumerate(spans):
        key = span['id']
        coords = raw[key]['en']
        if span['reversed_from_record']:
            coords = coords[::-1]
        check(span['entrance_link']==(i>=47),key+' link flag')
        check(end is None or end==coords[0],key+' road join')
        check(abs(span['start_m']-length)<.00001,key)
        if first is None:
            first = coords[0]
        end = coords[-1]
        length += sum(math.dist(x,y) for x,y in zip(coords,coords[1:]))
        check(abs(span['end_m']-length)<.00001,key)
        if i==46:
            check(abs(length-cove['named_m'])<.00001 and 326<math.dist(first,end)<328,'Cove gap')
    check(first==end and abs(length-cove['total_m'])<.00001,'Cove closure')
    trace = rows('cove/ground.csv')
    check(len(trace)==cove['coverage']['sections'] and cove['coverage']['checked']==math.ceil(length)+1,
          'Cove sample count')
    check(abs(float(trace[-1]['axis_m'])-length)<.001,'Cove sampling limit')
    check(all(trace[0][field]==trace[-1][field] for field in ['E_m','N_m','H_ground']),'Cove profile closure')
    last = -1.
    for r in trace:
        s = float(r['axis_m'])
        check(0<s-last<=5.001 and inside(REGISTRY['aerial']['cove']['bounds'],float(r['E_m']),float(r['N_m'])),
              'Cove profile spacing and aerial')
        check(all(0<float(v)<3000 for k,v in r.items() if k.startswith('H_')),'Cove cross section')
        last = s
    pos = [float(r['axis_m']) for r in trace if r['control']]
    views = rows('cove/skyline.csv')
    check(len(views)==len(pos)*2*360==5760,'Cove sweep coverage')
    for i,v in enumerate(views):
        check(float(v['axis_m'])==pos[i//720] and float(v['eye_m'])==[1.2,3.5][(i//360)%2]
              and int(v['grid_deg'])==i%360,'Cove sweep direction')
        check(2<=int(v['near_m'])<=500 and 510<=int(v['middle_m'])<=1995
              and 2010<=int(v['far_m'])<=12000,'Cove sweep ranges')
        delta = float(v['far_deg'])-max(float(v['near_deg']),float(v['middle_deg']))
        check(abs(delta-float(v['margin_deg']))<.0002,'Cove skyline margin')
    print(f"{len(pins)} Explore references · {len(trace):,} Cades Cove ground sections · {len(views):,} sightlines")


def main():
    stops = check_sources()
    deck()
    options = read('options.json')
    study = read('fieldbook.json')
    check_visits(study)
    results = read('profiles/results.json')['routes']
    check(stops==list(study['stops']) and set(results)==set(options)==set(study['lines']),"Stop inventory")
    check([i for s in stops for i in study['stops'][s]['pair']]==list(options),"Route order")
    check(abs(shipped()-results['fighting']['length_m'])<.001,"Timed distance")
    total = 0
    for key,opt in options.items():
        rows5 = rows('profiles/'+key+'.csv')
        src = study['lines'][key]
        geo = read('maps/'+opt['stop']+'.geojson')['features']
        check(any(r["id"]==key for r in geo),key)
        pts = [r['properties'] for r in geo if r['properties'].get('line')==key]
        check([r['title'] for r in pts]==[r['title'] for r in src['moments']],key+' markers')
        box = REGISTRY['aerial'][src['aerial']]['bounds']
        grid = read("terrain/grids.json")['grids'][src['terrain']]['bounds']
        length = results[key]['length_m']
        end = opt['end']
        check(float(rows5[0]['local_m'])==0 and abs(float(rows5[-1]['local_m'])-length)<.001,key)
        check(len(rows5)==results[key]['count'], key)
        if end is None:
            check(all(rows5[0][v]==rows5[-1][v] for v in ['E','N','H_ground','H_separate']),key+' closure')
        else:
            check(abs(length+opt['start']-end)<.001,key)
        pos,stations = -1,{}
        for r in rows5:
            d,s = float(r['local_m']),float(r['axis_m'])
            x,y = float(r['E']),float(r['N'])
            check(0<d-pos<=5.001 and inside(box,x,y) and inside(grid,x,y),f"{key} {d} range")
            offset = abs(s-(d+opt['start']))
            check(offset<.002 or (end is None and abs(offset-length)<.002),f"{key} {s} station")
            check(all(0<float(r[col])<3000 for col in ('H_ground','H_L2','H_L4','H_L8','H_R2','H_R4','H_R8')),key)
            check(0<=float(r['heading_deg'])<=360 and math.isfinite(float(r['ground_grade_pct'])),key)
            special = r['special']
            separate = bool(r['H_separate'])
            check(separate==(key=='fighting' or (key=='tunnel' and 9084<=s<=9278)), f"{key} {d} height")
            for lo,hi,label in opt['structures']:
                if lo<=s<=hi:
                    check(special==('portal chord estimate' if label=='tunnel' else label),f"{key} {s} label")
            pos,stations[s] = d,(x,y)
        for m in src['moments']:
            check(m['at'] in stations and (HERE/m['source'].split()[0]).is_file(),str(m))
            if 'detail' in m:
                crop = REGISTRY['aerial'][m['detail']]['bounds']
                check(inside(crop,*stations[m['at']]), f"{key} · {m['title']} outside detail photo")
        check(set(opt['anchors'])<=set(stations),key+' anchors')
        total += len(rows5)
    print(f"{len(stops)} local races · {len(options)} options · {total:,} ground sections · {len(REGISTRY['aerial'])} air photos")
    print("Original lines, charts, markers, imagery, ground grids and structures agree.")


if __name__=='__main__':
    main()
