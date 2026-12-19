from region import *
from concurrent.futures import as_completed
from pathlib import Path
import re,hashlib,numpy as np
from PIL import Image
dirTiles=Path("field/elevation")
dirTiles.mkdir(exist_ok=True)
def extent(tag,key):
 # Project the rectangular park grid back to geographic for conservative TIFF block selection.
 _,g=tag.split('w');lon=-int(g);lat=int(tag[1:3])
 crs,x,y,nx,ny,*other=parks[key]
 pr=Projection(crs)
 bounds=np.array([pr.lonlat(e,n) for e in np.linspace(x-500,x+nx*8192+500,9)for n in np.linspace(y+500,y-ny*8192-500,9)])
 px=(bounds-[lon,lat])*[10800,-10800]
 return (px.min(0)-10).astype(int),(px.max(0)+10).astype(int)
def read_range(url,a,b):
 for trial in range(5):
  try:
   with urlopen(Request(url,headers={'Range':f'bytes={a}-{b-1}','User-Agent':'PARKBOUND terrain reference / 1.0'}),timeout=55) as r:
    check=r.headers.get('Content-Range','')
    if r.status!=206 or not check.startswith(f'bytes {a}-{b-1}/'):raise ValueError((url,a,b,check,r.status))
    blob=r.read()
    if len(blob)!=b-a:raise ValueError((a,b,len(blob)))
    return blob
  except Exception as e:
   print('retry',str(e)[:177],flush=True)
   if trial>=4:raise
   time.sleep(1+trial*2)
def make_tile(key,tag):
 url=link(tag,13)
 file=dirTiles/(tag+'.tif')
 if not file.exists():
  head=read_range(url,0,65536)
  file.write_bytes(head)
  (dirTiles/(tag+'.url')).write_text(url)
 with Image.open(file) as im:
  tags=im.tag_v2
  offset=tags[324];length=tags[325];tile=tags[322]
  assert tile==tags[323]==512 and im.width==im.height and 10800<=im.width<11000
  margin=(im.width-10800)//2;columns=(im.width+tile-1)//tile
  lo,hi=extent(tag,key)
  lo=(np.maximum(0,lo+margin)//tile).astype(int);hi=np.minimum(im.width-1,hi+margin)//tile
 starts=[]
 for y in range(lo[1],hi[1]+1):
  for x in range(lo[0],hi[0]+1):
   idx=y*columns+x;starts.append((offset[idx],offset[idx]+length[idx],idx))
 print(tag,len(starts),sum(i[1]-i[0] for i in starts)//1000000,'MB',flush=True)
 # Group contiguous blocks, respecting row gaps. Missing rows remain sparse.
 ranges=[]
 for a,b,i in sorted(starts):
  if ranges and a-ranges[-1][1]<=8192 and b-ranges[-1][0]<(8<<20):ranges[-1][1]=b
  else:ranges.append([a,b])
 def download(row):
  a,b=row;mark=file.with_suffix(f'.{a}-{b}.sha256')
  if mark.exists():
   with file.open('rb') as fh:fh.seek(a);data=fh.read(b-a)
   if hashlib.sha256(data).hexdigest()==mark.read_text():return
  blob=read_range(url,a,b)
  with file.open('r+b') as fh:fh.seek(a);fh.write(blob)
  mark.write_text(hashlib.sha256(blob).hexdigest())
 with ThreadPoolExecutor(4) as pool:list(pool.map(download,ranges))
 with file.open('r+b') as fh:fh.truncate(max(a+b for a,b in zip(offset,length)))
 print('complete',tag,flush=True)
def transportation(job):
 key,layer=job
 if layer==32:where="source_originator='National Park Service'"
 elif layer in (9,12):where="1=1"
 else:where="1=1"
 # Request ids first. ArcGIS feature boundaries vary by product and year.
 url=query(key,layer,params={'where':where,'returnIdsOnly':'true','f':'json'})
 ids=Path('field/source')/f'{key}-layer{layer}-ids.txt'
 if not ids.exists():
  for i in range(3):
   try:
    with urlopen(url,timeout=120) as r:obj=json.loads(r.read())
    if 'objectIds' not in obj:raise ValueError(str(obj)[:255])
    ids.write_text(' '.join(map(str,sorted(obj['objectIds'] or []))))
    break
   except Exception as e:
    print(key,layer,e,flush=True)
    if i==2:raise
    time.sleep(2)
 allids=ids.read_text().split()
 print(key,layer,len(allids),'records',flush=True)
 def page(group,items):
  if not items:return
  name=f'{key}-layer{layer}-{group}.json'
  u=query(key,layer,params={'objectIds':','.join(items),'maxAllowableOffset':.45,'geometryPrecision':2})
  try:a=save((name,u))
  except Exception as e:
   if len(items)<=1:raise
   a={}
  if len(a.get('features',[]))!=len(items):
   print('subdivide',name,len(items),len(a.get('features',[])),flush=True)
   if len(items)<2:raise ValueError(name)
   s=len(items)//2;page(group+'a',items[:s]);page(group+'b',items[s:])
 for j in range(0,len(allids),150):page(str(j//150),allids[j:j+150])
if __name__=='__main__':
 tasks=sys.argv[1:]
 if 'lines' in tasks:
  jobs=[('JOTR',32)]+[('OLYM',i) for i in (30,32,37,9,12)]+[('YOSE',i) for i in (37,9,12)]
  with ThreadPoolExecutor(4) as pool:
   f={pool.submit(transportation,job):job for job in jobs}
   for r in as_completed(f):
    r.result()
 if 'dem' in tasks:
  for key in parks:
   for tag in tiles(key):
    make_tile(key,tag)
