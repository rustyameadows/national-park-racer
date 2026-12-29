"""Regional elevation, continuous water crossing and independent roadway heights.

All rasters store a height in metres above NAVD88 at a grid post. Missing data
remain distinct from a measured zero. Priority runs coarse to fine. The Puget
Sound legacy one-ninth arc-second layers are distinct from the one-metre survey.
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
from paths import DATA,TERRAIN,ORIGINS,LOCAL,OUTER,ZONE,CRS,digest,routes,write,read

BROAD={'dia':['n49w121','n49w122'],'hoh':['n48w124','n48w125'],
       'pas':['n49w123','n49w124','n48w123','n48w124'],'pra':['n49w123','n49w124','n48w124','n48w123'],
       'sea':['n49w123','n49w124','n48w124','n48w123']}
FILES={k:k+'.tif' for area in BROAD.values() for k in area}
FILES.update({tile:f'USGS_one_meter_{tile}_WA_Western_North_2016.tif'
              for tile in ['x63y540','x64y540','x52y537']})
FILES.update({tile:f'USGS_one_meter_{tile}_WA_Olympic_Peninsula_2013.tif'
              for tile in ['x42y531','x43y531']})
FILES.update(island='ned19_n48x50_w122x75_wa_puget_sound_2000.zip',
             fidalgo='ned19_n48x50_w122x75_wa_northpugetsound_2006.zip',
             prairie='ned19_n48x25_w122x75_wa_puget_sound_2000.zip')
NEAR={'dia':['x63y540','x64y540'],'pas':['island','fidalgo','x52y537'],
      'pra':['prairie'],'hoh':['x42y531','x43y531'],'sea':[]}
EXTRA={'dia':[(638800,5394020,640560,5397110),(636720,5396900,638450,5398000)],
       'pas':[(524680,5359950,526920,5363040)],
       'pra':[(520620,5336580,523575,5339650),(523220,5333010,524630,5335030)],
       'hoh':[(429880,5300940,430730,5302050)],'sea':[]}

def location(area,bounds,pitch):
    left,top,right,bottom=bounds
    e,n,_=ORIGINS[area]
    transform=from_origin(e+left-pitch/2,n-top+pitch/2,pitch,pitch)
    return ((bottom-top)//pitch+1,(right-left)//pitch+1),transform

def source(cache,k):
    name=FILES[k]
    return ('zip://'+str(cache/name)+'!'+name[:-4]+'.img') if name.endswith('.zip') else cache/name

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
    assert posts.max()<32768 and posts[good].min()>-32768
    path=TERRAIN/f'{area}-{layer}.tif'
    with rio.open(path,'w',driver='GTiff',width=posts.shape[1],height=posts.shape[0],count=1,dtype='int16',
                  crs=CRS[area],transform=transform,nodata=-32768,compress='DEFLATE',predictor=2,
                  tiled=True,blockxsize=256,blockysize=256) as ds:
        ds.scales=(.125,)
        ds.write(posts.astype('<i2'),1)
    return dict(file=path.name,bounds=bounds,shape=posts.shape,pitch=pitch,source=sources,voids=int((~good).sum()),
                range_m=[float(field[good].min()),float(field.max())],bytes=path.stat().st_size,sha256=digest(path))

def areas(area):
    left,top,right,bottom=LOCAL[area]
    e,n,_=ORIGINS[area]
    mask=((bottom-top)//128,(right-left)//128)
    transform=from_origin(e+left,n-top,128,128)
    objects=[g.buffer(165 if k in ('cascade','strait','landing','engle') else 80,quad_segs=4)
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
