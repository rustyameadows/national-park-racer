"""Align 3DEP grids to identical field, contact and camera frames.

The field and horizon retain 1/3 arc-second bare-earth heights. Detail uses
one-metre tiles at 2 m spacing. Never smooth or fill this source record.
"""
from pathlib import Path
import argparse
import numpy as np
import rasterio as rio
from rasterio.features import rasterize
from rasterio.transform import from_origin
from rasterio.warp import reproject, Resampling
from scipy.ndimage import map_coordinates
import shapely as sh

from inventory import record
from paths import DATA, TERRAIN, LOCAL, OUTER, ORIGINS, ZONE, digest, read, routes, write

NED=['n36w112','n36w113','n37w112','n37w113']
TILES={'walnut':['w45390'],
       'loop':['w44392','w45392','w46392','c45394','c46392','c46393','c46394',
               'd45394','d46393','d46394'],
       'rim':['v41399','d41399','d42399','g40399','g40400','g41399','g42399']}
# Additional cliffs and overlook views where approach buffers miss the subject.
SHELVES={'walnut':[(452930,3891400,454400,3892720)],
         'loop':[(452040,3912710,453800,3913830),(453090,3913110,455400,3915400),
                 (455060,3913930,455830,3914680),(465140,3930700,465960,3931930)],
         'rim':[(403640,3985430,404500,3987000),(410500,3983680,411700,3984730),
                (416380,3984500,417480,3985480),(422700,3987230,424080,3988840),
                (424740,3988250,425920,3989550)]}

def location(area,bounds,pitch):
    left,top,right,bottom=bounds
    e,n,_=ORIGINS[area]
    transform=from_origin(e+left-pitch/2,n-top+pitch/2,pitch,pitch)
    return ((bottom-top)//pitch+1,(right-left)//pitch+1),transform

def wide(cache,area,layer):
    bounds,pitch=(OUTER[area],32) if layer=='skyline' else (LOCAL[area],16)
    shape,transform=location(area,bounds,pitch)
    field=np.full(shape,-32768,'f4')
    sources=[]
    for k in NED:
        before=np.count_nonzero(field>-32768)
        with rio.open(cache/(k+'.tif')) as ds:
            reproject(rio.band(ds,1),field,dst_transform=transform,dst_crs=26912,
                      dst_nodata=-32768,init_dest_nodata=False,resampling=Resampling.bilinear,
                      warp_mem_limit=128,num_threads=3)
        if np.count_nonzero(field>-32768)>before:sources.append(k)
    offset=ORIGINS[area][2]
    posts=np.rint((field-offset)*16)
    print(area,layer,shape,sources,np.min(field),np.max(field),flush=True)
    assert posts.max()<32768 and posts.min()>-32768
    path=TERRAIN/(area+'-'+layer+'.tif')
    with rio.open(path,'w',driver='GTiff',width=shape[1],height=shape[0],count=1,dtype='int16',
                  crs=26912,transform=transform,compress='DEFLATE',predictor=2,tiled=True,blockxsize=256,blockysize=256) as ds:
        ds.scales=(.0625,);ds.offsets=(float(offset),)
        ds.write(posts.astype('<i2'),1)
    return dict(file=path.name,bounds=bounds,shape=shape,pitch=pitch,source=sources,
                range_m=[float(field.min()),float(field.max())],bytes=path.stat().st_size,sha256=digest(path))

def areas(area):
    """Uniform 128 m pages. Include the same post on both sides of each shared boundary."""
    left,top,right,bottom=LOCAL[area]
    e,n,_=ORIGINS[area]
    mask=((bottom-top)//128,(right-left)//128)
    transform=from_origin(e+left,n-top,128,128)
    objects=[g.buffer(119 if k in ('loop','drive','entrance') else 81,quad_segs=4)
             for k,g in routes().items() if ZONE[k]==area]+[sh.box(*b) for b in SHELVES[area]]
    used=rasterize(objects,out_shape=mask,transform=transform,all_touched=True,dtype='uint8')
    j,i=np.nonzero(used)
    return np.c_[i*128+left,j*128+top].astype('<i4')

def read_dem(path,east,north):
    with rio.open(path) as ds:
        assert ds.crs.to_epsg()==26912 and ds.res==(1.,1.)
        u=east-ds.bounds.left-.5;v=ds.bounds.top-north-.5
        assert u.min()>=0 and u.max()<ds.width-1 and v.min()>=0 and v.max()<ds.height-1
        x,y=int(u.min()),int(v.min())
        data=ds.read(1,window=rio.windows.Window(x,y,int(u.max())-x+2,int(v.max())-y+2),masked=True).filled(np.nan)
        data[data<-1000]=np.nan
        return map_coordinates(data,[v-y,u-x],order=1,mode='nearest')

def corridor(cache,area):
    pos=areas(area)
    e,n,h=ORIGINS[area]
    y=np.full((len(pos),65,65),np.nan,'f4')
    u,v=np.meshgrid(np.arange(0,129,2),np.arange(0,129,2))
    sources={}
    for key in TILES[area]:
        x0=int(key[1:3])*10000-e;z0=n-int(key[3:])*10000
        take=np.flatnonzero((pos[:,0]<x0+10000)&(pos[:,0]+128>=x0)&(pos[:,1]<z0+10000)&(pos[:,1]+128>=z0))
        if not len(take):continue
        X=pos[take,0,None,None]+u
        Z=pos[take,1,None,None]+v
        test=(X>=x0)&(X<x0+10000)&(Z>=z0)&(Z<z0+10000)
        part=y[take]
        sample=read_dem(cache/(key+'.tif'),X[test]+e,n-Z[test])
        count=int(np.isfinite(sample).sum())
        if not count:
            print('empty',key,flush=True)
            continue
        overlap=sample-part[test]
        part[test]=np.where(np.isfinite(sample),sample,part[test])
        y[take]=part
        dif=overlap[np.isfinite(overlap)]
        sources[key]=dict(count=count,overlap=len(dif),
                          overlap_p05_p50_p95=np.percentile(dif,[5,50,95]).round(3).tolist() if len(dif) else None)
    assert np.nanmax(y)-h<2047 and np.nanmin(y)-h>-2047
    values=np.where(np.isnan(y),-32768,np.rint((y-h)*16)).astype('<i2')
    path=TERRAIN/(area+'-corridor.npz')
    packed=values.copy()
    packed[:,:,1:]-=values[:,:,:-1]
    np.savez_compressed(path,xz=pos,dy=packed)
    voids=int(np.isnan(y).sum())
    print(area,len(pos),'pages',list(sources),voids,'void posts',flush=True)
    return dict(file=path.name,pitch=2,shape=list(y.shape),voids=voids,source=sources,
                sha256=digest(path),bytes=path.stat().st_size)

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('cache',type=Path)
    p.add_argument('--area',choices=list(ORIGINS),nargs='+')
    p.add_argument('--layer',choices=['regional','skyline','corridor','register'],nargs='+')
    a=p.parse_args()
    TERRAIN.mkdir(exist_ok=True)
    layers=a.layer or ['regional','skyline','corridor','register']
    for key in a.area or ORIGINS:
        for layer in layers:
            if layer=='register':continue
            result=corridor(a.cache,key) if layer=='corridor' else wide(a.cache,key,layer)
            write(a.cache/(key+'-'+layer+'.json'),result)
    if 'register' in layers:
        import json
        tables={k:{layer:json.loads((a.cache/(k+'-'+layer+'.json')).read_text())
                   for layer in ['regional','skyline','corridor']} for k in ORIGINS}
        used=sorted({s for area in tables.values() for data in area.values() for s in data['source']})
        records={k:record(a.cache,k+'.tif','USGS 3DEP • '+('1/3 arc-second' if k in NED else 'one metre')) for k in used}
        write(DATA/'elevation.json',records)
        write(TERRAIN/'grids.json',dict(crs='EPSG:26912',units='metres',vertical='NAVD88',datum=ORIGINS,areas=tables))

if __name__=='__main__':main()
