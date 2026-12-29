"""Washington NAIP • registered near infrared and visible light in zone 10."""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import argparse
import hashlib
import json
import time
import numpy as np
import rasterio as rio
import requests
from paths import HERE, CRS, digest, write

# Area sheets and native-sampling checks at individual landforms.
WIDE={
 'dia-basin':((633600,5391600,644400,5400600),4),
 'pas-sound':((521700,5357100,532500,5366100),4),
 'pra-reserve':((517500,5332500,528300,5343300),4),
 'hoh-river':((427800,5299200,433200,5304600),3),
 'sea-channel':((516000,5327100,525600,5336700),6),
}
VIEWS={**WIDE,
 'dia-arm':((639200,5393900,640880,5395460),.6),
 'dia-rim':((639370,5396060,640870,5397740),.6),
 'dia-knob':((638650,5394730,639850,5396110),.6),
 'dia-dual':((639450,5394920,640650,5396240),.6),
 'dia-dam':((636080,5396380,637760,5398060),.6),
 'pas-bridges':((525750,5360720,526950,5362400),.6),
 'pas-coves':((524670,5361400,525990,5363080),.6),
 'pas-beach':((524720,5359560,526400,5360880),.6),
 'pas-east':((526580,5360230,528260,5361910),.6),
 'pas-north':((526220,5362250,527900,5363450),.6),
 'pra-landing':((520970,5336730,522650,5338170),.6),
 'pra-bluff':((520600,5337890,522280,5339570),.6),
 'pra-engle':((522500,5337100,523820,5338900),.6),
 'pra-wayside':((522220,5338290,523900,5339970),.6),
 'pra-ferry':((523410,5333000,525090,5334680),.6),
 'hoh-mosses':((429250,5300500,431050,5302300),.6),
 'sea-dock':((517000,5327390,518800,5329190),.6),
 'sea-wilson':((516860,5331050,518660,5332850),.6),
 'dia-saddle':((637560,5395880,639240,5397320),.6),
 'dia-outlet':((637450,5397190,639130,5398630),.6),
 'dia-gorge':((640660,5396570,641980,5398010),.6),
 'dia-ross':((641150,5397730,642830,5399170),.6),
 'pas-lake':((527650,5362710,529090,5364150),.6),
 'pas-deer':((525860,5362150,526580,5362870),.6),
 'pas-mill':((525240,5358270,526680,5359950),.6),
 'pra-barns':((522760,5335830,524200,5337270),.6),
 'pra-casey':((522860,5334450,524300,5336130),.6),
 'hoh-approach':((427980,5299970,429660,5301650),.6),
}
SERVER='https://planetarycomputer.microsoft.com/api/data/v1/item/bbox/'
SOURCE='USDA Farm Service Agency • National Agriculture Imagery Program (NAIP), Washington 2023, Microsoft Planetary Computer'
USE='Public-domain USDA aerial imagery. Credit USDA FSA. No endorsement. Interpretive land cover and alignment checks.'
FETCHED='2026-12-29'

def collect(cache):
    items={};search={}
    for k in ('diaa','pasa','praa','hoha','towna'):
        path=cache/k
        search[k]=dict(url=path.with_suffix('.url').read_text(),file=path.name,bytes=path.stat().st_size,sha256=digest(path))
        for feat in json.loads(path.read_text())['features']:
            p=feat['properties']
            if str(p['naip:year'])!='2023':continue
            assert p['proj:epsg']==CRS['dia'] and p['gsd']==.6 and p['naip:state']=='wa'
            items[feat['id']]=dict(crs='EPSG:'+str(p['proj:epsg']),date=p['datetime'][:10],bounds=p['proj:bbox'],href=feat['assets']['image']['href'])
    return items,search

def tile(cache,items,key):
    (left,bottom,right,top),step=VIEWS[key]
    crs=CRS[key[:3]]
    code='EPSG:'+str(crs)
    width,height=round((right-left)/step),round((top-bottom)/step)
    assert np.allclose([left+width*step,bottom+height*step],[right,top],rtol=0,atol=.0001)
    mosaic=np.zeros((4,height,width),'u1')
    used=np.zeros((height,width),bool)
    records=[]
    # First valid data wins. Stable priority in overlap independent of query order.
    for item,spec in sorted(items.items()):
        if spec['crs']!=code:continue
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
                args=dict(collection='naip',item=item,assets='image',coord_crs=code,dst_crs=code,resampling='bilinear')
                url=SERVER+','.join(str(int(v)) if int(v)==v else str(v) for v in bounds)+f'/{w}x{h}.tif'
                request=requests.Request('GET',url,params=args).prepare()
                for attempt in range(5):
                    try:
                        if not path.exists():
                            response=requests.get(request.url,timeout=100)
                            response.raise_for_status()
                            path.write_bytes(response.content)
                        with rio.open(path) as ds:
                            assert ds.shape==(h,w) and ds.count==5 and ds.crs.to_epsg()==crs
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
    # Masked areas remain blank.
    np.save(cache/('rgbn-'+key+'.npy'),mosaic)
    return dict(crs=code,bounds=[left,bottom,right,top],shape=[height,width],pitch=step,valid=valid,windows=records,
                pixelSHA256=hashlib.sha256(mosaic.tobytes()).hexdigest())

def capture(cache,names,workers):
    cache.mkdir(exist_ok=True,parents=True)
    items,search=collect(cache)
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
    out=dict(provider=SOURCE,usage=USE,accessed=FETCHED,crs=CRS,sourcePitch=.6,
        search=search,
        items={k:items[k] for k in sorted(keys)},sheets=pieces)
    write(cache/'naip.json',out)

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('cache',type=Path)
    parser.add_argument('--only',nargs='+',choices=VIEWS)
    parser.add_argument('--workers',type=int,default=3)
    opt=parser.parse_args()
    capture(opt.cache,opt.only,opt.workers)
