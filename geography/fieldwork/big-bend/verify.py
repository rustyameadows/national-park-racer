"""Offline integrity and optional calculation replay for the public Big Bend survey."""
import argparse
import json
from pathlib import Path
from tempfile import TemporaryDirectory
from restore import sha, sources, restore, read, ROOT

def validate(ok,*label):
    if not ok:raise ValueError(' '.join(map(str,label)))

def local(group,rec):
    p=ROOT/group/rec['file']
    validate(p.is_file() and p.stat().st_size==rec['bytes'] and sha(p)==rec['sha256'],p)

def verify():
    study=read('study.json');unit,=study['units']
    validate(unit['code']=='BIBE' and len(unit['stops'])==4,'catalog')
    lookup=read('data/assembly.json');f=read('data/features.geojson')['features']
    ids={item['id'] for item in f}
    validate(len(ids)==len(f)==121,'selected features')
    validate({k for k,r in lookup.items() if not r['simple']}=={'lostMine','muleWalk'},'trail intersections')
    for k,spec in lookup.items():
        validate(all(abs(i) in ids for i in spec['ids']) and max(spec['gap_m'] or [0])<.1,k)
    for key,spec in read('terrain/grids.json').items():local('terrain',spec)
    for name in ('data/fit.json','data/sections.json'):local('data',read(name))
    s=read('data/sections.json')['paths']
    validate(sum(b['stations'] for b in s.values())==82940,'section count')
    validate(all(not (b['demVoids'] or b['noAerial']) for b in s.values()),'incomplete soundings')
    reg=read('imagery/register.json')
    validate(len(reg['sheets'])==35 and len(reg['items'])==43,'aerial catalogue')
    for sheet in reg['sheets'].values():
        if 'file' in sheet:local('imagery',sheet)
        validate(sheet['valid']==sum(p['selected'] for p in sheet['windows']),'aerial mask count')
        validate(all(p['item'] in reg['items'] for p in sheet['windows']),'unlisted tile')
    local('imagery',reg['cover'])
    overview=read('imagery/overview.json')
    validate(overview['pitch']==8 and overview['shape']==[4096,9216],'overview sample grid')
    validate(len(overview['windows'])==73 and sum(p['selected'] for p in overview['windows'])==overview['valid'],'overview coverage')
    validate({p['item'] for p in overview['windows']}==set(overview['items']),'overview catalogue')
    layers=read('maps/layers.json')
    for key,r in layers.items():
        local('maps',r)
        validate(all((ROOT/source).is_file() for source in r['source']),key)
    for key in ('aerial','relief','greenness'):
        validate(layers[key]['bounds']==overview['bounds'] and layers[key]['shape']==[2048,4608],key)
    validate(layers['aerial']['terrain_pixels']==343906,'regional terrain beyond photography')
    validate(layers['greenness']['valid']==9093330,'infrared and red overlap')
    for k,r in reg['sheets'].items():
        total=r['shape'][0]*r['shape'][1]
        if not r.get('file') or r['valid']==total:continue
        plate=layers['edge-'+k]
        validate(plate['terrain_pixels']==total-r['valid'] and
                 all(plate[field]==r[field] for field in ('pitch','bounds','shape')),k,'border alignment')
    files=list(sources())
    validate(len({r['file'] for _,_,r in files})==len(files)==478,'source identities')
    for g,key,r in files:
        validate(len(r['sha256'])==64 and r['url'].startswith('https://') and r['bytes']>0,g,key)
    laser=read('data/laser.json')['sites']
    validate(laser['creek']['deckCount']==5666 and laser['creek']['residual_m'][1]<.16,'deck height')
    validate(90<laser['tunnel']['opening_m'][1]-laser['tunnel']['opening_m'][0]<94,'opening span')
    opts=read('profiles/options.json');anchors=read('profiles/sightlines.json')
    for k,stop in zip(['BOQU','CHIS','ROSS','ELEN'],unit['stops']):
        validate(len(opts[k])==3 and len(anchors[k])>=6,k)
        for choice in opts[k]:
            validate(choice['end']-choice['start']==choice['length'] and choice['start']>60 and choice['end']<choice['fit']-60,choice['title'])
            validate(choice['forward'][-1]<16 and choice['backward'][-1]<16,choice['title'])
            validate(choice['profile'][0][0]==0 and choice['profile'][-1][0]==choice['length'],'station coverage')
        geo=read('maps/'+stop+'.geojson')['features']
        validate(len([r for r in geo if r['properties']['role']=='camera'])==len(anchors[k]),'view count')
        validate(len([r for r in geo if r['properties']['role']=='alternative'])==2,'alternate count')
        validate((ROOT/'maps'/(stop+'.webp')).is_file(),'missing map')
    for key,p in read('data/photos.json')['photos'].items():
        validate(p['credit'] and p['license'] and p['stop'] in unit['stops'],key)
        validate(sha(ROOT/'plates'/(key+'.webp'))==p['webp_sha256'],key,'reference changed')
    print('Big Bend • 121 original features, 82,940 measured sections, 12 profiles, 26 view stations, 478 inputs.')

def replay(cache=None):
    from assess import main as assess
    from alignment import fitted
    from capture import routes
    from heights import follow, sample, fine
    from plan import OPTIONS
    from paths import LL,TO
    import numpy as np
    import shapely as sh
    from PIL import Image
    lines=fitted()
    for key,g in lines.items():
        validate(g.is_simple,'crossing',key)
        if key=='riverSpur':continue
        p=sample(g,3)[1]
        validate(np.isfinite(fine(p)).all(),'void',key)
        validate(abs(np.array(TO.transform(*LL.transform(*p.T))).T-p).max()<.01,'projection')
    for key,links in read('data/fit.json')['ties'].items():
        for edge in links:
            validate(lines[edge['parent']].distance(sh.Point(lines[key].coords[edge['index']]))<.01,key,'tie')
    layers=read('maps/layers.json')
    import rasterio as rio
    indices=layers['greenness']
    with rio.open(ROOT/'maps'/indices['file']) as src:
        validate(src.crs.to_epsg()==26913 and list(src.bounds)==indices['bounds'] and
                 src.nodata==255 and src.shape==tuple(indices['shape']) and
                 np.count_nonzero(src.read(1)!=255)==indices['valid'],'registered red and infrared index')
    for path in (ROOT/'maps').glob('*.webp'):
        size=layers.get(path.stem,{}).get('shape',[2880,3840])
        with Image.open(path) as im:validate(list(im.size[::-1])==size,path)
    for k,s in read('imagery/register.json')['sheets'].items():
        if not s.get('file'):continue
        with Image.open(ROOT/'imagery'/s['file']) as im:validate(list(im.size[::-1])==s['shape'],k)
    for k,r in read('data/photos.json')['photos'].items():
        with Image.open(ROOT/'plates'/(k+'.webp')) as im:
            validate(min(3840,r['width'])==im.width and list(im.size)==r['webp_size'],k)
            validate(abs(im.height-im.width*r['height']/r['width'])<1.1,k,'aspect')
    with TemporaryDirectory() as td:
        folder=Path(td)
        assess(folder)
        if cache:
            from structures import inspect
            inspect(cache/'clouds',folder/'data')
        for p in folder.rglob('*'):
            if p.is_file():validate(sha(p)==sha(ROOT/p.relative_to(folder)),'changed replay',p.name)
    print('Replayed all profiles, camera and horizon samples, source spans and map geometry.')

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--cache',type=Path)
    parser.add_argument('--replay',action='store_true')
    a=parser.parse_args()
    verify()
    if a.cache:restore(a.cache,lambda g,k:True,True)
    if a.replay:replay(a.cache)
