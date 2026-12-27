"""Arizona NAIP • four bands plus coverage, NAD83 / UTM 12N. No synthetic void fill."""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import argparse
import hashlib
import json
import time
import numpy as np
import rasterio as rio
import requests
from paths import HERE, digest, write

# North-up metres. The fine frames sit inside the wider coverage where possible.
VIEWS={
 'pine':([451600,3891220,455200,3897220],2),
 'island':([452800,3891500,454420,3893120],.6),
 'lava':([449600,3912200,456800,3915800],2),
 'bonito':([451950,3912600,453570,3914220],.6),
 'overlook':([454800,3913600,456420,3915220],.6),
 'approach':([446400,3913000,450400,3916000],2),
 'cinders':([455200,3913200,461600,3917200],2),
 'painted':([459800,3915000,465800,3921000],2),
 'saddle':([463000,3919000,468400,3924400],2),
 'descent':([465200,3922200,469200,3928200],2),
 'valley':([465200,3927400,469200,3932200],2),
 'wupatki':([465800,3930100,467420,3931720],.6),
 'doney':([462900,3930200,467700,3935000],2),
 'grass':([457500,3930400,464700,3934000],2),
 'citadel':([451000,3932400,458800,3938400],2),
 'lipan':([422400,3986800,424020,3988420],.6),
 'grandview':([409800,3982700,411420,3984320],.6),
 'moran':([415900,3983800,417520,3985420],.6),
 'duck':([403000,3985300,404620,3986920],.6),
 'west':([400000,3985600,405400,3991000],2),
 'grapevine':([403000,3981800,411400,3986600],2),
 'buggeln':([410000,3980000,414800,3984800],2),
 'red':([413800,3980800,418600,3985600],2),
 'tusayan':([416400,3983200,422400,3988000],2),
 'east':([421400,3985200,426200,3990000],2),
}
# Regional coverage for vegetation and bare-rock boundaries
WIDE={'flagstaff':([447000,3889400,459000,3899000],8),
      'north':([446800,3910000,470800,3938800],8),
      'south':([399600,3980000,426000,3990800],8)}
VIEWS.update(WIDE)
SERVER='https://planetarycomputer.microsoft.com/api/data/v1/item/bbox/'
SOURCE='USDA Farm Service Agency • National Agriculture Imagery Program (NAIP), Arizona 2025, Microsoft Planetary Computer'
USE='Public-domain USDA aerial imagery. Credit USDA FSA. No endorsement. Interpretive land cover and alignment checks.'
FETCHED='2026-12-27'

def collect(cache):
    items={};search={}
    for k in ('wNAIP','lNAIP','rNAIP'):
        path=cache/(k+'.json')
        search[k]=dict(url=path.with_suffix('.url').read_text(),file=path.name,bytes=path.stat().st_size,sha256=digest(path))
        for feat in json.loads(path.read_text())['features']:
            p=feat['properties']
            if str(p['naip:year'])!='2025':continue
            assert p['proj:code']=='EPSG:26912' and p['gsd']==.6 and p['naip:state']=='az'
            items[feat['id']]=dict(date=p['datetime'][:10],bounds=p['proj:bbox'],href=feat['assets']['image']['href'])
    return items,search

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
                args=dict(collection='naip',item=item,assets='image',coord_crs='EPSG:26912',dst_crs='EPSG:26912',resampling='bilinear')
                url=SERVER+','.join(str(int(v)) if int(v)==v else str(v) for v in bounds)+f'/{w}x{h}.tif'
                request=requests.Request('GET',url,params=args).prepare()
                for attempt in range(5):
                    try:
                        if not path.exists():
                            response=requests.get(request.url,timeout=100)
                            response.raise_for_status()
                            path.write_bytes(response.content)
                        with rio.open(path) as ds:
                            assert ds.shape==(h,w) and ds.count==5 and ds.crs.to_epsg()==26912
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
    return dict(bounds=[left,bottom,right,top],shape=[height,width],pitch=step,valid=valid,windows=records,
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
    out=dict(provider=SOURCE,usage=USE,accessed=FETCHED,crs='EPSG:26912',sourcePitch=.6,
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
