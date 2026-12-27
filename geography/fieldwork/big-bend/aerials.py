"""Restore the October NAIP windows using the original NAD83 UTM 13N bounds.
The cloud reader requests four bands and an explicit valid-pixel mask.
"""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import argparse
import hashlib
import json
import time

import numpy as np
import rasterio as rio
from rasterio.transform import from_origin
import requests
from paths import HERE, DATA, digest, read, write

VIEWS={
 'boquillas':([696800,3230200,703800,3234200],2),
 'boquilTurn':([700360,3230650,703160,3232750],1),
 'boquilRim':([701420,3230940,702620,3232140],0.6),
 'tunnel':([695800,3231100,697800,3233100],1),
 'village':([696400,3228700,699800,3231500],1),
 'chisos':([663000,3238100,670600,3245900],2),
 'pass':([664300,3238200,667800,3241600],1),
 'basin':([664260,3238580,665862,3240182],.5),
 'ross':([653000,3230500,660000,3238300],2),
 'sotol':([655200,3231900,659100,3235300],1),
 'sotolTurn':([657100,3232120,658702,3233722],.5),
 'mule':([650200,3226700,654200,3232100],2),
 'tuff':([644000,3223400,650000,3229000],2),
 'santa':([633400,3222000,645400,3229800],3),
 'banks':([634000,3224600,637800,3228400],1),
 'elenaRim':([634500,3226650,636150,3228300],.5),
 'nearCastolon':([638100,3222500,644100,3226500],2),
 'panther':([672500,3244000,675500,3247000],1),
 'oldMaverick':([634000,3227100,643000,3241500],4),
 'west':([645000,3240700,660000,3246700],5),
 'gap':([656000,3243200,671000,3251200],5),
 'ridge':([666500,3242700,677000,3249900],4),
 'wells':([675000,3236800,687000,3244800],4),
 'eastern':([685500,3228800,697500,3237800],4),
 'blue':([656000,3234700,660000,3246700],4),
 'eastWash':([684000,3235200,686400,3237600],2),
 'cerro':([648400,3224400,651800,3227800],2),
 'maverickBend':([642000,3237200,646400,3241600],2),
 'oakRoad':([658000,3238800,662000,3242800],2),
 'green':([665600,3240600,669600,3246600],2),
 'descent':([653900,3232600,657700,3235500],1),
 'approach':([636000,3224450,639800,3227350],1),
 'boquilStart':([697200,3230000,701100,3232800],1),
 'rioCut':([696020,3231740,697220,3232940],0.6),
 'castolon':([643400,3222900,646200,3225700],1),
}
# Other surveys can reproduce the requested, projected windows directly from these items.
CATALOGUE='https://planetarycomputer.microsoft.com/api/stac/v1/search'
SERVER='https://planetarycomputer.microsoft.com/api/data/v1/item/bbox/'
SOURCE='USDA Farm Service Agency • National Agriculture Imagery Program (NAIP), Texas 2024, via Microsoft Planetary Computer'
USE='Public-domain USDA aerial imagery. Interpretive surface and road checks. Credit USDA FSA. No endorsement.'
FETCHED='2026-12-27'

def collect(cache):
    path=cache/'pc-naip.json'
    if not path.exists():
        result=requests.get(CATALOGUE,params={'collections':'naip','bbox':'-103.67,29.025,-102.86,29.45','limit':300,
                'datetime':'2020-01-01T00:00:00Z/2026-12-27T23:59:00Z'},timeout=60)
        result.raise_for_status()
        path.write_bytes(result.content)
        (cache/'pc-naip.url').write_text(result.url)
    items={}
    for f in json.loads(path.read_text())['features']:
        a=f['properties']
        if str(a['naip:year'])!='2024': continue
        assert a['proj:code']=='EPSG:26913' and a['gsd']==.6
        items[f['id']]=dict(date=a['datetime'][:10],bounds=a['proj:bbox'],href=f['assets']['image']['href'])
    return items

def tile(cache,items,key):
    (left,bottom,right,top),step=VIEWS[key]
    width,height=round((right-left)/step),round((top-bottom)/step)
    assert np.allclose([left+width*step,bottom+height*step],[right,top],rtol=0,atol=.0001)
    mosaic=np.zeros((4,height,width),'u1')
    used=np.zeros((height,width),bool)
    records=[]
    # First valid data wins. Stable priority in overlap independent of query order.
    for item,spec in sorted(items.items()):
        l,b,r,t=spec['bounds']
        if r<=left or l>=right or b>=top or t<=bottom:continue
        x0=max(0,int(np.floor((l-left)/step)))
        x1=min(width,int(np.ceil((r-left)/step)))
        y0=max(0,int(np.floor((top-t)/step)))
        y1=min(height,int(np.ceil((top-b)/step)))
        for y in range(y0,y1,1920):
            for x in range(x0,x1,1920):
                h,w=min(y1-y,1920),min(x1-x,1920)
                view=used[y:y+h,x:x+w]
                if view.all():continue
                bounds=[round(v,2) for v in [left+x*step,top-(y+h)*step,left+(x+w)*step,top-y*step]]
                filename=f'naip-{key}-{item}-{x}-{y}.tif'
                path=cache/filename
                args=dict(collection='naip',item=item,assets='image',coord_crs='EPSG:26913',dst_crs='EPSG:26913',resampling='bilinear')
                url=SERVER+','.join(str(int(v)) if int(v)==v else str(v) for v in bounds)+f'/{w}x{h}.tif'
                request=requests.Request('GET',url,params=args).prepare()
                for attempt in range(5):
                    try:
                        if not path.exists():
                            response=requests.get(request.url,timeout=100)
                            response.raise_for_status()
                            path.write_bytes(response.content)
                        with rio.open(path) as ds:
                            assert ds.shape==(h,w) and ds.count==5 and ds.crs.to_epsg()==26913
                            assert np.allclose(ds.bounds,bounds,rtol=0,atol=.0001)
                            a=ds.read()
                        break
                    except (requests.RequestException,rio.errors.RasterioIOError):
                        if attempt==4:raise
                        if path.exists():path.unlink()
                        time.sleep(2**attempt)
                sel=(a[4]>0)&~view
                mosaic[:,y:y+h,x:x+w][:,sel]=a[:4,sel]
                view[sel]=True
                records.append(dict(item=item,window=bounds,shape=[h,w],url=request.url,file=filename,
                    bytes=path.stat().st_size,sha256=digest(path),pixels=hashlib.sha256(a.tobytes()).hexdigest(),
                    selected=int(sel.sum())))
    valid=int(used.sum())
    print(key,valid, 'void',width*height-valid,'parts',len(records),flush=True)
    if not valid:raise ValueError('Missing window '+key)
    # Masked areas remain blank on the far side of the international boundary.
    np.save(cache/('rgbn-'+key+'.npy'),mosaic)
    return dict(bounds=[left,bottom,right,top],shape=[height,width],pitch=step,valid=valid,windows=records,
                pixelSHA256=hashlib.sha256(mosaic.tobytes()).hexdigest())

def capture(cache,names,workers):
    cache.mkdir(exist_ok=True,parents=True)
    items=collect(cache)
    if not names:names=list(VIEWS)
    def build(key):
        try:
            record=tile(cache,items,key)
            write(cache/('window-'+key+'.json'),record)
        except Exception as exc:
            print('Could not read',key,repr(exc)[:260],flush=True)
            return None
        return key
    with ThreadPoolExecutor(workers) as ex:
        ok=list(ex.map(build,names))
    if None in ok:raise RuntimeError('Incomplete NAIP study')
    if set(names)!=set(VIEWS):return
    pieces={k:json.loads((cache/('window-'+k+'.json')).read_text()) for k in VIEWS}
    keys={p['item'] for spec in pieces.values() for p in spec['windows']}
    cat=cache/'pc-naip.json'
    out=dict(provider=SOURCE,usage=USE,accessed=FETCHED,crs='EPSG:26913',sourcePitch=.6,
        search=dict(url=(cache/'pc-naip.url').read_text(),bytes=cat.stat().st_size,sha256=digest(cat)),
        items={k:items[k] for k in sorted(keys)},sheets=pieces)
    write(cache/'naip.json',out)

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('cache',type=Path)
    parser.add_argument('--only',nargs='+',choices=VIEWS)
    parser.add_argument('--workers',type=int,default=3)
    opt=parser.parse_args()
    capture(opt.cache,opt.only,opt.workers)
