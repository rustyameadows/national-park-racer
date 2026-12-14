from pathlib import Path
from hashlib import sha256
import numpy as np
import json,sys
sys.path.insert(0,'../dem')
from read import Tiff
src=[]
arrays=[]
# EPSG 4269, between 116.6W and 115.75W, 33.7N and 34.35N.
for n in [35,34]:
 row=[]
 for w in [117,116]:
  f=Path(f'n{n}w{w}.tif')
  t=Tiff(str(f))
  margin=(t.w-3600)//2
  assert t.w==t.h and t.w in (3604,3612)
  assert abs(t.gt[0]+w+margin/3600)<.000001
  idx=[margin+(1440 if w==117 else 0),margin+(2340 if n==35 else 0),2160 if w==117 else 900,1260 if n==35 else 1080]
  data=t.read(*idx);row.append(data)
  src.append(dict(tile=f.stem,url=f.with_suffix('.url').read_text(),window_px=idx,window_sha256=sha256(data.tobytes()).hexdigest()))
  print(f,data.shape,data.min(),data.max(),np.isnan(data).sum(),flush=True)
 arrays.append(row)
both=np.block(arrays)
assert np.isfinite(both).all()
np.save('region.npy',both)
Path('region.json').write_text(json.dumps(src,indent=2))
