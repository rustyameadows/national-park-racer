"""Public NAIP reference for vegetation and geology, sampled in the park's metre grid.
No live service calls from the game. The raw imagery stays in the bake directory.
"""
from region import *
from pathlib import Path
from urllib.request import urlopen,Request
from urllib.parse import urlencode
import time
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
def request(spec):
 code,j,i,slope=spec
 crs,x,y,nx,ny,*_=parks[code]
 x+=i*16384;y-=j*16384
 n=16384//slope
 d=Path('field',code,'cover');d.mkdir(exist_ok=True,parents=True)
 f=d/f'{i}-{j}-{slope}.tif'
 if f.exists():return True
 params=dict(bbox=f'{x},{y-16384},{x+16384},{y}',bboxSR=crs,imageSR=crs,size=f'{n},{n}',format='tiff',pixelType='U8',
  interpolation='RSP_BilinearInterpolation',renderingRule='{"rasterFunction":"None"}',bandIds='0,1,2,3',f='image')
 u='https://imagery.nationalmap.gov/arcgis/rest/services/USGSNAIPImagery/ImageServer/exportImage?'+urlencode(params)
 for k in range(3):
  try:
   with urlopen(Request(u,headers={'User-Agent':'PARKBOUND park study / 1.0'}),timeout=44) as r: raw=r.read()
   if raw[:2] not in [b'II',b'MM']:raise ValueError(raw[:175])
   t=f.with_suffix('.part')
   t.write_bytes(raw)
   with Image.open(t) as im:
    assert im.width==n and im.height==n
    print(code,i,j,len(raw),im.mode,im.tag_v2.get(277),flush=True)
   t.replace(f)
   f.with_suffix('.url').write_text(u)
   return True
  except Exception as error:
   print('error',code,i,j,str(error)[:167],flush=True)
   time.sleep((k+1)*2)
 return False
if __name__=='__main__':
 if '--test' in sys.argv:todo=[('JOTR',1,2,16),('OLYM',4,4,16),('YOSE',3,1,16)]
 else:
  from basin import zones
  todo=[(code,j,i,8) for code in parks for i,j in zones(code)]
 with ThreadPoolExecutor(3) as pool:
  result=list(pool.map(request,todo))
  print('References',sum(result),'of',len(todo))
