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
    assert len(ids)==186 and ids=={i for v in read('data/vectors.json').values() for i in v['selection']}
    lines=read('data/assembly.json')
    assert len(lines)==29
    for k,v in lines.items():
        assert all(abs(i) in ids for i in v['ids']) and v['simple'],k
        assert max(v['gap_m'] or [0])<(.56 if k=='lower' else .01),k
    assert all(lines[k]['ring'] for k in ('parking','grove','heeser','window','willow'))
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
    photos=read('data/photos.json')['photos']
    credit=(ROOT/'plates/README.md').read_text()
    for name,v in photos.items():
        assert sha(ROOT/'plates'/(name+'.webp'))==v['webp_sha256']
        assert all(v[s] and v[s] in credit for s in ('page','work','credit','licence','terms'))
    assert len(photos)==27
    paths=set()
    for group,key,r in sources():
        u=urlsplit(r['url'])
        assert u.scheme=='https' and u.hostname in HOSTS and r['bytes']>0 and len(r['sha256'])==64,(group,key)
        assert Path(r['file']).name==r['file'] and r['file'] not in paths
        paths.add(r['file'])
    print('PASS •',len(paths),'source files • 29 lines • 26,024 sections • 20 aerial sheets • 27 photos')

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
    print('PASS •',count,'terrain locations along the 29 chains with every road cross section')

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--replay',action='store_true',help='Use the scientific packages in requirements.txt')
    a=cli.parse_args()
    verify()
    if a.replay:replay()
