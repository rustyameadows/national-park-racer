"""Audit the registered public inputs and remeasure the north-to-south trip offline."""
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
    assert len(spec['units'])==4 and [u['stops'][0] for u in spec['units']]==list(spec['aliases'])
    for key,paths in spec['registers'].items():
        for path in paths:
            entry=read(key)
            for k in path.split('/') if path else []:entry=entry[k]
            assert entry,(key,path)
    ids={k['id'] for k in read('data/features.geojson')['features']}
    assert len(ids)==216 and ids=={i for v in read('data/vectors.json').values() for i in v['selection']}
    lines=read('data/assembly.json')
    assert len(lines)==41
    for k,v in lines.items():
        assert all(abs(i) in ids for i in v['ids']) and v['simple'],k
        assert max(v['gap_m'] or [0])<(.56 if k=='lower' else .01),k
    assert all(lines[k]['ring'] for k in ('parking','grove','heeser','window','willow','keepers'))
    assert len(read('data/banks.json')['bridges'])==14
    assert len(read('data/channels.geojson')['features'])==373
    reg=read('data/sections.json')
    check('data',reg)
    assert sum(r['stations'] for r in reg['paths'].values())==26024
    assert all(not v['centreDEM'] and not v['centreAerial'] for v in reg['paths'].values())
    elev=read('data/elevation.json')
    areas=read('terrain/grids.json')['areas']
    assert sum(d['corridor']['shape'][0] for d in areas.values())==3182
    for k,area in areas.items():
        for layer,r in area.items():
            check('terrain',r)
            assert set(r['source'])<=set(elev)
    aerial=read('imagery/register.json')
    assert len(aerial['sheets'])==20
    for k,v in aerial['sheets'].items():
        check('imagery',v)
        assert v['valid']==sum(p['selected'] for p in v['windows'])
        assert all(r['item'] in aerial['items'] for r in v['windows'])
        assert (v['crs']=='EPSG:26911')==k.startswith('leo-')
    maps=read('maps/layers.json')
    assert set(maps)=={k+suffix for k in areas for suffix in ['-relief','-wide']}|{'sur-highway','red-circuit','men-circuit'}
    for key in ['red-circuit','men-circuit']:
        layer=maps[key]
        assert layer['pitch']==2 and layer['regional_posts']<.12*layer['shape'][0]*layer['shape'][1]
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
    assert len(photos)==27
    orbit=read('imagery/orbits.json')
    assert len(orbit['fields'])==4 and len(orbit['inputs'])==8
    for k,r in orbit['fields'].items():
        check('imagery',r)
        assert sum(orbit['inputs'][s]['used'] for s in r['order'])==r['valid']
        assert r['valid']/(r['valid']+r['masked'])>.975
    laser=read('data/laser.json')
    for k,r in laser['fields'].items():
        check('terrain',r)
        assert all(t in laser['register'] for t in r['tiles'])
    bridges=read('data/spans.json')
    check('data',bridges)
    assert len(bridges['spans'])==7
    for k,r in bridges['spans'].items():
        assert all(t in laser['register'] for t in r['tiles'])
        assert r['returns']>1300 and r['residualsMetres'][0]<.04
    fit=read('data/fit.json')
    check('data',fit)
    assert sum(k['holdouts'] for k in fit['statistics'].values())>5000
    options=read('profiles/options.json')
    eyes=read('profiles/sightlines.json')
    assert list(options)==list(eyes)==['BALD','MEND','PSUR','LEOC']
    assert sum(map(len,options.values()))==13
    for (_,traces),unit in zip(options.items(),spec['units']):
        stem=unit['stops'][0]
        assert (ROOT/'maps'/(stem+'.webp')).stat().st_size>100000
        records=read('maps/'+stem+'.geojson')['features']
        assert sum(v['properties']['role']=='design' for v in records)==1
        assert len(traces)>=3 and min(v['length'] for v in traces)>1000
        for v in traces:
            assert v['simple'] or (len(v['levels'])==2 and v['levels'][0]-v['levels'][1]>3.8)
            assert {abs(i) for i in v['ids']}<=ids
    for code,views in eyes.items():
        for v in views:
            assert v['photo'] is None or photos[v['photo']]['code']==code
    assert len(read('maps/network.geojson')['features'])==52
    assert len(read('profiles/reveal.json')['sweeps'])==4
    paths=set()
    for group,key,r in sources():
        u=urlsplit(r['url'])
        assert u.scheme=='https' and u.hostname in HOSTS and r['bytes']>0 and len(r['sha256'])==64,(group,key)
        assert Path(r['file']).name==r['file'] and r['file'] not in paths
        paths.add(r['file'])
    print('PASS •',len(paths),'source files • 41 lines • 26,024 sections • 20 aerial sheets • 27 photos')

def replay():
    import numpy as np
    from paths import routes,ZONE
    from heights import sample,fine
    from transects import tables
    import banks
    length=read('data/assembly.json')
    count=0
    for k,g in routes().items():
        assert abs(g.length-length[k]['metres'])<.001 and g.is_simple,k
        s,x,_=sample(g,.5)
        assert np.isfinite(fine(ZONE[k],x)).all(),k
        count+=len(s)
    assert all(banks.hydro(a,'ocean') for a in banks.PARTS)
    for key,s,_,_,h,rgb,sources in tables():
        assert len(s)==len(h)==len(rgb)==len(sources)
        assert np.isfinite(h).all() and (sources>0).all(),key
    from alignment import fitted,TIES
    from bridges import measure
    from controls import TIES as local
    import shapely as sh
    from levels import wheels
    from plan import survey,choices
    import assess,sightlines
    from settlement import build as massing
    assert massing()==read('data/roofs.json')
    assert measure()==read('data/spans.json')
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
    print('PASS •',count,'terrain locations along the 41 chains with every road cross section')

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--replay',action='store_true',help='Use the scientific packages in requirements.txt')
    a=cli.parse_args()
    verify()
    if a.replay:replay()
