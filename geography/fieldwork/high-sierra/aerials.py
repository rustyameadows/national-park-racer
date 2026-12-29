"""California NAIP • four-channel land cover and detail sheets for the Sierra."""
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
 'kin-cedar':((346800,4068400,360600,4080400),6),
 'tio-crest':((287000,4185600,303500,4202100),6),
 'val-merced':((261500,4176200,276500,4184200),5),
 'seq-forest':((336100,4043000,346500,4052600),4),
 'kin-valley':((346000,4068400,361000,4077400),5),
 'tio-dana':((288000,4190900,304000,4200900),5),
 'val-floor':((264000,4178100,275520,4183860),4),
}
VIEWS={**WIDE,
 'seq-wolverton':((342600,4050280,344040,4051480),.6),
 'seq-foot':((340160,4042950,341840,4044630),.6),
 'seq-reach':((339570,4043930,341250,4045610),.6),
 'seq-bends':((339390,4045210,341070,4046890),.6),
 'seq-ledge':((339400,4046530,341080,4048210),.6),
 'val-oak':((261950,4177200,263870,4178880),.6),
 'val-fork':((263810,4176940,265730,4178620),.6),
 'val-rock':((265630,4177040,267550,4178960),.6),
 'val-view':((267450,4177340,269370,4179260),.6),
 'val-bridge':((269200,4178130,271120,4180050),.6),
 'seq-generals':((341290,4047990,342970,4049670),.6),
 'seq-sherman-south':((342050,4048540,343730,4050220),.6),
 'seq-grade':((340080,4046500,341760,4048180),.6),
 'seq-hill':((340450,4044260,342130,4045940),.6),
 'tio-cathedral':((285900,4193400,287580,4195080),.6),
 'tio-west':((287440,4194000,289120,4195680),.6),
 'seq-log':((341836,4046190,342796,4047150),.6),
 'seq-moro':((341040,4045400,342720,4046840),.6),
 'seq-museum':((340550,4047080,342230,4048760),.6),
 'seq-crescent':((342580,4046390,344260,4048070),.6),
 'seq-four':((339160,4047430,340840,4048870),.6),
 'seq-sherman':((342100,4049000,343780,4050680),.6),
 'kin-entry':((348270,4072980,349950,4074660),.6),
 'kin-camp':((349740,4072150,351660,4073830),.6),
 'kin-bridge':((351220,4071710,352900,4073390),.6),
 'kin-river':((352840,4071260,354760,4072940),.6),
 'kin-falls':((354700,4071230,356380,4072910),.6),
 'kin-meadow':((356230,4072050,357910,4073730),.6),
 'kin-end':((357740,4072540,359180,4073980),.6),
 'tio-pothole':((288850,4193820,290530,4195500),.6),
 'tio-bridge':((290460,4193690,292140,4195370),.6),
 'tio-camp':((292050,4193550,293730,4195230),.6),
 'tio-dome':((293150,4194200,294830,4195880),.6),
 'tio-lyell':((294620,4193900,296300,4195580),.6),
 'tio-fork':((296200,4193990,298120,4195670),.6),
 'tio-mono':((298080,4193790,299760,4195470),.6),
 'tio-bend':((299720,4194190,301400,4195870),.6),
 'tio-rise':((300420,4195650,302100,4197330),.6),
 'tio-gate':((300780,4197180,302460,4198860),.6),
 'tio-basin':((300040,4198470,302200,4200390),.6),
 'val-cooks':((270960,4179720,272640,4181400),.6),
 'val-junction':((269070,4179840,270990,4181520),.6),
 'tio-walk':((301305,4195460,301665,4195820),.6),
}
SERVER='https://planetarycomputer.microsoft.com/api/data/v1/item/bbox/'
SOURCE='USDA Farm Service Agency • National Agriculture Imagery Program (NAIP), California 2024, Microsoft Planetary Computer'
USE='Public-domain USDA aerial imagery. Credit USDA FSA. No endorsement. Interpretive land cover and alignment checks.'
FETCHED='2026-12-29'

def collect(cache):
    items={};search={}
    for k in ('seqa','kina','vala','tioa'):
        path=cache/k
        search[k]=dict(url=path.with_suffix('.url').read_text(),file=path.name,bytes=path.stat().st_size,sha256=digest(path))
        for feat in json.loads(path.read_text())['features']:
            p=feat['properties']
            if str(p['naip:year'])!='2024':continue
            assert p['proj:code']=='EPSG:'+str(CRS['seq']) and p['gsd']==.6 and p['naip:state']=='ca'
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
