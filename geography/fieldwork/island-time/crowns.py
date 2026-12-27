"""Heights of non-ground features, derived separately from drivable terrain.

Keep classified ground and the upper envelope at one metre. This gives us
the reach of canopy and the scale of the Hilo skyline without interpreting
every return as a tree or a building. No addresses or parcel records.
"""
import argparse
from pathlib import Path

import laspy
import numpy as np
import rasterio as rio
from scipy.ndimage import distance_transform_edt

from paths import ROOT, read, write, digest
from restore import compare

# NAD83 / UTM 5N. Published PA11 horizontal coordinates are used at metre
# precision. Ground and top come from the same tile, so vertical offsets cancel.
AREAS={
    'Waiakea':([281000,2181500,284000,2183000],
               '810820 820820 825820 830815 830820 830825 835815 835820 835825'),
    'Honomu':([278000,2198000,279000,2199000],'780980')
}
EMPTY=255


def tile(path):
    cloud=laspy.read(path)
    cls=np.asarray(cloud.classification)
    # Class 1 unclassified includes roofs; 2 ground; 5 high vegetation;
    # 6 building; 17 bridge. Drop noise, water and withheld points.
    valid=np.isin(cls,[1,2,5,6,17]) & ~np.asarray(cloud.withheld,dtype=bool)
    xyz=cloud.xyz[valid]
    x,n=np.floor(xyz[:,:2]).astype('i').T
    x0,n0=x.min(),n.max()+1
    x=x-x0
    z=n0-n-1
    size=(z.max()+1,x.max()+1)
    if max(size)>1001:raise ValueError(path.name+' unexpected tile extent')
    upper=np.full(size,-np.inf,'f')
    lower=np.full(size,np.inf,'f')
    np.maximum.at(upper,(z,x),xyz[:,2])
    ground=cls[valid]==2
    np.minimum.at(lower,(z[ground],x[ground]),xyz[ground,2])
    if not ground.any():raise ValueError(path.name+' no ground returns')
    distance,idx=distance_transform_edt(~np.isfinite(lower),return_indices=True)
    delta=upper-lower[tuple(idx)]
    measured=(distance<35)&np.isfinite(delta)
    # Store quarter metres. Missing is distinct from a measured open lawn.
    top=np.where(measured,np.clip(np.rint(delta*4),0,254),EMPTY).astype('u1')
    return (int(x0),int(n0)),top,int(valid.sum()),int(ground.sum())


def shore(path):
    """Inspect the tiny platform independently of the canopy maximum.

    Two survey windows fit within one broad clump of upper returns.
    Compute sample quantiles rather than taking a single tall point for
    the height of either step. These are absolute elevations in the tile.
    """
    points=laspy.read(path)
    keep=~np.asarray(points.withheld,dtype=bool)
    keep&=np.isin(np.asarray(points.classification),[1,2,5,6,17])
    x,n,y=points.xyz[keep].T
    values={}
    for name,e,north in [('lower',283249.8,2182957.4),('upper',283250.36,2182953.46)]:
        inside=(abs(x-e)<.58)&(abs(n-north)<.58)
        v=y[inside]
        if len(v)<10:raise ValueError('No tower profile')
        values[name]=dict(center=[e,north],half_width_m=.58,count=len(v),
                          p25_50_75_m=np.percentile(v,[25,50,75]).round(3).tolist())
    return dict(tile='cloud830825',levels=values)


def reduce(cache,directory):
    directory.mkdir(parents=True,exist_ok=True)
    sources=read('data/register.json')
    index={}
    for area,(bounds,names) in AREAS.items():
        x0,n1,x1,n0=bounds
        out=np.full((n0-n1,x1-x0),EMPTY,'u1')
        totals={}
        for name in names.split():
            key='cloud'+name
            spec=sources[key]
            path=cache/spec['file']
            compare(path,spec)
            (x,n),values,total,ground=tile(path)
            dx,dz=x-x0,n0-n
            if dx<0 or dz<0 or dx+values.shape[1]>x1-x0 or dz+values.shape[0]>n0-n1:
                raise ValueError(key+' outside window')
            cell=out[dz:dz+len(values),dx:dx+values.shape[1]]
            if (cell!=EMPTY).any():raise ValueError(key+' overlaps')
            np.copyto(cell,values)
            totals[key]=dict(used=total,ground=ground)
        dst=directory/(area+'.tif')
        with rio.open(dst,'w',driver='GTiff',width=x1-x0,height=n0-n1,count=1,
                      dtype='uint8',transform=rio.transform.from_origin(x0,n0,1,1),
                      crs='EPSG:26905',compress='deflate',nodata=EMPTY) as f:
            f.scales=(.25,)
            f.write(out,1)
        index[area]=dict(bounds=bounds,sha256=digest(dst),pitch=1,scale=.25,
                         valid_m2=int((out!=EMPTY).sum()),returns=totals)
        print(area,index[area]['valid_m2'],'measured cells')
    write(directory/'heights.json',index)
    write(directory/'east-shore.json',shore(cache/sources['cloud830825']['file']))


if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    cli.add_argument('output',type=Path)
    args=cli.parse_args()
    path=args.output.resolve()
    if path==ROOT or ROOT in path.parents or (path.exists() and any(path.iterdir())):
        cli.error('Use an empty directory outside the checkout.')
    reduce(args.cache,path)
