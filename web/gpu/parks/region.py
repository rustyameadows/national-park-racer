from source import *
from urllib.parse import urlencode
from urllib.request import urlopen,Request
import math,sys,os
sys.path.insert(0,str(Path(__file__).resolve().parents[3]/'geography/tour/terrain'))
from projection import Projection
parks={
 'JOTR':(26911,544000,3784000,15,8,576500.,3764100.,1270.),
 'OLYM':(32610,360000,5368000,17,15,430240.,5301520.,189.),
 'YOSE':(32611,240000,4236000,9,11,271680.,4180720.,1208.)}
def query(k,layer,bounds=None,params=None):
 crs,x,y,nx,ny,*other=parks[k]
 box=bounds or (x,y-ny*8192,x+nx*8192,y)
 extent=','.join(str(a) for a in box)
 if layer in (6,9,12):base='https://hydro.nationalmap.gov/arcgis/rest/services/nhd/MapServer/'
 else:base='https://carto.nationalmap.gov/arcgis/rest/services/transportation/MapServer/'
 options=dict(geometry=extent,geometryType='esriGeometryEnvelope',inSR=crs,spatialRel='esriSpatialRelIntersects',outFields='*',outSR=crs,returnGeometry='true',f='geojson',geometryPrecision=2)
 if params:options.update(params)
 return base+str(layer)+'/query?'+urlencode(options)
def probe(job):
 k,layer=job
 params=dict(f='json',returnCountOnly='true')
 url=query(k,layer,params=params)
 try:
  with urlopen(Request(url,headers={'User-Agent':'PARKBOUND terrain reference / 1.0'}),timeout=40) as r: data=r.read()
  print(k,layer,str(data)[:174],flush=True)
 except Exception as err:print(k,layer,err,flush=True)
def tiles(k):
 crs,x,y,nx,ny,*other=parks[k]
 z=Projection(crs)
 r=[z.lonlat(e,n) for e in (x-1000,x+nx*8192+1000) for n in (y+1000,y-ny*8192-1000)]
 lon,lat=zip(*r)
 return [f'n{h+1}w{-g:03d}'for h in range(math.floor(min(lat)),math.ceil(max(lat)))for g in range(math.floor(min(lon)),math.ceil(max(lon)))]
def link(tag,res):
 return f'https://prd-tnm.s3.amazonaws.com/StagedProducts/Elevation/{res}/TIFF/current/{tag}/USGS_{res}_{tag}.tif'
def tileinfo(t):
 url=link(t,13)
 try:
  with urlopen(Request(url,headers={'Range':'bytes=0-16383','User-Agent':'PARKBOUND terrain reference / 1.0'}),timeout=40) as r:
   print(t,r.status,r.headers.get('Content-Range'),r.headers.get('Content-Length'),r.read(5),flush=True)
 except Exception as e:print(t,e,flush=True)
if __name__=='__main__':
 print({k:tiles(k)for k in parks})
 with ThreadPoolExecutor(5) as pool:
  list(pool.map(probe,[(k,j)for k in parks for j in [30,31,32,37,9,12] if j not in [9,12] or k!='JOTR']))
  list(pool.map(tileinfo,[tiles(k)[0] for k in parks]))
