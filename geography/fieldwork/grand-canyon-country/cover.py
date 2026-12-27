"""Four-band Landsat 9 context for every local Arizona grid, including its margins."""
import argparse
from pathlib import Path
from urllib.parse import urlsplit, parse_qs
import numpy as np
import rasterio
from paths import HERE, LOCAL, ORIGINS, digest, read, write

DEST=HERE/'imagery'
BANDS=['red','green','blue','nir08','qa_pixel','qa_radsat']

def build(cache,dest=DEST):
    reg=read('imagery/orbit.json')
    records={}
    dest.mkdir(parents=True,exist_ok=True)
    for zone,tile in reg['cover'].items():
        path=cache/tile['file']
        query=parse_qs(urlsplit(tile['url']).query)
        item=reg['scenes'][tile['row']]['id']
        if query.get('assets')!=BANDS or query.get('item')!=[item] or digest(path)!=tile['sha256']:
            raise ValueError('Changed input '+zone)
        e,n,_=ORIGINS[zone]
        l,t,r,b=LOCAL[zone]
        target=dest/('cover-'+zone+'.tif')
        with rasterio.open(path) as src:
            left,bottom,right,top=src.bounds
            if src.crs.to_epsg()!=26912 or src.res!=(30,30) or src.count!=7 or not (
                    left<=e+l-30 and right>=e+r+30 and bottom<=n-b-30 and top>=n-t+30):
                raise ValueError('Land cover registration '+zone)
            data=src.read()
            # Do not assign cover to unavailable or saturated observations.
            valid=((data[4]&63)==0)&((data[5]&30)==0)&(data[6]>0)&(data[:4].min(axis=0)>0)
            if valid.mean()<.999:
                raise ValueError('Mask too large '+zone)
            data[:4,~valid]=0
            with rasterio.open(target,'w',driver='GTiff',width=src.width,height=src.height,count=4,
                               transform=src.transform,crs=src.crs,dtype='uint16',nodata=0,tiled=True,
                               blockxsize=256,blockysize=256,compress='DEFLATE',predictor=2) as out:
                out.scales=(reg['scale'],)*4
                out.offsets=(reg['offset'],)*4
                for b,name in enumerate(BANDS[:4],1):out.set_band_description(b,name)
                out.write(data[:4])
            records[zone]=dict(file=target.name,bytes=target.stat().st_size,sha256=digest(target),
                source=item,bounds=list(map(int,src.bounds)),shape=list(src.shape),
                pitch=30,valid=int(valid.sum()),masked=int((~valid).sum()))
            print(zone,records[zone]['valid'],'observations,',records[zone]['masked'],'masked')
    write(dest/'cover.json',records)


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('cache',type=Path)
    build(parser.parse_args().cache)
