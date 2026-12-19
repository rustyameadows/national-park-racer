"""Build an 8 m working lattice directly from the USGS 1/3 arc-second DEMs.
Interpolation spacing is not source accuracy. No noise or slope smoothing.
A 128 m copy is embedded in each park's always-available skyline. The 8 m
pages are loaded only around the player. Coordinates are local metres.
"""
import ctypes as c
from pathlib import Path
import os,sys,math
import numpy as np
from scipy.ndimage import map_coordinates
from region import parks,tiles
from projection import Projection,bind,ptr,lib
from grid_reader import Tiff
num=c.c_size_t
bulk=bind(lib,'proj_trans_generic',num,ptr,c.c_int,*([ptr,num,num]*4))

def sample(key):
 crs,x,y,nx,ny,*_=parks[key]
 pr=Projection(crs)
 sources={}
 for name in tiles(key):
  t=Tiff('field/elevation/'+name+'.tif')
  north=int(name[1:3]);west=-int(name[4:])
  assert t.w==10812 and abs(t.gt[1]*10800-1)<1.e-6
  sources[west,north]=t
 w=nx*1024+1;h=ny*1024+1
 out=Path('field',key);out.mkdir(exist_ok=True)
 field=np.lib.format.open_memmap(out/'high.npy','w+','<f4',shape=(h,w))
 for j in range(0,h,96):
  X,Z=np.meshgrid(x+8.*np.arange(w),y-8.*np.arange(j,min(j+96,h)))
  counted=bulk(pr.ctx,-1,X.ctypes.data,8,X.size,Z.ctypes.data,8,Z.size,None,0,0,None,0,0)
  assert counted==X.size
  output=np.full(X.shape,np.nan,'<f4')
  for (west,north),t in sources.items():
   select=(X>=west)&(X<west+1)&(Z>north-1)&(Z<=north)
   if not np.any(select):continue
   dx=(X[select]-t.gt[0])/t.gt[1]-.5
   dz=(Z[select]-t.gt[3])/t.gt[5]-.5
   x0,z0=math.floor(dx.min()),math.floor(dz.min())
   w1,h1=math.floor(dx.max())-x0+2,math.floor(dz.max())-z0+2
   window=t.read(x0,z0,w1,h1)
   elevation=map_coordinates(window,[dz-z0,dx-x0],order=1)
   # USGS ocean NODATA west of the Olympic coast. Preserve the land surface.
   if key=='OLYM':
    assert not np.any(np.isnan(elevation)&(X[select]>-124.0)&(Z[select]<48.0))
    elevation=np.nan_to_num(elevation)
   output[select]=elevation
  if not np.isfinite(output).all():raise ValueError((key,j,'Missing height sample'))
  field[j:j+len(output)]=output
  if j%1920==0:print(key,j,h,round(float(output.min()),1),round(float(output.max()),1),flush=True)
 field.flush()
 print(key,'done',field.shape,field.min(),field.max(),flush=True)
if __name__=='__main__':
 for name in sys.argv[1:] or parks:sample(name)
