"""Summarize canopy openings and exposed stone from public USGS orthoimagery.

Raw survey tiles stay with the field source cache. The game reads numeric
density masks in the terrain CRS. No photographic textures ship.
"""
from pathlib import Path
from urllib.request import Request,urlopen
import math,sys,time,os,json,subprocess
from concurrent.futures import ThreadPoolExecutor
from io import BytesIO
import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates
from basin import parks,layout,grid
from relief import Projection,bulk
from threading import Lock

ROOT=Path('field/ortho')
ROOT.mkdir(exist_ok=True,parents=True)
BASE='https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer'
gate=Lock()
next_time=0.
def source(z,i,j):
    folder=ROOT/str(z)
    folder.mkdir(exist_ok=True,parents=True)
    f=folder/f'{i}-{j}.jpg'
    if f.exists():return f
    global next_time
    url=f'{BASE}/tile/{z}/{j}/{i}'
    for k in range(4):
        try:
            with gate:
                now=time.monotonic()
                if now<next_time:time.sleep(next_time-now)
                next_time=time.monotonic()+.35
            req=Request(url,headers={'User-Agent':'PARKBOUND landscape study, offline GIS reference 1.0'})
            with urlopen(req,timeout=30) as resp:
                b=resp.read()
                if not b.startswith((b'\xff\xd8',b'\x89PNG')):raise ValueError(str(b[:80]))
            with Image.open(BytesIO(b)) as im:
                if im.size!=(256,256):raise ValueError(im.size)
                im.verify()
            f.write_bytes(b)
            return f
        except Exception as e:
            if k==3 or any(t in str(e) for t in ['not permitted','403','No address','name resolution']):raise
            time.sleep(2**(k+1))
def coords(code,local_x,local_z,level=13):
    pr=Projection(parks[code][0])
    x,z,_=parks[code][5:]
    a=np.ascontiguousarray(np.array(local_x,dtype='d')+x)
    b=np.ascontiguousarray(z-np.array(local_z,dtype='d'))
    n=bulk(pr.ctx,-1,a.ctypes.data,8,a.size,b.ctypes.data,8,b.size,None,0,0,None,0,0)
    assert n==a.size
    scale=2**(level-1)
    return (1.+a/180.)*scale,(1.-np.arcsinh(np.tan(b*np.pi/180.))/np.pi)*scale
def kiosks(code):
    f=(Path(__file__).resolve().parent.parent/'runtime/itineraries.js').as_uri()
    script=f"import {{stopsFor}} from '{f}';console.log(JSON.stringify(stopsFor('{code}',{{x:0,z:0}})))"
    return json.loads(subprocess.check_output(['node','--input-type=module','-e',script]))
def coverage(code,level):
    if level==13:
        x,z,w,h=layout(code)
        j,i=np.nonzero(grid(code,256))
        xx=x+256*i+128
        zz=z+256*j+128
        u,v=coords(code,xx,zz,level)
        a=np.stack([u,v],1)
        # Add a small apron to include bilinear neighbours at the boundary.
        all_tiles=set()
        for offset in [(-.11,-.11),(-.11,.11),(.11,-.11),(.11,.11)]:
            all_tiles.update(map(tuple,np.unique((a+offset).astype('i'),axis=0)))
        return all_tiles
    out=set()
    for stop in kiosks(code):
        if not stop['i'] or stop.get('mode')=='skull':continue
        x,z=stop['x'],stop['z']
        u,v=coords(code,[x],[z],level)
        out.update((int(u[0])+a,int(v[0])+b) for a in range(-1,2) for b in range(-1,2))
    return out
def collect(code,level,read=True):
    todo=sorted(coverage(code,level))
    print(code,'level',level,len(todo),'source tiles',flush=True)
    if not read:return
    with ThreadPoolExecutor(2) as tp:
        for i,_ in enumerate(tp.map(lambda pair:source(level,*pair),todo)):
            if i%75==74:print(code,i+1,flush=True)
if __name__=='__main__':
    for level in (16,13):
        for code in parks:collect(code,level,'count' not in sys.argv)
