#!/usr/bin/env python3
"""The last 300 m of the Grotto Falls visit extend past the old road DEM.

Run with the directory containing the full USGS source (x27y396.tif), or give
an empty external scratch folder. Keep this cut separate so the original road
measurements and footprints replay without any changes.
"""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import shutil
from urllib.request import urlopen

import numpy as np
import rasterio
from rasterio.windows import from_bounds

HERE=Path(__file__).resolve().parent
ROOT=HERE.parent
SPEC=json.loads((ROOT/'data/rasters.json').read_bytes())['near']['tiles']['x27y396']
BOUNDS=[277100,3950100,278700,3951550]


def cut(folder,write=False):
    folder.mkdir(exist_ok=True,parents=True)
    file=folder/'x27y396.tif'
    if not file.exists():
        with urlopen(SPEC['url'],timeout=180) as resp, file.open('xb') as out:
            shutil.copyfileobj(resp,out)
    if file.stat().st_size!=SPEC['file_bytes']:raise ValueError('Use the complete x27y396 tile')
    digest=sha256()
    with file.open('rb') as src:
        for b in iter(lambda:src.read(1<<20),b''):digest.update(b)
        for first,last,check in SPEC['ranges']:
            src.seek(first)
            if sha256(src.read(last-first+1)).hexdigest()!=check:raise ValueError('Road source changed')
    with rasterio.open(file) as src:
        if list(src.bounds)!=SPEC['bounds'] or src.res!=(1,1):raise ValueError('USGS extent')
        a=src.read(1,window=from_bounds(*BOUNDS,transform=src.transform))
        if a.shape!=(1450,1600) or not ((a>450)&(a<2000)).all():raise ValueError('Waterfall coverage')
    h=np.rint(a*10).astype('<i2')
    record=dict(id='x27y396',url=SPEC['url'],usgs=SPEC['id'],tile_sha256=digest.hexdigest(),
                bounds=BOUNDS,step_m=1,shape=h.shape,units='NAVD88 decimetres',crs='EPSG:26917',
                samples_sha256=sha256(h.tobytes()).hexdigest())
    tif=ROOT/'terrain/grotto.tif'
    meta=HERE/'grotto.json'
    if write:
        with rasterio.open(tif,'w',driver='GTiff',height=len(a),width=a.shape[1],count=1,crs='EPSG:26917',
                           transform=rasterio.transform.from_origin(BOUNDS[0],BOUNDS[3],1.,1.),
                           dtype='int16',compress='deflate',predictor=2) as dst:dst.write(h,1)
        record['tif_sha256']=sha256(tif.read_bytes()).hexdigest()
        meta.write_text(json.dumps(record,indent=2)+'\n')
    check=json.loads(meta.read_text())
    if json.loads(json.dumps(record))!={k:check[k] for k in record}:raise ValueError('Grotto samples or source changed')
    with rasterio.open(tif) as src:
        if not np.array_equal(h,src.read(1)):raise ValueError('Grotto grid differs')
    print(h.shape,h.min()/10,h.max()/10,record['samples_sha256'])


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('folder',type=Path)
    p.add_argument('--write',action='store_true',help='Regenerate the game extension')
    args=p.parse_args()
    cut(args.folder,args.write)
