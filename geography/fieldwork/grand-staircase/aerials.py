"""Utah NAIP • registered near infrared and visible light. One shared road corridor."""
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

WIDE={
 'bry-region':([394000,4160800,400000,4169600],2),
 'ctr-region':([458400,4179200,504800,4200000],8)
}
VIEWS={
 'bry-amphitheater':([395400,4161600,399000,4167000],1.5),
 'bry-sunset':([396300,4163660,398100,4165280],.6),
 'bry-inspiration':([395920,4162710,397720,4164330],.6),
 'bry-point':([396600,4161600,398400,4163220],.6),
 'ctr-ridge':([459200,4181600,464800,4194400],4),
 'ctr-slickrock':([458000,4176520,463400,4180120],2),
 'ctr-river':([459900,4180000,463500,4182400],1.5),
 'ctr-falls':([462150,4185690,463950,4187310],.6),
 'ctr-pool':([459850,4189220,461650,4190840],.6),
 'ctr-hogback':([461650,4187300,463450,4188920],.6),
 'ctr-calf':([462300,4182050,464100,4183670],.6),
 'ctr-creek':([462300,4180200,464100,4181820],.6),
 'ctr-boulder':([460250,4193300,463850,4195700],1.5),
 'ctr-deer':([465000,4189250,470400,4192850],2),
 'ctr-deerpass':([468820,4189920,470620,4191540],.6),
 'ctr-crown':([462780,4186040,464580,4187660],.6),
 'ctr-high':([470420,4190000,472220,4191620],.6),
 'ctr-entry':([472580,4189900,474380,4191520],.6),
 'ctr-spur':([480680,4195460,482480,4197080],.6),
 'ctr-long':([468000,4188000,480000,4198800],4),
 'ctr-gulch':([471750,4188350,473550,4189970],.6),
 'ctr-wash':([474500,4191220,476300,4192840],.6),
 'ctr-bend':([477640,4194740,479440,4196360],.6),
 'ctr-wall':([471000,4189160,472800,4190780],.6),
 'ctr-bench':([474000,4191000,477600,4194600],1.5),
 'ctr-gap':([477500,4194200,481100,4197800],1.5),
 'ctr-cliffs':([479200,4189600,491200,4199600],4),
 'ctr-fold':([491200,4186000,502800,4194000],4),
 'ctr-turns':([496000,4188640,497800,4190260],.6),
 'ctr-drop':([496890,4188340,498690,4189960],.6),
 'ctr-camp':([479730,4196190,481530,4197810],.6),
 'ctr-floor':([497700,4188600,499500,4190220],.6),
 'ctr-spine':([479400,4193900,483000,4196300],1.5),
 'ctr-post':([498800,4185460,502400,4187860],1.5),
 'ctr-muley':([494200,4189100,496900,4193150],1.5),
 'ctr-strike':([494600,4189260,498200,4193460],1.5),
 **WIDE
}
SERVER='https://planetarycomputer.microsoft.com/api/data/v1/item/bbox/'
SOURCE='USDA Farm Service Agency • National Agriculture Imagery Program (NAIP), Utah 2024, Microsoft Planetary Computer'
USE='Public-domain USDA aerial imagery. Credit USDA FSA. No endorsement. Interpretive land cover and alignment checks.'
FETCHED='2026-12-28'

def collect(cache):
    items={};search={}
    for k in [a+'naip' for a in CRS]:
        path=cache/(k+'.json')
        search[k]=dict(url=path.with_suffix('.url').read_text(),file=path.name,bytes=path.stat().st_size,sha256=digest(path))
        for feat in json.loads(path.read_text())['features']:
            p=feat['properties']
            if str(p['naip:year'])!='2024':continue
            assert p['proj:code']=='EPSG:'+str(CRS[k[:3]]) and p['gsd']==.6 and p['naip:state']=='ut'
            items[feat['id']]=dict(crs=p['proj:code'],date=p['datetime'][:10],bounds=p['proj:bbox'],href=feat['assets']['image']['href'])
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
