"""PARKBOUND region coordinate system and administrative rings.
All horizontal coordinates are metres east/south of the game's own origin.
Only the conservative page directory uses a rasterized perimeter. Map and
navigation use the authoritative vector rings including interior holes.
"""
import numpy as np
from pathlib import Path
import json,sys
from scipy.ndimage import maximum_filter
from region import parks
def source(key,name):
 d=Path('field/source')
 prefix=key+'-'+name+'-'
 paths=sorted(d.glob(prefix+'*.json'))
 if not paths:raise FileNotFoundError(prefix)
 count=0
 for f in paths:
  if f.with_name(f.stem+'a.json').exists():continue
  items=json.loads(f.read_bytes())['features']
  count+=len(items)
  yield from items
 ids=d/(prefix+'ids.txt')
 if count==0 or (ids.exists() and len(ids.read_text().split())!=count):
  raise ValueError('Incomplete map records for '+prefix)
def polygons(g):
 if g['type']=='MultiPolygon':yield from g['coordinates']
 elif g['type']=='Polygon':yield g['coordinates']
 else:raise ValueError(g['type'])
def local(code,points):
 origin=parks[code][5:7]
 return (np.asarray(points,'d')[:,:2]-origin)*[1,-1]
def boundary(code):
 for e in source(code,'Boundary'):
  assert e['properties']['UNIT_CODE']==code
  for p in polygons(e['geometry']):
   yield [local(code,x) for x in p]
def layout(code):
 _,X,Y,W,H,x,y,h=parks[code]
 return int(X-x),int(y-Y),W*8192,H*8192
def grid(code,unit=32):
 x,y,w,h=layout(code)
 raster=np.zeros((int(h/unit),int(w/unit)+1),dtype='u1')
 for poly in boundary(code):
  for ring in poly:
   a=(ring-[x,y])/unit-.5
   for (x0,y0),(x1,y1) in zip(a,a[1:]):
    if y1<y0:x0,y0,x1,y1=x1,y1,x0,y0
    if np.ceil(y0)==np.ceil(y1):continue
    j=np.arange(int(np.ceil(y0)),int(np.ceil(y1)))
    i=np.ceil(x0+(j-y0)*(x1-x0)/(y1-y0)).astype(int)
    raster[j,i]^=1
 return np.bitwise_xor.accumulate(raster,axis=1)[:,:-1]
def pages(code,side=2048):
 cover=grid(code)
 s=side//32
 a=cover.reshape(cover.shape[0]//s,s,cover.shape[1]//s,s).max(axis=(1,3))
 return maximum_filter(a,size=3)>0
def zones(code):
 return sorted({(int(x//8),int(y//8)) for y,x in zip(*pages(code).nonzero())})
if __name__=='__main__':
 for key in parks:
  a=grid(key)
  print(key,layout(key),round(a.sum()*0.001024,1),'square km',pages(key).sum(),'pages',len(zones(key)),'ortho windows')
