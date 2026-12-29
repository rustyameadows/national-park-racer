"""Check the Pacific Passage study, including original IDs and geometry replays."""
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
    assert len(spec['units'])==4 and [s for u in spec['units'] for s in u['stops']]==list(spec['aliases'])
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
    assert len(ids)==157
    for i,row in ids.items():
        assert row['objectid']==i and i in vectors[row['source']]['ids']
    for row in read('data/context.geojson')['features']:
        p=row['properties']
        assert p['OBJECTID'] in vectors[p['source']]['ids']
    lines=read('data/assembly.json')
    assert len(lines)==61 and set(ids)=={abs(i) for row in lines.values() for i in row['ids']}
    assert lines['ferry']['area']=='sea' and lines['ferry']['metres']==9436.055
    assert lines['landing']['ring'] and not lines['cliffs']['simple']
    for k,v in lines.items():
        assert max(v['gap_m'] or [0])<1,k
        assert all(ids[abs(i)]['source']==v['source'] for i in v['ids'])
    for area in ['dia','pas','pra','hoh','sea']:
        for k,r in read('terrain/'+area+'.json').items():
            check('terrain',r)
            assert r['source'] and set(r['source'])<=read('data/elevation.json').keys()
    for name,folder,n in [('laser','returns',6),('legacy','legacy',4)]:
        r=read('data/'+name+'.json')
        assert len(r['register'])==len(r['surveys'])==n
        for item in r['surveys'].values():check('terrain/'+folder,item)
    fit=read('data/fit.json')
    sides=read('data/sides.json')
    for item in [fit,sides]:check('data',item)
    assert len(fit['roads'])==18 and fit['roads'].keys()==sides['axes'].keys()
    for key in ['cascade','strait','landing']:
        ctrl=read('data/controls.json')['checks'][key]
        assert ctrl['register'] in vectors and ctrl['objectIds']
    spans=read('data/spans.json')['spans']
    assert set(spans)=={'arm','canoe','pass','wall','horsetail'}
    for k,s in spans.items():
        assert s['verticalHoldout_m'][1]<.15,k
        if k!='wall':assert s['validationCount']>400 and s['residualUnder25cm']>.98
    photos=read('data/photos.json')['photos']
    credit=(ROOT/'plates/README.md').read_text()
    assert len(photos)==29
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
    assert list(options)==list(eyes)==['DIAB','DECP','EBEY','OLYM']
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
    assert sum(map(len,eyes.values()))==21
    assert len(read('profiles/reveal.json')['sweeps'])==7
    assert len(read('maps/network.geojson')['features'])==61
    print('PASS •',len(files),'registered inputs',dict(sources_by_group),'• 157 segments, 61 lines, 12 options, 21 views')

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
    import assess,sightlines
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
        for name in ['profiles/reveal.json','profiles/sightlines.json','profiles/options.json',
                     'maps/network.geojson',*['maps/'+k+'.geojson' for k in read('study.json')['aliases']]]:
            assert json.loads((out/name).read_bytes())==read(name),name
    print('PASS •',count,'locations •',sections,'road sections • every profile, sightline and map geometry replayed')

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--replay',action='store_true',help='Use the scientific packages in requirements.txt')
    a=cli.parse_args()
    verify()
    if a.replay:replay()
