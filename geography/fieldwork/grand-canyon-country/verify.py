"""Check the portable Grand Canyon archive. Only --replay needs the scientific environment."""
import argparse
import contextlib
import io
from pathlib import Path
from tempfile import TemporaryDirectory
from restore import sha, sources, restore, read, ROOT

def check(ok,*why):
    if not ok:raise ValueError(' '.join(map(str,why)))

def local(group,r):
    f=ROOT/group/r['file']
    check(f.is_file() and f.stat().st_size==r['bytes'] and sha(f)==r['sha256'],f)

def verify():
    archive=read('study.json')
    features=read('data/features.geojson')['features']
    ids={f['id'] for f in features}
    check(len(features)==len(ids)==149,'selected features')
    chains=read('data/assembly.json')
    check(len(chains)==17 and {k for k,r in chains.items() if not r['simple']}=={'entrance','visitor'},'source chains')
    for k,r in chains.items():
        check(all(abs(i) in ids for i in r['ids']) and max(r['gap_m'] or [0])<.1,k)
    grids=read('terrain/grids.json')['areas']
    check(sum(v['corridor']['shape'][0] for v in grids.values())==3374,'posts')
    for k,layers in grids.items():
        check(not layers['corridor']['voids'],k,'terrain gaps')
        for r in layers.values():local('terrain',r)
    for key in ('laser','sections','fit','outcrop'):local('data',read('data/'+key+'.json'))
    survey=read('data/sections.json')['paths']
    check(sum(r['stations'] for r in survey.values())==49744,'station count')
    check(all(not r['demVoids'] and not r['noAerial'] for r in survey.values()),'coverage')
    for k,n in [('register',28),('comparisons',13)]:
        reg=read('imagery/'+k+'.json')
        check(len(reg['sheets'])==n,k)
        for name,s in reg['sheets'].items():
            local('imagery',s)
            check(s['valid']==sum(v['selected'] for v in s['windows']),name,'aerial mask')
            check(all(w['item'] in reg['items'] for w in s['windows']),name,'unlisted tile')
    atlas=read('maps/layers.json')
    check(set(atlas)=={'doney-drive','painted-drive','grass-drive','lipan-drive','moran-drive',
                       'north','south','flagstaff','north-relief','south-relief','flagstaff-relief'},'book maps')
    for name,r in atlas.items():
        l,b,e,n=r['bounds']
        h,w=r['shape']
        check((e-l,n-b)==(w*r['pitch'],h*r['pitch']) and sha(ROOT/'maps'/r['file'])==r['sha256'],name)
    opts=read('profiles/options.json')
    looks=read('profiles/sightlines.json')
    check([u['code'] for u in archive['units']]==['WACA','SUCR','WUPA','GRCA'],'units')
    check(sum(map(len,looks.values()))==30 and sum(map(len,opts.values()))==13,'anchors and routes')
    photos=read('data/photos.json')['photos']
    check(len(photos)==24,'references')
    for name,r in photos.items():
        check(sha(ROOT/'plates'/(name+'.webp'))==r['webp_sha256'] and r['credit'],name)
    for unit,key in zip(archive['units'],['WACA','BONI','WUPA','GRCA']):
        stop,=unit['stops']
        check((ROOT/'maps'/(stop+'.webp')).is_file() and len(looks[key])>=6,stop)
        for choice in opts[key]:
            check(choice['simple'] and choice['ids'] and choice['length']>1000,key,choice['title'])
            check(abs(choice['length']-choice['profile'][-1][0])<.11,choice['title'])
        check(opts[key][0]['ring']==(key=='BONI'),stop,'lap/stage')
    table=list(sources())
    check(len({r['file'] for _,_,r in table})==len(table)==797,'raw identities')
    spur=read('data/outcrop.json')
    check(spur['capReturns']==66 and spur['points']==5326 and spur['sites']['duck']['returns']==681820,'outcrop')
    for group,k,r in table:
        check(len(r['sha256'])==64 and r['url'].startswith('https://') and r['bytes']>0,group,k)
    print('Verified 797 source identities, 149 features, 3,374 terrain pages, 49,744 cuts, 41 aerials, 24 photos and 13 lines.')

def replay():
    import numpy as np
    import shapely as sh
    import rasterio
    from PIL import Image
    import assess,sightlines
    from paths import ZONE,LL,TO,ORIGINS
    from alignment import fitted
    from heights import sample,fine,pages
    lines=fitted()
    for k,g in lines.items():
        p=sample(g,3)[1]
        area=ZONE.get(k) or ZONE[k[:-4]]
        check(g.is_simple and np.isfinite(fine(area,p)).all(),k,'coverage or crossing')
        check(abs(np.array(TO.transform(*LL.transform(*p.T))).T-p).max()<.01,k,'projection')
    for k,edges in read('data/fit.json')['ties'].items():
        if isinstance(edges,dict):
            check(lines[k].is_ring,k)
            edges=[dict(index=0,parent=edges['parent'])]
        for e in edges:
            check(lines[e['parent']].distance(sh.Point(lines[k].coords[e['index']]))<.01,k,'junction')
    for area in ORIGINS:
        xz,h,_=pages(area)
        lookup={tuple(p):i for i,p in enumerate(xz)}
        check(len(lookup)==len(h) and np.isfinite(h).all(),area,'invalid page')
        for (x,z),i in lookup.items():
            if (x+128,z) in lookup:check(np.array_equal(h[i,:,-1],h[lookup[x+128,z],:,0]),area,'east seam',x,z)
            if (x,z+128) in lookup:check(np.array_equal(h[i,-1,:],h[lookup[x,z+128],0,:]),area,'south seam',x,z)
    for k in ('register','comparisons'):
        for title,r in read('imagery/'+k+'.json')['sheets'].items():
            p=ROOT/'imagery'/r['file']
            if p.suffix=='.tif':
                with rasterio.open(p) as ds:
                    check(ds.count==4 and ds.crs.to_epsg()==26912 and list(ds.bounds)==r['bounds']
                          and list(ds.shape)==r['shape'],title)
            else:
                with Image.open(p) as im:check(list(im.size[::-1])==r['shape'],title)
    for k,r in read('data/photos.json')['photos'].items():
        with Image.open(ROOT/'plates'/(k+'.webp')) as im:
            check(im.width==min(3840,r['width']) and list(im.size)==r['webp_size'],k)
    for unit in read('study.json')['units']:
        with Image.open(ROOT/'maps'/(unit['stops'][0]+'.webp')) as im:check(im.size==(3840,2304),unit['name'])
    with TemporaryDirectory() as td, contextlib.redirect_stdout(io.StringIO()):
        dest=Path(td)
        import layers as book_layers
        book_layers.build(dest/'maps')
        sightlines.build(dest)
        assess.build(dest)
        for p in dest.rglob('*'):
            if p.is_file():check(sha(p)==sha(ROOT/p.relative_to(dest)),'changed replay',p.name)
    print('Checked projection, junctions, fine coverage, seams and image sizes. Reproduced maps, profiles, cameras and horizon sweeps.')

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--replay',action='store_true')
    cli.add_argument('--cache',type=Path)
    args=cli.parse_args()
    verify()
    if args.replay:replay()
    if args.cache:restore(args.cache,lambda g,k:True,True)
