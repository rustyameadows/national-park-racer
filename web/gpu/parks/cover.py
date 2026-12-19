"""Project 2021 ESA WorldCover classes with nearest-neighbour class preservation.
© ESA WorldCover project 2021 / Contains modified Copernicus Sentinel data
(2021) processed by ESA WorldCover consortium. CC BY 4.0.
"""
import sys,os,json
from pathlib import Path
import numpy as np
from urllib.request import urlopen,Request
from concurrent.futures import ThreadPoolExecutor
import time
from survey_sources import read_range
from relief import bulk,Projection,Tiff
from basin import parks,layout
from region import tiles
def ids(key):
 return sorted({((-int(t[4:])//3)*3,((int(t[1:3])-1)//3)*3) for t in tiles(key)})
path=Path('field/classes');path.mkdir(exist_ok=True)
def name(pair):
 west,south=pair
 return f'ESA_WorldCover_10m_2021_v200_N{south}W{-west:03d}_Map.tif'
def capture(pair):
 n=name(pair)
 out=path/n
 if out.is_file():return
 url='https://esa-worldcover.s3.eu-central-1.amazonaws.com/v200/2021/map/'+n
 with urlopen(Request(url,headers={'Range':'bytes=0-65535'}),timeout=60) as r:
  total=int(r.headers['Content-Range'].split('/')[-1])
 print(n,total,flush=True)
 tmp=out.with_suffix('.part')
 with tmp.open('wb') as stream:stream.truncate(total)
 def save(lo):
  blob=read_range(url,lo,min(lo+8388608,total))
  with tmp.open('r+b') as stream:
   stream.seek(lo);stream.write(blob)
 with ThreadPoolExecutor(4) as pool:list(pool.map(save,range(0,total,8388608)))
 tmp.replace(out)
 out.with_suffix('.url').write_text(url)
def project(key):
 crs,x,y,nx,ny,*_=parks[key];pr=Projection(crs)
 refs={p:Tiff(str(path/name(p))) for p in ids(key)}
 w=nx*1024+1;h=ny*1024+1
 a=np.lib.format.open_memmap(Path('field',key,'classes.npy'),'w+','u1',shape=(h,w))
 for j in range(0,h,96):
  X,Z=np.meshgrid(x+8.*np.arange(w),y-8.*np.arange(j,min(j+96,h)))
  counted=bulk(pr.ctx,-1,X.ctypes.data,8,X.size,Z.ctypes.data,8,Z.size,None,0,0,None,0,0)
  assert counted==X.size
  buf=np.zeros(X.shape,'u1')
  for (west,south),t in refs.items():
   take=(X>=west)&(X<west+3)&(Z>=south)&(Z<south+3)
   if not np.any(take):continue
   dx=np.floor((X[take]-t.gt[0])/t.gt[1]).astype('i').clip(0,t.w-1)
   dz=np.floor((Z[take]-t.gt[3])/t.gt[5]).astype('i').clip(0,t.h-1)
   x0,z0=int(dx.min()),int(dz.min())
   out=t.read(x0,z0,int(dx.max()-x0+1),int(dz.max()-z0+1))
   buf[take]=np.nan_to_num(out[dz-z0,dx-x0],nan=0)
  a[j:j+len(buf)]=buf
 a.flush()
 print('cover',key,a.shape,np.unique(a[::9,::9],return_counts=True),flush=True)
if __name__=='__main__':
 for key in parks:
  for pair in ids(key):capture(pair)
  project(key)
