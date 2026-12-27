"""Make georeferenced aerial bases and 8 m vegetation studies from the 2024 mosaics."""
from pathlib import Path
import argparse
import json
from tempfile import TemporaryDirectory
import subprocess

import numpy as np
import rasterio as rio
from rasterio.transform import from_origin
from rasterio.warp import reproject, Resampling
from paths import HERE, DATA, write, digest
from aerials import VIEWS
from capture import LOCAL, ORIGIN, location

DETAIL=['boquillas','boquilRim','village','rioCut','chisos','pass','basin','ross','sotolTurn','mule',
        'tuff','santa','banks','elenaRim','nearCastolon','descent','approach']

def emit(image,out,q=90):
    """Export a registered true-colour raster as a WebP for the field atlas."""
    with TemporaryDirectory() as tmp:
        p=Path(tmp)/'window.ppm'
        with p.open('wb') as f:
            f.write(f'P6\n{image.shape[2]} {image.shape[1]}\n255\n'.encode())
            f.write(np.moveaxis(image[:3],0,-1).astype('u1').tobytes())
        subprocess.run(['cwebp','-quiet','-mt','-sharp_yuv','-q',str(q),str(p),'-o',str(out)],check=True)

def publish(cache,folder):
    folder.mkdir(parents=True,exist_ok=True)
    reg=json.loads((cache/'naip.json').read_text())
    # Rare voids remain masked in the aggregates. Treat the colour indices
    # as evidence of cover, not as a field botanical identification.
    dims,transform=location(LOCAL,8)
    target=np.zeros((4,*dims),dtype='u1')
    for key,(bounds,step) in sorted(VIEWS.items(),key=lambda row:-row[1][1]):
        src=np.load(cache/('rgbn-'+key+'.npy'),mmap_mode='r')
        sheet=reg['sheets'][key]
        src_transform=from_origin(bounds[0],bounds[3],step,step)
        if key in DETAIL:
            path=folder/(key+'.webp')
            emit(src,path,87)
            sheet.update(file=path.name,bytes=path.stat().st_size,sha256=digest(path))
        l,t=~transform*(bounds[0],bounds[3])
        r,b=~transform*(bounds[2],bounds[1])
        col,row=max(0,int(l)),max(0,int(t))
        window=rio.windows.Window(col,row,min(dims[1],int(r)+1)-col,min(dims[0],int(b)+1)-row)
        piece=target[:,row:row+int(window.height),col:col+int(window.width)]
        reproject(src,piece,src_transform=src_transform,src_crs=26913,dst_crs=26913,
                  dst_transform=rio.windows.transform(window,transform),src_nodata=0,dst_nodata=0,
                  init_dest_nodata=False,resampling=Resampling.average,num_threads=2)
        print(key,flush=True)
    # The numeric bands are kept cropped and downsampled. Never drape the
    # photograph over the playable ground.
    path=folder/'cover.tif'
    with rio.open(path,'w',driver='GTiff',height=dims[0],width=dims[1],count=4,dtype='uint8',
                  transform=transform,crs=26913,nodata=0,compress='DEFLATE',predictor=2,tiled=True) as dst:
        dst.write(target)
        for j,name in enumerate(['red','green','blue','near infrared'],1):dst.set_band_description(j,name)
    reg['cover']=dict(file=path.name,sha256=digest(path),bytes=path.stat().st_size,pitch=8,
                    valid=int(np.count_nonzero(target[0])),shape=dims,bounds=LOCAL)
    reg['rights']='https://www.fpacbc.usda.gov/geospatial-services/customer-services'
    write(folder/'register.json',reg)

if __name__=='__main__':
    args=argparse.ArgumentParser(description=__doc__)
    args.add_argument('cache',type=Path)
    args.add_argument('--output',type=Path,default=HERE/'imagery')
    p=args.parse_args()
    publish(p.cache,p.output)
