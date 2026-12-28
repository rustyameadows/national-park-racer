"""Audit the registered public inputs and remeasure the Grand Staircase offline."""
from pathlib import Path
from tempfile import TemporaryDirectory
from urllib.parse import urlsplit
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
    ids={k['id'] for k in read('data/features.geojson')['features']}
    assert len(ids)==240 and ids=={i for v in read('data/vectors.json').values() for i in v['selection']}
    lines=read('data/assembly.json')
    assert len(lines)==39
    for k,v in lines.items():
        assert all(abs(i) in ids for i in v['ids']) and v['simple'],k
        assert max(v['gap_m'] or [0])<(.23 if k in ('fold','post') else .01),k
    assert all(lines[k]['ring'] for k in ('inspireLot','sunsetLot','fairyLot','navajo','peek','postLot'))
    water=read('data/water.json')
    check('data',water)
    assert len(water['stats'])==4 and len(water['falls'])==2
    assert len(read('data/flowlines.geojson')['features'])==30
    reg=read('data/sections.json')
    check('data',reg)
    assert sum(r['stations'] for r in reg['paths'].values())==58396
    assert all(not v['demVoids'] and not v['noAerial'] for v in reg['paths'].values())
    elev=read('data/elevation.json')
    areas=read('terrain/grids.json')['areas']
    assert sum(d['corridor']['shape'][0] for d in areas.values())==7218
    for k,area in areas.items():
        for layer,r in area.items():
            check('terrain',r)
            assert set(r['source'])<=set(elev)
    aerial=read('imagery/register.json')
    assert len(aerial['sheets'])==38
    for k,v in aerial['sheets'].items():
        check('imagery',v)
        assert v['valid']==sum(p['selected'] for p in v['windows'])
        assert all(r['item'] in aerial['items'] for r in v['windows'])
        assert v['crs']=='EPSG:26912'
    maps=read('maps/layers.json')
    assert set(maps)=={k+suffix for k in areas for suffix in ['-relief','-wide']}|{'bry-rim','ctr-approach','ctr-byway','ctr-canyon','ctr-bend','bry-circuit','ctr-circuit'}
    for key in ['bry-circuit','ctr-circuit']:
        layer=maps[key]
        assert layer['pitch']==2 and layer['regional_posts']<.12*layer['shape'][0]*layer['shape'][1]
    # The relief crop includes every timed sample, even where the
    # older lap diverges from the current trail on the south bend.
    l,b,r,t=maps['bry-circuit']['bounds']
    for _,x,y,*_ in read('profiles/options.json')['AMPH'][0]['profile']:
        assert l<x<r and b<y<t
    for k,layer in maps.items():
        assert sha(ROOT/'maps'/layer['file'])==layer['sha256']
        assert all((ROOT/p).is_file() for p in layer['sources'])
        l,b,r,t=layer['bounds']
        assert layer['shape']==[(t-b)/layer['pitch'],(r-l)/layer['pitch']]
    photos=read('data/photos.json')['photos']
    credit=(ROOT/'plates/README.md').read_text()
    for name,v in photos.items():
        assert sha(ROOT/'plates'/(name+'.webp'))==v['webp_sha256']
        assert all(v[s] and v[s] in credit for s in ('page','work','credit','licence','terms'))
    assert len(photos)==32
    orbit=read('imagery/orbits.json')
    assert len(orbit['fields'])==2 and len(orbit['inputs'])==4
    for k,r in orbit['fields'].items():
        check('imagery',r)
        assert sum(orbit['inputs'][s]['used'] for s in r['order'])==r['valid']
        assert r['valid']/(r['valid']+r['masked'])>.975
    laser=read('data/laser.json')
    assert len(laser['register'])==37 and laser['points']==sum(v['points'] for v in laser['register'].values())
    for k,r in laser['register'].items():
        check('terrain/returns',dict(bytes=r['size'],file=r['result'],sha256=r['exportSha']))
    fit=read('data/fit.json')
    check('data',fit)
    assert sum(k['holdouts'] for k in fit['statistics'].values())==11678
    options=read('profiles/options.json')
    eyes=read('profiles/sightlines.json')
    assert list(options)==list(eyes)==['AMPH','HOGB','LCYN','BURR']
    assert sum(map(len,options.values()))==13
    for traces,stem in zip(options.values(),spec['aliases']):
        assert (ROOT/'maps'/(stem+'.webp')).stat().st_size>100000
        records=read('maps/'+stem+'.geojson')['features']
        assert sum(v['properties']['role']=='design' for v in records)==1
        assert len(traces)>=3 and min(v['length'] for v in traces)>1000
        for v in traces:
            assert v['simple']
            assert {abs(i) for i in v['ids']}<=ids
    for code,views in eyes.items():
        for v in views:
            assert v['chase']['margin']>0,v['name']
            assert v['photo'] is None or photos[v['photo']]['code']==code
    assert len(read('maps/network.geojson')['features'])==50
    reveal=read('profiles/reveal.json')
    assert sum(map(len,eyes.values()))==29
    assert reveal['fold']['clear']==len(reveal['fold']['rows'])>=1000
    assert len(reveal['ridges'])>=2
    paths=set()
    for group,key,r in sources():
        u=urlsplit(r['url'])
        assert u.scheme=='https' and u.hostname in HOSTS and r['bytes']>0 and len(r['sha256'])==64,(group,key)
        assert Path(r['file']).name==r['file'] and r['file'] not in paths
        paths.add(r['file'])
    print('PASS •',len(paths),'source files • 50 lines • 58,396 sections • 38 aerial sheets • 32 photos')

def replay():
    import numpy as np
    from paths import routes,ZONE
    from heights import sample,fine
    from transects import tables
    from water import channels
    length=read('data/assembly.json')
    count=0
    for k,g in routes().items():
        assert g.is_simple,k
        if k in length and k not in ('burr','notom','wolverine'):assert abs(g.length-length[k]['metres'])<.001,k
        s,x,_=sample(g,.5)
        assert np.isfinite(fine(ZONE[k],x)).all(),k
        count+=len(s)
    for key,data in channels().items():
        assert np.isfinite(data).all() and np.diff(data[:,3]).max()<=.001,key
    for key,s,_,_,h,rgb,sources in tables():
        assert len(s)==len(h)==len(rgb)==len(sources)
        assert np.isfinite(h).all() and (sources>0).all(),key
    from alignment import fitted,TIES
    from controls import TIES as local
    import shapely as sh
    from levels import wheels
    from plan import survey,choices
    from checkpoints import measure
    assert measure()==read('data/checks.json'),'Independent line or deck changed'
    import assess,sightlines
    for k,g in fitted().items():
        assert g.is_simple,(k,g.length)
        s,p,_=sample(g,1.)
        assert np.isfinite(fine(ZONE[k],p)).all(),k
        for j,base in zip([0,-1],{**TIES,**local}.get(k,())):
            if base:assert survey()[base].distance(sh.Point(g.coords[j]))<.002,(k,base,j)
    for code,group in choices().items():
        for _,name,a,b in group:
            d,h=wheels(name)
            assert np.all(np.diff(d)>0) and np.isfinite(h).all() and max(a,b)<=d[-1]+.02
    with TemporaryDirectory() as temp:
        import contextlib,io
        out=Path(temp)
        with contextlib.redirect_stdout(io.StringIO()):
            sightlines.build(out)
            assess.build(out)
        for name in ['profiles/reveal.json','profiles/sightlines.json','profiles/options.json',
                     'maps/network.geojson',*['maps/'+k+'.geojson' for k in read('study.json')['aliases']]]:
            assert json.loads((out/name).read_bytes())==read(name),name
    print('PASS •',count,'terrain locations along the 37 source paths with every road cross section')

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--replay',action='store_true',help='Use the scientific packages in requirements.txt')
    a=cli.parse_args()
    verify()
    if a.replay:replay()
