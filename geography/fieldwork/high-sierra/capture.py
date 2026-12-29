"""USGS 3DEP field posts in NAD83 / UTM 11N and NAVD88 metres.
Local elevations and the broad skyline stay absolute in the survey.
Signed corridor deltas use a different vertical origin for each park.
"""
from pathlib import Path
import argparse
import numpy as np
import rasterio as rio
from rasterio.transform import from_origin
from rasterio.features import rasterize
from rasterio.warp import reproject,Resampling
import shapely as sh
from inventory import record
from paths import DATA,TERRAIN,ORIGINS,LOCAL,COVER,OUTER,ZONE,CRS,digest,routes,write,read

BROAD={'seq':['n37w119','n37w120'],'kin':['n37w119'],'val':['n38w120'],'tio':['n38w120','n39w120']}
NEAR={'seq':['x33y405','x34y405','x34y406'],'kin':['x34y408','x35y408'],
      'val':['x26y418','x27y418','x26y419','x27y419'],'tio':['x28y420','x29y420','x30y420d','x30y420','x30y421d','x30y421']}
FILES={k:k+'.tif' for area in BROAD.values() for k in area}
for k in [i for keys in NEAR.values() for i in keys]:
    study='YosemiteNP_2019_D19' if k in ['x26y418','x27y418','x26y419','x27y419','x28y420','x29y420','x30y420d','x30y421d'] else 'SierraNevada_B22'
    FILES[k]='USGS_1M_11_'+k.rstrip('d')+'_CA_'+study+'.tif'
# Capture the full rock faces, meadow floors and water edges where they
# extend beyond the route radius. These are neither roads nor race shortcuts.
EXTRA={
 'seq':[(341560,4045520,342446,4046650),(343110,4046660,344115,4047840),
        (342970,4049500,343621,4050330),(341185,4047710,342068,4048730)],
 'kin':[(348554,4073780,349720,4074460),(349532,4072480,351987,4073050),
        (351800,4071650,354995,4072692),(355001,4071590,356378,4072905),
        (356320,4072460,359198,4073944)],
 'tio':[(289064,4194100,291420,4195530),(291196,4194100,293134,4195350),
        (293056,4194660,294480,4196500),(299029,4194400,300450,4195505),
        (300400,4195110,302638,4198856),(300188,4198710,302625,4200550)],
 'val':[(270506,4179400,273486,4181600)],
}

def location(area,bounds,pitch):
    left,top,right,bottom=bounds
    e,n,_=ORIGINS[area]
    transform=from_origin(e+left-pitch/2,n-top+pitch/2,pitch,pitch)
    return ((bottom-top)//pitch+1,(right-left)//pitch+1),transform

def source(cache,k):return cache/FILES[k]

def sample(cache,area,layer,bounds,pitch):
    shape,transform=location(area,bounds,pitch)
    field=np.full(shape,-32768,'f4')
    sources={}
    for k in (NEAR if layer=='corridor' else BROAD)[area]:
        part=np.full(shape,-32768,'f4')
        with rio.open(source(cache,k)) as ds:
            reproject(rio.band(ds,1),part,dst_transform=transform,dst_crs=CRS[area],
                      dst_nodata=-32768,src_nodata=ds.nodata,resampling=Resampling.bilinear,
                      warp_mem_limit=64,num_threads=2)
        covered=(part>-300)&np.isfinite(part)
        overlap=covered&(field>-32768)
        if covered.any():
            dz=part[overlap]-field[overlap]
            sources[k]=dict(posts=int(covered.sum()),overlap=len(dz),
                 p05_p50_p95_m=np.percentile(dz,[5,50,95]).round(3).tolist() if len(dz) else None)
            field[covered]=part[covered]
    return field,transform,sources

def wide(cache,area,layer):
    bounds,pitch=(OUTER[area],32) if layer=='skyline' else (LOCAL[area],16)
    field,transform,sources=sample(cache,area,layer,bounds,pitch)
    good=field>-32768
    assert good.any()
    posts=np.where(good,np.rint(field*8),-32768)
    assert posts.max()<48000 and posts[good].min()>-32768
    # Absolute heights above 4,095.875 m must stay positive on the high peaks.
    path=TERRAIN/f'{area}-{layer}.tif'
    with rio.open(path,'w',driver='GTiff',width=posts.shape[1],height=posts.shape[0],count=1,dtype='int32',
                  crs=CRS[area],transform=transform,nodata=-32768,compress='DEFLATE',predictor=2,
                  tiled=True,blockxsize=256,blockysize=256) as ds:
        ds.scales=(.125,)
        ds.write(posts.astype('<i4'),1)
    return dict(file=path.name,bounds=bounds,shape=posts.shape,pitch=pitch,source=sources,voids=int((~good).sum()),
                range_m=[float(field[good].min()),float(field.max())],bytes=path.stat().st_size,sha256=digest(path))

def areas(area):
    left,top,right,bottom=COVER[area]
    e,n,_=ORIGINS[area]
    mask=((bottom-top)//128,(right-left)//128)
    transform=from_origin(e+left,n-top,128,128)
    objects=[g.buffer(165 if k in ('generals','front','grove','grade','canyon','pass','north','lake') else 80,quad_segs=4)
             for k,g in routes().items() if ZONE[k]==area]+[sh.box(*b) for b in EXTRA[area]]
    j,i=np.nonzero(rasterize(objects,out_shape=mask,transform=transform,all_touched=True,dtype='uint8'))
    return np.c_[i*128+left,j*128+top].astype('<i4')

def corridor(cache,area):
    # Reproject once, then address every shared edge from the identical grid.
    pos=areas(area)
    lo=pos.min(0);hi=pos.max(0)+128
    field,_,sources=sample(cache,area,'corridor',[*lo,*hi],2)
    x,z=((pos-lo)//2).T
    ix=np.arange(65)
    h=field[z[:,None,None]+ix[None,:,None],x[:,None,None]+ix[None,None,:]]
    void=h==-32768
    h=np.where(void,-32768,np.rint((h-ORIGINS[area][2])*16))
    assert h.max()<32768 and h[~void].min()>-32768
    path=TERRAIN/(area+'-corridor.npz')
    values=h.astype('<i2')
    values[:,:,1:]-=values[:,:,:-1].copy()
    np.savez_compressed(path,xz=pos,dy=values)
    return dict(file=path.name,pitch=2,shape=h.shape,voids=int(void.sum()),source=sources,
                sha256=digest(path),bytes=path.stat().st_size)

def main(cache,areas):
    TERRAIN.mkdir(exist_ok=True)
    for area in areas:
        reg={}
        for layer in ['regional','skyline']+(['corridor'] if NEAR[area] else []):
            q=corridor(cache,area) if layer=='corridor' else wide(cache,area,layer)
            reg[layer]=q
            print(area,layer,q['shape'],q['voids'],list(q['source']),q['bytes'],flush=True)
        write(TERRAIN/(area+'.json'),reg)
    keys={k for k,name in FILES.items() if (cache/name).is_file()}
    if len(keys)!=len(FILES):
        print('Outstanding',sorted(FILES.keys()-keys))
    else:
        write(DATA/'elevation.json',{k:record(cache,name,'USGS 3DEP / National Elevation Dataset')
              for k,name in FILES.items()})
if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    cli.add_argument('--area',nargs='+',choices=list(ORIGINS))
    args=cli.parse_args()
    main(args.cache.resolve(),args.area or list(ORIGINS))
