"""Keep selected NPS features, and derive the two broad height grids and fine corridor.
Run from the root. The read-only source cache never becomes an asset.
"""
import argparse
import json
from pathlib import Path

import numpy as np
import rasterio as rio
from rasterio.features import rasterize
from rasterio.transform import from_origin
from rasterio.warp import reproject, Resampling
from scipy.ndimage import map_coordinates, distance_transform_edt
import shapely as sh

from paths import DATA, HERE, ORIGIN, LINES, digest, line, project, read, write

TERRAIN=HERE/'terrain'
LOCAL=(-36864,-16384,36864,16384)
OUTER=(-65536,-45056,65536,45056)
TILES='63323 63324 64323 64324 64325 65323 65324 65325 66324 66325 67324 67325 68324 69323 69324 70324'.split()
SKY=['cop29104','cop29103','cop28104','cop28103']
NED=['n30w104','n30w103']
NAMES=[4094,14878,24024,34479,38874,45255,54826,111489,112529,126133,145984,146690,171843,178220,180714,187126,
       56555,116491,136002,176014,187396,217779,105401]
RIVER=[9032579,117774,116851]
SOURCES=['Tr31','Tr32','Tr34','Tr35','Tr37','Ge5','Ge7','Hy9']
CONTRIBUTORS={
    'Tr':'National Park Service / US Census via USGS National Transportation Dataset',
    'Ge':'USGS Board on Geographic Names, The National Map',
    'Hy':'USGS National Hydrography Dataset, high resolution',
    'co':'Copernicus DEM GLO-30, AWS public bucket',
    'n3':'USGS 3DEP seamless 1/3 arc second, 2022 current tiles',
    'd':'USGS 3DEP 1 m TX_WestTexas_2018_D19'
}
NOTICE='produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved'
USAGE='Public domain federal data. Keep contributor, edition and feature identifiers. No endorsement or current access assurance.'

def record(cache,k,ext):
    p=cache/(k+'.'+ext)
    provider=CONTRIBUTORS['d' if k.startswith('d') else k[:2]]
    return dict(url=(cache/(k+'.url')).read_text().strip(),file=p.name,bytes=p.stat().st_size,sha256=digest(p),
                accessed='2026-12-27',provider=provider,usage=NOTICE if k.startswith('cop') else USAGE)

def features(cache):
    result={};reg={}
    ids={abs(i) for parts in LINES.values() for i in parts}|set(NAMES+RIVER)
    for k in SOURCES:
        src=json.loads((cache/(k+'.json')).read_text())
        chosen=[]
        for f in src['features']:
            props={k.lower():v for k,v in f['properties'].items() if v is not None}
            oid=props['objectid']
            if oid not in ids:continue
            if oid in result:raise ValueError('ambiguous ID '+str(oid))
            f['properties']=dict(source=k,**props)
            f['id']=oid
            result[oid]=f
            chosen.append(oid)
        if not chosen:continue
        reg[k]=dict(record(cache,k,'json'),kind='vector',crs='EPSG:4326',selection=sorted(chosen))
    if not ids==set(result):raise ValueError(ids-set(result))
    write(DATA/'features.geojson',dict(type='FeatureCollection',features=[result[k] for k in sorted(result)]))
    write(DATA/'vectors.json',reg)
    parts={k:project(f) for k,f in result.items()}
    assembly={}
    for name,seq in LINES.items():
        g,gaps=line(parts,seq)
        internal=[]
        for i in range(1,len(seq)):
            a=np.array(parts[abs(seq[i-1])].coords)[::np.sign(seq[i-1])]
            b=np.array(parts[abs(seq[i])].coords)[::np.sign(seq[i])]
            u=a[-1]-a[-2];v=b[1]-b[0]
            internal.append(round(float(np.degrees(np.arccos(np.clip(u@v/np.linalg.norm(u)/np.linalg.norm(v),-1,1)))),2))
        assembly[name]=dict(ids=seq,metres=round(g.length,3),start=list(g.coords[0]),end=list(g.coords[-1]),
                             gap_m=np.round(gaps,4).tolist(),angle_deg=internal,simple=g.is_simple,ring=g.is_ring)
        if max(gaps or [0])>.10 or max(internal or [0])>=130 or not g.is_simple:
            print('Review',name,assembly[name],flush=True)
    write(DATA/'assembly.json',assembly)
    print(len(result),'features',len(assembly),'paths',flush=True)

def projected():
    return {f['id']:project(f) for f in read('data/features.geojson')['features']}

def routes():
    f=projected()
    return {name:line(f,seq)[0] for name,seq in LINES.items()}

def location(bounds,pitch):
    left,top,right,bottom=bounds
    cols=(right-left)//pitch+1
    rows=(bottom-top)//pitch+1
    transform=from_origin(ORIGIN[0]+left-pitch/2,ORIGIN[1]-top+pitch/2,pitch,pitch)
    return (rows,cols),transform

def broad(cache,bounds,pitch,key):
    """Height posts are cell centres. Keep Mexican skyline and US ground distinct."""
    shape,transform=location(bounds,pitch)
    def sample(keys):
        a=np.full(shape,-32768,'f4')
        for k in keys:
            with rio.open(cache/(k+'.tif')) as ds:
                reproject(rio.band(ds,1),a,dst_transform=transform,dst_crs=26913,
                          dst_nodata=-32768,init_dest_nodata=False,resampling=Resampling.bilinear,
                          warp_mem_limit=128,num_threads=3)
        return a
    globe=sample(SKY)
    if globe.min()<0:raise ValueError('GLO-30 window incomplete')
    us=sample(NED)
    valid=us>0
    # Inspect where the surfaces meet, without treating the datums as interchangeable.
    # Keep valid US cells to the edge. On adjacent non-US posts taper the
    # difference at the last point over a narrow strip. Never move the road.
    edge=valid & (distance_transform_edt(valid)<=max(2,64/pitch)) if not valid.all() else ~valid
    delta=us[edge]-globe[edge]
    dist,index=distance_transform_edt(~valid,return_indices=True)
    a=globe+np.clip((us[tuple(index)]-globe[tuple(index)]),-5,5)*np.clip(1-dist*pitch/128.,0,1)
    a[valid]=us[valid]
    posts=np.rint((a-ORIGIN[2])*16)
    assert posts.max()<32768 and posts.min()>-32768
    path=TERRAIN/(key+'.tif')
    path.parent.mkdir(exist_ok=True)
    with rio.open(path,'w',driver='GTiff',width=shape[1],height=shape[0],count=1,dtype='int16',
                  crs=26913,transform=transform,compress='DEFLATE',predictor=2,tiled=True,blockxsize=256,blockysize=256) as ds:
        ds.scales=(.0625,);ds.offsets=(float(ORIGIN[2]),)
        ds.write(posts.astype('<i2'),1)
    spec=dict(file=path.name,bounds=bounds,shape=shape,pitch=pitch,source=NED if valid.all() else SKY+NED,usgs=int(valid.sum()),other=int((~valid).sum()),
              range_m=[float(a.min()),float(a.max())],edge_m_p05_p50_p95=np.percentile(delta,[5,50,95]).round(3).tolist() if len(delta) else None,
              bytes=path.stat().st_size,sha256=digest(path))
    print(key,spec,flush=True)
    return spec

def detail_sites():
    """128 m squares at two-metre spacing with common edge posts."""
    left,top,right,bottom=LOCAL
    mask=( (bottom-top)//128,(right-left)//128 )
    transform=from_origin(ORIGIN[0]+left,ORIGIN[1]-top,128,128)
    areas=[]
    for name,g in routes().items():
        # A few inland hike lines reverse in the inventory. Preserve the survey
        # but do not grade or race the unselected extensions.
        if name in ('riverSpur',):continue
        if name in ('boquillas','santa','chisos'):radius=122
        elif name in ('old','west','village','ross'):radius=65
        else:radius=55
        areas.append(g.buffer(radius,quad_segs=4))
    areas+=[sh.box(*b) for b in [
        (634240,3226500,636200,3228100),(701150,3230850,703250,3232960),(657360,3232500,658180,3233230),
        (664390,3238610,665560,3240100),(664880,3239200,666780,3240200),(696230,3231500,697300,3232760),
        (646760,3224920,647660,3226020),(652000,3227060,652320,3227740),(636080,3225150,636850,3226500)]]
    used=rasterize(areas,out_shape=mask,transform=transform,all_touched=True,dtype='uint8')
    j,i=np.nonzero(used)
    return np.c_[i*128+left,j*128+top].astype('<i4')

class Tiles:
    """Sample each ground tile once per pass. The acquisition includes a six metre collar."""
    def __init__(self,cache):self.cache=cache

    def height(self,key,east,north):
        with rio.open(self.cache/('d'+key+'.tif')) as ds:
            assert ds.crs.to_epsg()==26913 and ds.res==(1.,1.)
            u=east-ds.bounds.left-.5; v=ds.bounds.top-north-.5
            assert u.min()>=0 and u.max()<ds.width-1 and v.min()>=0 and v.max()<ds.height-1
            x,y=int(u.min()),int(v.min())
            data=ds.read(1,window=rio.windows.Window(x,y,int(u.max())-x+2,int(v.max())-y+2))
            data[data<-1000]=np.nan
            return map_coordinates(data,[v-y,u-x],order=1,mode='nearest')

def fine(cache):
    pos=detail_sites()
    y=np.full((len(pos),65,65),np.nan,'f4')
    u,v=np.meshgrid(np.arange(0,129,2),np.arange(0,129,2))
    ds=Tiles(cache);sources=[]
    for key in TILES:
        x0=int(key[:2])*10000-ORIGIN[0];z0=ORIGIN[1]-int(key[2:])*10000
        take=np.flatnonzero((pos[:,0]<x0+10000)&(pos[:,0]+128>=x0)&(pos[:,1]<z0+10000)&(pos[:,1]+128>=z0))
        if not len(take):continue
        sources.append('d'+key)
        X=pos[take,0,None,None]+u
        Z=pos[take,1,None,None]+v
        test=(X>=x0)&(X<x0+10000)&(Z>=z0)&(Z<z0+10000)
        part=y[take]
        part[test]=ds.height(key,X[test]+ORIGIN[0],ORIGIN[1]-Z[test])
        y[take]=part
        print(key,len(take),'pages',flush=True)
    # Preserve void cells as voids. Fills are decisions made during export.
    assert np.nanmax(y)-ORIGIN[2]<2047
    values=np.where(np.isnan(y),-32768,np.rint((y-ORIGIN[2])*16)).astype('<i2')
    path=TERRAIN/'corridor.npz'
    path.parent.mkdir(exist_ok=True)
    # Storing page deltas instead of floats keeps the source portable.
    packed=values.copy()
    packed[:,:,1:]-=values[:,:,:-1]
    np.savez_compressed(path,xz=pos,dy=packed)
    return dict(file=path.name,pitch=2,shape=list(y.shape),voids=int(np.isnan(y).sum()),source=sources,
                sha256=digest(path),bytes=path.stat().st_size)

def main():
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    cli.add_argument('--only',nargs='+',choices=['vectors','terrain','corridor','register'])
    args=cli.parse_args()
    groups=args.only or ['vectors','terrain','corridor','register']
    cache=args.cache
    if 'vectors' in groups:features(cache)
    if 'terrain' in groups:
        for key,bounds,pitch in [('regional',LOCAL,16),('skyline',OUTER,32)]:
            write(cache/(key+'.json'),broad(cache,bounds,pitch,key))
    if 'corridor' in groups:write(cache/'corridor.json',fine(cache))
    if 'register' in groups:
        reg={}
        for k in SKY+NED+['d'+i for i in TILES]:
            with rio.open(cache/(k+'.tif')) as ds:
                reg[k]=dict(record(cache,k,'tif'),crs=str(ds.crs),bounds=list(ds.bounds),shape=list(ds.shape),
                            units='metres',vertical='EGM2008 (surface)' if k in SKY else 'NAVD88 (ground)',
                            pitch=ds.res[0],nodata=ds.nodata)
        write(DATA/'elevation.json',reg)
        write(TERRAIN/'grids.json',{k:json.loads((cache/(k+'.json')).read_text()) for k in ['regional','skyline','corridor']})

if __name__=='__main__':main()
