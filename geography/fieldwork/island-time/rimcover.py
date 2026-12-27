"""Return height above rocky ground at Kīlauea Iki and Puhimau.

Retain a conservative upper envelope for planting. First returns include
bare rock, survey noise and structures. This is neither a stem inventory
nor a change to the drive surface. Do not borrow terrain from another year.
"""
import argparse
from pathlib import Path

import laspy
import numpy as np
import rasterio as rio
from scipy.ndimage import distance_transform_edt, maximum_filter

from paths import ROOT, HERE, read, write, digest
from restore import compare
from volcanic import AREAS, EMPTY, SCALE

NODATA=255
PITCH=.25


def accumulate(path,bounds,count,upper):
    west,south,east,north=bounds
    classes=np.zeros(256,'i8')
    total=0
    with laspy.open(path) as cloud:
        header=cloud.header
        if not np.allclose(header.scales,.01) or np.any(header.offsets):
            raise ValueError(path.name+' units')
        for batch in cloud.chunk_iterator(1000000):
            labels=np.asarray(batch.classification)
            classes+=np.bincount(labels,minlength=256)
            # Unclassified or ground, and low, medium or high vegetation.
            # Class 7 includes very low points in this acquisition.
            use=((labels>=1)&(labels<=5)&(np.asarray(batch.return_number)==1)
                 &~np.asarray(batch.withheld,dtype=bool))
            col=batch.X[use]//100-west
            row=north-1-batch.Y[use]//100
            inside=(col>=0)&(row>=0)&(col<east-west)&(row<north-south)
            at=row[inside],col[inside]
            np.add.at(count,at,1)
            np.maximum.at(upper,at,batch.Z[use][inside])
            total+=len(at[0])
        return dict(read=int(header.point_count),used=total,
                    classes={str(k):int(n) for k,n in enumerate(classes) if n})


def supported(count,upper,dem):
    """Conservative height on steep walls, gaps in either layer stay empty."""
    distance,index=distance_transform_edt(dem==EMPTY,return_indices=True)
    terrain=dem[tuple(index)].astype('i4')*round(100*SCALE)
    # On the narrow terraces of a scarp a high return can be the
    # adjacent ledge. Take the higher of the ground estimates within
    # one cell, then ask for spatial support in the renderer.
    rock=maximum_filter(terrain,size=3)
    cm=np.maximum(0,upper-rock)
    ok=(count>=3)&(distance<=3.5)&(cm<4500)
    relative=np.full(dem.shape,NODATA,'u1')
    relative[ok]=((cm[ok]+12)//25).astype('u1')
    return relative


def reduce(cache,output,terrain=HERE/'terrain/local'):
    sources=read('data/register.json')
    output.mkdir(parents=True,exist_ok=True)
    inventory={}
    for name,(bounds,codes) in AREAS.items():
        west,south,east,north=bounds
        rock=terrain/(name+'.tif')
        meta=read('terrain/local/surfaces.json')[name]
        if meta['sha256']!=digest(rock) or meta['bounds']!=bounds:
            raise ValueError(name+' ground')
        with rio.open(rock) as im:
            dem=im.read(1)
            if (list(im.bounds)!=bounds or im.shape!=(north-south,east-west)
                    or im.crs.to_epsg()!=26905 or im.scales[0]!=SCALE):
                raise ValueError(name+' registration')
            profile=im.profile.copy()
        count=np.zeros(dem.shape,'i4')
        upper=np.zeros(dem.shape,'i4')
        returns={}
        for code in codes.split():
            key='cloud'+code
            source=sources[key]
            path=cache/source['file']
            compare(path,source)
            entry=accumulate(path,bounds,count,upper)
            if entry['read']!=meta['returns'][key]['read']:raise ValueError(key)
            returns[key]=entry
        values=supported(count,upper,dem)
        file=output/(name+'.tif')
        profile.update(dtype='uint8',nodata=NODATA,compress='deflate',predictor=2)
        with rio.open(file,'w',**profile) as im:
            im.scales=(PITCH,)
            im.write(values,1)
        live=values[values!=NODATA]
        metric=np.percentile(live,[50,75,90,95,99])*PITCH
        inventory[name]=dict(bounds=bounds,pitch=1,scale=PITCH,sha256=digest(file),
            ground_sha256=digest(rock),returns=returns,valid_m2=len(live),
            over_3m_m2=int(np.count_nonzero(live>12)),
            p50_75_90_95_99=metric.round(3).tolist())
        print(name,len(live),metric,flush=True)
    write(output/'rim.json',inventory)


if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    cli.add_argument('output',type=Path)
    args=cli.parse_args()
    dst=args.output.resolve()
    if dst==ROOT or ROOT in dst.parents or (dst.exists() and any(dst.iterdir())):
        cli.error('Use an empty directory outside the checkout.')
    reduce(args.cache,dst)
