"""Registered evidence sheets. Only classification bands enter the landscape generator."""
from pathlib import Path
import argparse
import json
from tempfile import TemporaryDirectory
import subprocess

import numpy as np
import rasterio as rio
from rasterio.transform import from_origin
from paths import HERE, CRS, write, digest
from aerials import VIEWS, WIDE

def emit(image,out,q=90):
    """Export a registered true-colour raster as a WebP for the field atlas."""
    with TemporaryDirectory() as tmp:
        p=Path(tmp)/'window.ppm'
        with p.open('wb') as f:
            f.write(f'P6\n{image.shape[2]} {image.shape[1]}\n255\n'.encode())
            f.write(np.moveaxis(image[:3],0,-1).astype('u1').tobytes())
        subprocess.run(['cwebp','-quiet','-mt','-sharp_yuv','-q',str(q),str(p),'-o',str(out)],check=True)

def publish(cache):
    folder=HERE/'imagery'
    folder.mkdir(parents=True,exist_ok=True)
    reg=json.loads((cache/'naip.json').read_text())
    for key,(bounds,step) in VIEWS.items():
        src=np.load(cache/('rgbn-'+key+'.npy'),mmap_mode='r')
        sheet=reg['sheets'][key]
        print(key,flush=True)
        if key in WIDE:
            path=folder/(key+'.tif')
            trans=from_origin(bounds[0],bounds[3],step,step)
            with rio.open(path,'w',driver='GTiff',height=src.shape[1],width=src.shape[2],count=4,dtype='uint8',
                          transform=trans,crs=CRS[key[:3]],nodata=0,compress='DEFLATE',predictor=2,tiled=True) as dst:
                dst.write(src)
                for j,name in enumerate(['red','green','blue','near infrared'],1):dst.set_band_description(j,name)
        else:
            path=folder/(key+'.webp')
            emit(src,path,86)
        sheet.update(file=path.name,bytes=path.stat().st_size,sha256=digest(path))
    reg['rights']='https://www.fpacbc.usda.gov/geospatial-services/customer-services'
    write(folder/'register.json',reg)

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    publish(cli.parse_args().cache)
