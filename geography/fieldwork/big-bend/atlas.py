"""Publish aligned Explore and route-study layers from the archived survey.

Run after orthos.py. UTM pixel edges coincide with the paper chart edges.
Blend no-data with monochrome relief, never with invented aerial detail.
"""
import argparse
import json
from pathlib import Path
from rasterio.transform import from_origin
from aerials import collect, tile, VIEWS, SOURCE, USE
import numpy as np
import rasterio as rio
from rasterio.enums import Resampling
from rasterio.transform import from_bounds
from rasterio.warp import reproject
from paths import HERE, ORIGIN, digest, write
from orthos import emit


def overview(cache):
    """Acquire a continuous chart background, independent of vegetation inputs."""
    cache.mkdir(exist_ok=True,parents=True)
    items=collect(cache)
    catalogue=json.loads((HERE/'imagery/register.json').read_text())['search']
    if digest(cache/'pc-naip.json')!=catalogue['sha256']:
        raise ValueError('Restore the registered NAIP catalogue before rendering the chart')
    left,top,right,bottom=json.loads((HERE/'terrain/grids.json').read_text())['regional']['bounds']
    east,north,_=ORIGIN
    bounds=[east+left,north-bottom,east+right,north-top]
    VIEWS['overview']=(bounds,8)
    sheet=tile(cache,items,'overview')
    used=sorted({row['item'] for row in sheet['windows']})
    register=dict(provider=SOURCE,usage=USE,items={k:items[k] for k in used},**sheet)
    path=HERE/'imagery/overview.json'
    if path.exists() and json.loads(path.read_text())!=register:
        raise ValueError('Overview changed. Review the new source mosaic separately.')
    write(path,register)
    return np.load(cache/'rgbn-overview.npy',mmap_mode='r')


def build(cache):
    maps=HERE/'maps'
    imagery=HERE/'imagery'
    terrain=HERE/'terrain'
    layers={}
    data=json.loads((imagery/'register.json').read_text())
    dem=json.loads((terrain/'grids.json').read_text())['regional']
    cover=data['cover']
    left,top,right,bottom=cover['bounds']
    e,n,_=ORIGIN
    assert dem['bounds']==cover['bounds']
    assert digest(terrain/dem['file'])==dem['sha256'] and digest(imagery/cover['file'])==cover['sha256']
    whole=[e+left,n-bottom,e+right,n-top]
    width,height=(right-left)//16,(bottom-top)//16
    with rio.open(terrain/dem['file']) as src:
        if src.crs.to_epsg()!=26913 or src.shape!=(height+1,width+1):
            raise ValueError(src.profile)
        ground=src.read(1).astype('f')/16+ORIGIN[2]
    # Derive east and south slope in each 16 m square from its four posts.
    a,b,c,d=ground[:-1,:-1],ground[:-1,1:],ground[1:,:-1],ground[1:,1:]
    dx=(b+d-a-c)/32
    dz=(c+d-a-b)/32
    shade=(.50*dx+.50*dz+.7071)/np.sqrt(1+dx*dx+dz*dz)
    grey=np.clip(116+132*(shade-.40)+.032*((a+b+c+d)*.25-800),47,249).astype('u1')
    backdrop=np.stack([grey]*3)

    def save(key,bounds,raster,source):
        path=maps/(key+'.webp')
        emit(raster,path,91)
        layers[key]=dict(file=path.name,bounds=bounds,shape=list(raster.shape[1:]),
                         source=source,bytes=path.stat().st_size,sha256=digest(path))
    save('relief',whole,backdrop,['terrain/'+dem['file']])
    natural=overview(cache)
    with rio.open(imagery/cover['file']) as src:
        assert src.crs.to_epsg()==26913 and src.shape==tuple(cover['shape'])
        # Cover pixels are centred on posts. Reproject to the exact cell
        # edges; cropping the extra row and column shifts the road 4 m.
        def window(key,bounds,step):
            w,s,u,v=bounds
            W,H=round((u-w)/step),round((v-s)/step)
            rgb=np.zeros((3,H,W),dtype='u1')
            grid=from_bounds(*bounds,W,H)
            reproject(natural[:3],rgb,src_transform=from_origin(whole[0],whole[3],8,8),
                      src_crs=26913,dst_transform=grid,dst_crs=26913,resampling=Resampling.average)
            # Prefer the detailed source windows where a survey exists.
            reproject(rio.band(src,[1,2,3]),rgb,dst_transform=grid,dst_crs=26913,init_dest_nodata=False,
                      src_nodata=0,dst_nodata=0,resampling=Resampling.average)
            missing=rgb[0]==0
            if missing.any():
                shade=np.empty((H,W),dtype='u1')
                reproject(grey,shade,src_transform=from_bounds(*whole,width,height),src_crs=26913,
                          dst_transform=grid,dst_crs=26913,resampling=Resampling.bilinear)
                rgb[:,missing]=shade[missing]
            save(key,bounds,rgb,['imagery/overview.json','imagery/'+cover['file'],'terrain/'+dem['file']])
            layers[key]['terrain_pixels']=int(missing.sum())
        window('aerial',whole,16)
        # Lines that extend beyond one detailed orthophoto.
        options=json.loads((HERE/'profiles/options.json').read_text())
        for code,rank in [('BOQU',2),('CHIS',1),('ROSS',1),('ELEN',2)]:
            xy=np.array(options[code][rank]['profile'])[:,1:3]
            bounds=np.r_[np.floor((xy.min(axis=0)-900)/8)*8,np.ceil((xy.max(axis=0)+900)/8)*8]
            window(code.lower()+'-'+str(rank+1),bounds.astype(int).tolist(),8)
    write(maps/'layers.json',layers)


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('cache',type=Path)
    build(parser.parse_args().cache)
