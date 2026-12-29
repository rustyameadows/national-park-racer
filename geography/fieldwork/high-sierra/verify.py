"""Check the High Sierra study, including original IDs and geometry replays."""
from pathlib import Path
from tempfile import TemporaryDirectory
from urllib.parse import urlsplit
from collections import Counter
import argparse
import json
from restore import ROOT, HOSTS, read, sha, sources

def verify():
    def check(folder,r):
        p=ROOT/folder/r['file']
        assert p.is_file() and p.stat().st_size==r['bytes'] and sha(p)==r['sha256'],p
    spec=read('study.json')
    assert len(spec['units'])==3 and [s for u in spec['units'] for s in u['stops']]==list(spec['aliases'])
    for key,paths in spec['registers'].items():
        for path in paths:
            entry=read(key)
            for k in path.split('/') if path else []:entry=entry[k]
            assert entry,(key,path)
    files={}
    for group,key,r in sources():
        u=urlsplit(r['url'])
        assert u.scheme=='https' and u.hostname in HOSTS and r['bytes']>0 and len(r['sha256'])==64,(group,key)
        assert Path(r['file']).name==r['file'] and r['file'] not in files
        files[r['file']]=group
    sources_by_group=Counter(files.values())
    ids={r['id']:r['properties'] for r in read('data/features.geojson')['features']}
    vectors=read('data/vectors.json')
    assert len(ids)==249
    for i,row in ids.items():
        assert row['objectid']==i and i in vectors[row['source']]['ids']
    for row in read('data/context.geojson')['features']:
        p=row['properties']
        assert p['OBJECTID'] in vectors[p['source']]['ids']
    lines=read('data/assembly.json')
    assert len(lines)==67 and set(ids)=={abs(i) for row in lines.values() for i in row['ids']}
    assert all(v['simple'] for v in lines.values())
    assert len(read('data/context.geojson')['features'])==1226
    for k,v in lines.items():
        assert max(v['gap_m'] or [0])<.25,k
        assert {ids[abs(i)]['source'] for i in v['ids']}==set(v['source']),k
    for area in ['seq','kin','val','tio']:
        for k,r in read('terrain/'+area+'.json').items():
            check('terrain',r)
            assert r['source'] and set(r['source'])<=read('data/elevation.json').keys()
    for item in read('maps/layers.json').values():
        assert sha(ROOT/'maps'/item['file'])==item['sha256'],item['file']
    laser=read('data/laser.json')
    groves=read('data/groves.json')['areas']
    assert laser['register'].keys()==laser['surveys'].keys()==groves.keys()
    assert set(groves)=={'LA4246','LA4146','LA4147','LA4148','LA4349'}
    for key,item in laser['surveys'].items():
        check('terrain',item)
        assert groves[key]['origin']==item['origin']
        assert len(groves[key]['stems'])>100
        for x,y,r,h,*_ in groves[key]['stems']:
            assert -4<x<1004 and -4<y<1004 and 0<r<8 and 0<h<110
    timber=read('data/timber.json')
    giant,tunnel=timber['sherman'],timber['tunnel']
    assert abs(giant['observedTop']-giant['published']['height'])<1
    assert len(giant['sections'])>8 and len(giant['crown'])>8
    assert len(tunnel['sections'])>8 and tunnel['width']==5.1816 and tunnel['clearance']==2.4384
    assert abs(tunnel['fromStart']-6766.76)<.1
    falls=read('data/roaring.json')
    water=falls['path']
    assert all(a[0]<b[0] and a[4]>=b[4] and a[5]>0 for a,b in zip(water,water[1:]))
    assert 12<falls['poolDifference']<14 and falls['toeIndex']>falls['lipIndex']
    fit=read('data/fit.json')
    sides=read('data/sides.json')
    for item in [fit,sides]:check('data',item)
    assert len(fit['roads'])==24 and fit['roads'].keys()==sides['axes'].keys()
    spans=read('data/spans.json')['spans']
    assert len(set(v['source'] for v in spans.values()))==len(spans)==10
    for k,s in spans.items():
        row=read('data/inventory-bridges.json')['rows'][s['source']]
        assert s['count']==row['SpanSets'][0]['BSP02'] and s['spanType']==row['SpanSets'][0]['BSP06']
        assert s['longest_m']>0 and abs(s['longest_m']-.3048*row['BG03'])<.001
        assert (s['longest_m']>s['length_m'])==s['spanLongerThanTotal']==(k=='yosemite'),k
        assert s['pinDistance']<3.2 and s['sheet'] in read('imagery/register.json')['sheets'],k
        assert abs(s['bounds'][1]-s['bounds'][0]-s['length_m'])<.01,k
    paths=read('data/walkways.json')['walks']
    assert set(paths)=={'parsons','talus','zumwalt'}
    for name,d in paths.items():
        assert d['depths'][0]>.2 and d['length_m']>24 and d['width_m']>1.8,name
        assert len(d['bankAt'])==len(d['ground'])
    channels=read('data/channels.json')
    assert len(channels['reaches'])==16 and len(channels['lakes'])==10
    assert sum(len(d['points']) for d in channels['reaches'].values())==39367
    crossed={}
    allids={f['id'] for f in read('data/context.geojson')['features']}
    for key,d in channels['reaches'].items():
        assert set(d['ids']+d['banks'])<=allids,key
        assert d['zone'] in ('seq','kin','tio')
        rows=d['points']
        assert all(a[0]<b[0] and a[3]>=b[3] and a[4]>0 for a,b in zip(rows,rows[1:])),key
        for name,r in d['bridges'].items():
            assert name in spans and r['headroom']>2.4 and r['offset']<6 and name not in crossed,name
            crossed[name]=key
    assert len(crossed)==7
    for d in channels['lakes']:
        assert d['id'] in allids and d['area']>0 and d['level']>2500
    photos=read('data/photos.json')['photos']
    credit=(ROOT/'plates/README.md').read_text()
    assert len(photos)==32 and all(photos[key]["code"]=="YOSE" for key in ("yf2","yf3","yf4"))
    for k,r in photos.items():
        assert sha(ROOT/'plates'/(k+'.webp'))==r['webp_sha256']
        assert all(r[s] and r[s] in credit for s in ('page','credit','licence','terms')),k
    reg=read('imagery/register.json')
    for k,r in reg['sheets'].items():
        check('imagery',r)
        height,width=r['shape']
        assert sum(t['selected'] for t in r['windows'])==r['valid']<=height*width
        assert all(t['item'] in reg['items'] for t in r['windows'])
    eyes=read('profiles/sightlines.json')
    options=read('profiles/options.json')
    assert list(options)==list(eyes)==['SEQU','KICA','YOSE','TIOG']
    for code,slug in zip(options,spec['aliases']):
        records=read('maps/'+slug+'.geojson')['features']
        types=Counter(s['properties']['role'] for s in records)
        assert types['design']==1 and types['alternative']==2 and types['inventory']==3
        assert types['camera']==len(eyes[code])
        assert (ROOT/'maps'/(slug+'.webp')).stat().st_size>100000
        assert len(options[code])==3
        for s in options[code]:
            assert s['simple'] and s['length']>500 and len(s['profile'])>25
        for s in eyes[code]:
            if s['photo']:assert s['photo'] in photos
    assert sum(map(len,eyes.values()))==27
    assert len(read('profiles/reveal.json')['sweeps'])==9
    rims=read('profiles/rims.json')['frames']
    assert sum(map(len,rims.values()))==13
    for code,rows in rims.items():
        for frame in rows:
            assert frame['name'] in [v['name'] for v in eyes[code]] and frame['gnis'] in allids
            for sample in [frame['low'],frame['chase']]:
                assert len(sample['sample'])==65
                assert 0<=sample['degreesAboveSkyline']<=sample['degreesInView']<=frame['field']
    assert len(read('maps/network.geojson')['features'])==67
    print('PASS •',len(files),'registered inputs',dict(sources_by_group),'• 249 segments, 67 lines, 12 options, 27 views')

def replay():
    from contextlib import redirect_stdout
    import io
    import numpy as np
    import shapely as sh
    from paths import routes,ZONE
    from heights import sample, fine, ground
    from transects import tables
    from alignment import fitted
    from plan import survey,choices
    from levels import wheels
    import assess,sightlines,channels,rims,falls,timber,groves,walkways
    length=read('data/assembly.json')
    count=0
    for k,g in routes().items():
        assert abs(g.length-length[k]['metres'])<.001,k
        s,x,_=sample(g,.5)
        assert np.isfinite(ground(ZONE[k],x)).all(),k
        count+=len(s)
    sections=0
    for key,s,_,_,h,rgb,src in tables():
        assert len(s)==len(h)==len(rgb)==len(src) and np.isfinite(h).all()
        assert np.count_nonzero(np.any(src>0,axis=1))==read('data/sides.json')['axes'][key]['observed']
        sections+=len(s)
    lines=fitted()
    for key,connections in read('data/fit.json')['ties'].items():
        for entry in connections:
            g=lines[key]
            base=lines[entry['base']]
            assert base.distance(sh.Point(g.coords[entry['end']]))<.01,(key,entry)
    for code,group in choices().items():
        for _,name,a,b in group:
            d,h=wheels(name)
            assert np.all(np.diff(d)>0) and np.isfinite(h).all() and d[-1]>=max(a,b)-.01,name
    with TemporaryDirectory() as folder:
        out=Path(folder)
        with redirect_stdout(io.StringIO()):
            sightlines.build(out)
            assess.build(out)
            assert json.loads(json.dumps(walkways.study()))==read('data/walkways.json')
            assert json.loads(json.dumps(falls.study()))==read('data/roaring.json')
            assert json.loads(json.dumps(timber.study()))==read('data/timber.json')
            for name,area in read('data/groves.json')['areas'].items():
                assert json.loads(json.dumps(groves.study(name)))==area,name
            # Turn projected control tuples into their JSON coordinate arrays.
            assert json.loads(json.dumps(channels.study()))==read('data/channels.json')
            assert rims.study(read('profiles/sightlines.json'))==read('profiles/rims.json')
        for name in ['profiles/reveal.json','profiles/sightlines.json','profiles/options.json',
                     'maps/network.geojson',*['maps/'+k+'.geojson' for k in read('study.json')['aliases']]]:
            assert json.loads((out/name).read_bytes())==read(name),name
    print('PASS •',count,'locations •',sections,'road sections • profiles, tree fits, channels, sightlines and maps replayed')

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--replay',action='store_true',help='Use the scientific packages in requirements.txt')
    a=cli.parse_args()
    verify()
    if a.replay:replay()
