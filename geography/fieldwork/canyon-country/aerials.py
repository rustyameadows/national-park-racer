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

# Area sheets and native-sampling checks at individual landforms.
WIDE={
 'mes-desert':((587000,4117250,610750,4133250),10),
 'mes-white':((584000,4158400,591200,4165400),5),
 'mes-san-juan':((590800,4111920,599760,4118320),4),
 'mes-gods':((593600,4120640,606400,4131360),5),
 'mes-cedar':((592400,4123760,595760,4128560),2),
 'mes-muley':((588560,4120640,594160,4126240),4),
 'mes-plateau':((591800,4129640,599480,4159880),8),
 'mes-bridges':((584800,4158720,590960,4164880),3.5),
 'mes-approach':((589400,4159200,598920,4164640),5),
 'mes-south':((597500,4115500,608000,4124000),5),
 'mes-bends':((588080,4110400,600240,4122400),8),
}
VIEWS={
 'mes-sipapu':((586540,4163120,588340,4164560),.6),
 'mes-kachina':((585200,4161080,586400,4162160),.6),
 'mes-owachomo':((586380,4159360,587460,4160560),.6),
 'mes-camp':((595020,4113410,596220,4115210),.6),
 'mes-rim':((594560,4114320,595880,4115280),.6),
 'mes-hairpins':((593080,4125010,594520,4126450),.6),
 'mes-incline':((593260,4124620,594940,4125460),.6),
 'mes-panorama':((588720,4120700,589800,4121660),.6),
 'mes-castle':((600900,4129770,602340,4130970),.6),
 'mes-wash':((598990,4123330,600670,4124530),.6),
 'mes-ship':((602490,4127320,603690,4128400),.6),
 'mes-west':((594240,4124370,595680,4125570),.6),
 'mes-seven':((603920,4121810,605360,4123130),.6),
 'mes-center':((589260,4162400,590700,4163360),.6),
 'mes-entrance':((595120,4159400,596320,4160720),.6),
 **WIDE,
}
SERVER='https://planetarycomputer.microsoft.com/api/data/v1/item/bbox/'
SOURCE='USDA Farm Service Agency • National Agriculture Imagery Program (NAIP), Utah 2024, Microsoft Planetary Computer'
USE='Public-domain USDA aerial imagery. Credit USDA FSA. No endorsement. Interpretive land cover and alignment checks.'
FETCHED='2026-12-28'

def collect(cache):
    items={};search={}
    for k in [a+'naip' for a in ('mes','top','nob')]:
        path=cache/(k+'.json')
        search[k]=dict(url=path.with_suffix('.url').read_text(),file=path.name,bytes=path.stat().st_size,sha256=digest(path))
        for feat in json.loads(path.read_text())['features']:
            p=feat['properties']
            if str(p['naip:year'])!='2024':continue
            assert p['proj:code']=='EPSG:'+str(CRS['mes']) and p['gsd']==.6 and p['naip:state']=='ut'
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
