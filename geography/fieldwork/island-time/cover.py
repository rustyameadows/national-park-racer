"""Dated, 10 m red / near-infrared cover estimates, not a vegetation census."""
from functools import lru_cache
from pathlib import Path
import argparse

import numpy as np
import rasterio as rio
from rasterio.transform import from_origin
from scipy.ndimage import map_coordinates, distance_transform_edt, binary_dilation
from paths import HERE, read, write, digest

SOURCES = {
    'North': ['20260928North'],
    'Bay': ['20251212Bay'],
    'Heart': ['20251212Heart', '20260928Heart'],
    'Uplands': ['20260928Uplands'],
    'Shore': ['20251212Shore', '20260928Shore'],
}
REGION = {'AKAK':'North','HILO':'Bay','HAVO':'Heart','COCR':'Heart'}


def reduce(cache,dst):
    register = read('data/register.json')
    dst.mkdir(exist_ok=True,parents=True)
    report = {}
    for name,keys in SOURCES.items():
        box = register[keys[0]+'red']['bounds']
        w,s,e,n = box
        shape = ((n-s)//10,(e-w)//10)
        # Upper two bits store the index of the observation. Zero is missing.
        # Bottom six bits are NDVI clipped to [0,1]. True water gets zero
        # greenness and is NOT sufficient evidence for a playable shoreline.
        result = np.zeros(shape,dtype='uint8')
        for idx,key in enumerate(keys,1):
            def source(band):
                spec = register[key+band]
                file = cache/spec['file']
                with rio.open(file) as ds:
                    a = ds.read(1)
                    assert list(ds.bounds)==box and ds.crs.to_epsg()==32605
                    assert spec['boa_offset_applied'] and a.min() >= 0
                    assert ds.res==(spec['sampling_m'],)*2
                return a
            red = source('red').astype('f')
            nir = source('nir').astype('f')
            category = source('scl').repeat(2,0).repeat(2,1)
            assert red.shape==nir.shape==category.shape==shape
            # The provider has already applied the additive correction to
            # these COGs. The common multiplicative factor cancels.
            index = np.clip((nir-red)/np.maximum(1,nir+red),0,1)
            shade = binary_dilation((category==3)|(category>=8),iterations=3)
            visible = np.isin(category,[4,5,6,7]) & ~shade & ((nir+red)>40)
            visible &= (result==0)
            index[category==6] = 0
            result[visible] = (idx<<6) | np.round(index[visible]*63).astype('u1')
        file=dst/(name+'.tif')
        with rio.open(file,'w',driver='GTiff',count=1,width=shape[1],height=shape[0],dtype='uint8',
                      crs='EPSG:32605',transform=from_origin(w,n,10,10),nodata=0,compress='deflate',
                      predictor=2,tiled=True) as out:
            # Preserve native pixels. Register to the game grid when sampling.
            out.write(result,1)
        from pyproj import Transformer
        check=Transformer.from_crs(32605,26905,always_xy=True)
        delta = np.subtract(check.transform(w,n),(w,n))
        variation = max(np.linalg.norm(np.subtract(check.transform(*p),p)-delta)
                        for p in [(w,s),(e,n),(e,s)])
        assert variation < .025
        counts=np.bincount(result.ravel()>>6,minlength=len(keys)+1).tolist()
        report[name]=dict(bounds=box,crs=32605,to_26905_m=delta.round(6).tolist(),pitch=10,keys=keys,missing_then_used=counts,sha256=digest(file))
        print(name,counts)
    write(dst/'inventory.json',report)


@lru_cache
def canopy_values(region):
    spec=read('cover/inventory.json')[region]
    with rio.open(HERE/'cover'/(region+'.tif')) as src:
        raw=src.read(1)
    blank=raw==0
    _,nearest=distance_transform_edt(blank,return_indices=True)
    data=(raw&63).astype('f')/63.
    data[blank]=data[tuple(q[blank] for q in nearest)]
    dx,dy = spec['to_26905_m']
    return data, (spec['bounds'][0]+dx,spec['bounds'][3]+dy)


def canopy(code,e,n):
    a, (x,y) = canopy_values(REGION[code])
    e,n=np.broadcast_arrays(np.atleast_1d(e),np.atleast_1d(n))
    result=map_coordinates(a,[(y-n)/10.-.5,(e-x)/10.-.5],order=1,mode='nearest')
    if REGION[code]=='Heart':
        join_shore(result,e,n)
    return result


def join_shore(result,e,n):
    """Carry 10 m observations south of Heart, only inside the new window."""
    if n.min()>=2133002:return
    a,(w,y)=canopy_values('Shore')
    edge=np.minimum(np.minimum(e-w,y-n),np.minimum(w+a.shape[1]*10-e,n-(y-a.shape[0]*10)))
    m=edge>0
    if not m.any():return
    sampled=map_coordinates(a,[(y-n[m])/10.-.5,(e[m]-w)/10.-.5],order=1,mode='nearest')
    t=np.clip(edge[m]/160.,0.,1.)
    result[m]+=(sampled-result[m])*t*t*(3.-2.*t)


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('cache',type=Path)
    p.add_argument('output',type=Path)
    args=p.parse_args()
    if args.output.exists() and any(args.output.iterdir()):p.error('Choose an empty directory.')
    reduce(args.cache,args.output)
