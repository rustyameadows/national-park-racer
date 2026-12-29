"""North-up course windows from the USGS NAIP service.

python3 -B game-guide/tools/course_layers.py PATH_TO_TEMPORARY_CACHE
NumPy, rasterio, requests and cwebp. Run in a scratch checkout to refresh
photographs. The service mosaic can change. The site uses checked-in sheets.
"""
from concurrent.futures import ThreadPoolExecutor, as_completed
from hashlib import sha256
import json
from pathlib import Path
import subprocess
import sys
import time

import numpy as np
import rasterio
import requests

BOOK = Path(__file__).resolve().parents[1]
ROOT = BOOK.parent
SERVICE='https://imagery.nationalmap.gov/arcgis/rest/services/USGSNAIPImagery/ImageServer/exportImage'
PUBLIC='USDA NAIP via USGS The National Map'
CODES=['ROMO','WHSA','YELL','ACAD','MORA','LAVO','GRSM']



def specifications():
    for code in CODES:
        t=json.loads((ROOT/'geography/tour/terrain'/code/'info.json').read_bytes())
        east,north=json.loads((ROOT/'atlas'/code/'profile.dat').read_bytes())['origin']
        radius={'ACAD':660,'YELL':460,'LAVO':490}.get(code,410)
        yield code.lower(),t['crs'],[int(east-radius),int(north-radius),int(east+radius),int(north+radius)],.5
    # Keep independent, publicly available map sheets in the book. The
    # Mojave field study's private overview images stay out of this build.
    yield 'ambo',26911,[608840,3821440,613640,3826240],2
    yield 'kels',26911,[615560,3859760,620360,3864560],2
    yield 'artd',26911,[511800,4019400,520200,4027800],3
    yield 'ambo-area',26911,[605000,3815000,617000,3827000],4
    yield 'kels-area',26911,[610000,3859000,625000,3870000],5
    yield 'artd-area',26911,[511000,4019000,521000,4029000],4
    yield 'jotr',26911,[576100,3763700,576900,3764500],.5
    yield 'jotr-area',26911,[553500,3725100,613500,3775100],20
    yield 'jotr-valley',26911,[574500,3752100,592500,3767100],6
    # Closer sheets for short guides. At park scale Cholla Cactus
    # Garden and the spur to Artists Palette span only a few pixels.
    yield 'jotr-skull',26911,[585480,3761160,587400,3762840],0.6
    yield 'jotr-keys',26911,[574800,3753960,576720,3755400],0.6
    yield 'jotr-cholla',26911,[598452,3753948,599436,3754692],0.5
    yield 'jotr-arch',26911,[589880,3760680,591480,3761800],0.5
    yield 'jotr-west',26911,[567304,3771696,568888,3773136],0.6
    yield 'jotr-north',26911,[588352,3770208,589888,3771648],0.6
    yield 'jotr-south',26911,[610128,3726504,611952,3727992],0.6
    yield 'jotr-pinto',26911,[586200,3761760,591000,3765120],1.5
    yield 'ambo-road',26911,[611396,3824120,613436,3825416],0.6
    yield 'ambo-town',26911,[614112,3824052,615888,3825204],0.6
    yield 'kels-sand',26911,[618264,3861444,619944,3862524],0.6
    yield 'kels-road',26911,[618624,3861008,623616,3863696],1.6
    yield 'artd-spur',26911,[517020,4023864,518148,4024728],0.6
    yield 'artd-mouth',26911,[513216,4027264,514944,4028416],0.6
    yield 'shen',26917,[729500,4277500,735100,4283100],2
    yield 'linn',26917,[425000,3992900,428600,3996500],1.5
    # The Explore windows include all the ungated drives and free starts.
    # They extend past the smaller windows in the race profiles.
    for code in ['SHEN','ABBT','LINN','SMKY']:
        d=json.loads((ROOT/'web/gpu/bundles'/(code+'-ridge.json')).read_bytes())
        x,z,w,h=d['atlas']['bounds']
        e,n=d['utm'][:2]
        yield code.lower()+'-area',26917,[e+x,n-z-h,e+x+w,n-z],8


def commit(key,crs,rect,pitch,pixels,source):
    west,south,east,north=rect
    h,w=pixels.shape[1:]
    assert np.allclose([w*pitch,h*pitch],[east-west,north-south],rtol=0,atol=.001)
    assert pixels.dtype==np.uint8 and pixels.shape[0]==3
    assert pixels.std()>6, key
    folder='references' if key.upper() in CODES else 'references/courses'
    dest=BOOK/folder/(key+'.webp')
    dest.parent.mkdir(exist_ok=True)
    rgb=pixels.transpose(1,2,0).tobytes()
    ppm=f'P6\n{w} {h}\n255\n'.encode()+rgb
    subprocess.run(['cwebp','-quiet','-m','5','-sharp_yuv','-q','94','-o',str(dest)+'.tmp', '--', '-'],input=ppm,check=True)
    Path(str(dest)+'.tmp').replace(dest)
    print(key, w,h, 'mosaic cells', int(np.sum(np.all(pixels==0,axis=0))),flush=True)
    return dict(file=dest.name,folder=folder,crs=crs,bounds=rect,pitch=pitch,shape=[h,w],source=source,
                rgb=sha256(rgb).hexdigest(),sha256=sha256(dest.read_bytes()).hexdigest())


def fetch(cache,key,crs,rect,pitch):
    west,south,east,north=rect
    w,h=round((east-west)/pitch),round((north-south)/pitch)
    url=requests.Request('GET',SERVICE,params={
        'bbox':','.join(map(str,rect)),'bboxSR':crs,'imageSR':crs,'size':f'{w},{h}',
        'format':'tiff','pixelType':'U8','interpolation':'RSP_BilinearInterpolation',
        'bandIds':'0,1,2','f':'image'}).prepare().url
    file=cache/(sha256(url.encode()).hexdigest()+'.tif')
    for i in range(3):
        try:
            if not file.exists():
                r=requests.get(url,timeout=70)
                r.raise_for_status()
                assert r.content[:2] in (b'II',b'MM'),r.content[:180]
                file.write_bytes(r.content)
            with rasterio.open(file) as ds:
                assert (ds.crs.to_epsg(),ds.width,ds.height,ds.count)==(crs,w,h,3)
                assert np.allclose(ds.bounds,rect,atol=.01,rtol=0)
                return ds.read(),dict(url=url,tiff=sha256(file.read_bytes()).hexdigest())
        except (requests.RequestException,AssertionError,rasterio.errors.RasterioError) as err:
            if i==2 or getattr(getattr(err,'response',None),'status_code',0) in (502,504): raise
            print(key,str(err)[:90],flush=True)
            time.sleep(2**i)


def service(cache,key,crs,rect,pitch):
    # Use tiled exports for service timeouts. Every subwindow shares the
    # same projected grid. Keep a digest and request URL for each piece.
    cols,rows={'smky-area':(5,3),'shen':(2,2)}.get(key,(1,1))
    west,south,east,north=rect
    w,h=round((east-west)/pitch),round((north-south)/pitch)
    assert w%cols==0 and h%rows==0
    dw,dh=w//cols,h//rows
    rgb=np.empty((3,h,w),np.uint8)
    records=[]
    def part(x,y,tw,th,depth=0):
        bounds=[round(west+x*pitch,4),round(north-(y+th)*pitch,4),
                round(west+(x+tw)*pitch,4),round(north-y*pitch,4)]
        if tw==w and th==h: bounds=rect
        try:
            tile,record=fetch(cache,key,crs,bounds,pitch)
        except (requests.RequestException,AssertionError,rasterio.errors.RasterioError):
            if depth>=3: raise
            if tw>=th:
                half=tw//2
                part(x,y,half,th,depth+1)
                part(x+half,y,tw-half,th,depth+1)
            else:
                half=th//2
                part(x,y,tw,half,depth+1)
                part(x,y+half,tw,th-half,depth+1)
            return
        rgb[:,y:y+th,x:x+tw]=tile
        records.append(record)

    for y in range(0,h,dh):
        for x in range(0,w,dw):
            part(x,y,dw,dh)
    return commit(key,crs,rect,pitch,rgb,dict(credit=PUBLIC,tiles=records))


def main():
    cache=Path(sys.argv[1]).resolve()
    cache.mkdir(exist_ok=True,parents=True)
    part=sys.argv[2:]
    file=BOOK/'measurements/course-layers.json'
    windows=json.loads(file.read_bytes()) if file.exists() else {}
    jobs=[s for s in specifications() if not part or s[0] in part]
    if part and set(part)!={s[0] for s in jobs}: raise ValueError('Unknown course sheet')
    with ThreadPoolExecutor(3) as pool:
        tasks={pool.submit(service,cache,*spec):spec[0] for spec in jobs}
        failures=[]
        for job in as_completed(tasks):
            key=tasks[job]
            try:
                windows[key]=job.result()
            except Exception as error:
                failures.append((key,str(error)))
                continue
            file.write_text(json.dumps(windows,indent=2,ensure_ascii=False,sort_keys=True)+'\n')
        if failures: raise RuntimeError(failures)


if __name__=='__main__':
    main()
