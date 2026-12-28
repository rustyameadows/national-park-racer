"""North-up map layers for the four California studies, offline.

The 16 m grid and the Landsat scenes retain their own pixel centres.
The Explore panel layers the original aerial windows over the satellite
image. A strip of one complete NAIP mosaic covers both halves of Big Sur.
"""
import argparse
from pathlib import Path
import numpy as np
from PIL import Image
import rasterio as rio
from rasterio.windows import from_bounds
from paths import AREA, CRS, HERE, LOCAL, ORIGINS, read, digest, write
from heights import posts, fine, coarse


def pack(dest,name,rgb,bounds,pitch,sources):
    left,bottom,right,top=bounds
    h,w,channels=rgb.shape
    assert channels==3 and rgb.dtype==np.uint8
    assert w*pitch==right-left and h*pitch==top-bottom
    path=dest/(name+'.webp')
    Image.fromarray(rgb).save(path,quality=92,method=5)
    return dict(file=path.name,bounds=bounds,shape=[h,w],pitch=pitch,
                sources=sources,sha256=digest(path))


def check(root,record):
    path=HERE/root/record['file']
    if digest(path)!=record['sha256']:
        raise ValueError('Changed source '+str(path))
    return path


def shade(area):
    entry=read('terrain/grids.json')['areas'][area]['regional']
    src=check('terrain',entry)
    with rio.open(src) as ds:
        assert ds.res==(16,16) and ds.crs.to_epsg()==CRS[area]
        box=list(map(int,ds.bounds))
    z=posts(area,'regional')
    return light(z,16.),box,src


# A 16 m grid has only 38 samples across the grove circuit inset.
# Retain the 2 m heights, centred exactly on the corridor posts. Outside
# the sampled strip, blend into the 16 m relief over the last 24 m.
DETAIL={'red':(414016,4573824,384),'men':(430016,4352064,640)}

def detail(dest,area):
    from scipy.ndimage import distance_transform_edt
    entry=read('terrain/grids.json')['areas'][area]
    inputs=[check('terrain',entry[k]) for k in ('corridor','regional')]
    west,north,size=DETAIL[area]
    j,i=np.indices((size,size))
    coords=np.stack((west+i*2,north-j*2),axis=-1)
    z=fine(area,coords)
    ok=np.isfinite(z)
    assert ok.mean()>.88
    if not ok.all():
        wide=coarse(area,coords)
        weight=np.minimum(distance_transform_edt(ok)/12.,1.)
        z=wide+(np.where(ok,z,wide)-wide)*weight
    assert np.isfinite(z).all()
    box=[west-1,north+1-size*2,west-1+size*2,north+1]
    output=pack(dest,area+'-circuit',light(z,2.),box,2,[str(p.relative_to(HERE)) for p in inputs])
    return dict(output,regional_posts=int((~ok).sum()),blend_metres=24 if not ok.all() else 0)


def light(z,pitch):
    south,east=np.gradient(z,pitch)
    # Northwest light, with some local height in the grey value.
    normal=(.5*east+.5*south+.7071)/np.sqrt(1+east**2+south**2)
    lum=np.clip(162+199*(normal-.7071)+.036*(z-np.median(z)),27,242)
    lum[z<=.78]=104
    return np.repeat(lum.astype('u1')[:,:,None],3,axis=2)



def orbit(area,relief):
    scene=check('imagery',read('imagery/orbits.json')['fields'][area])
    with rio.open(scene) as ds:
        assert ds.res==(30,30) and ds.crs.to_epsg()==CRS[area]
        assert ds.descriptions[:3]==('red','green','blue')
        raw=np.moveaxis(ds.read([1,2,3]),0,2)
        box=list(map(int,ds.bounds))
    valid=raw.min(axis=2)>0
    # Match north-up 16 m terrain posts to the centres of the masked
    # satellite samples. Never duplicate a missing satellite observation.
    l,b,r,t=box
    x,y=ORIGINS[area][:2]
    u,v,U,V=LOCAL[area]
    assert l<=x+u and r>=x+U and t>=y-v and b<=y-V
    rows=np.rint((y-v-np.arange(t-15,b,-30))/16).astype(int)
    cols=np.rint((np.arange(l+15,r,30)-x-u)/16).astype(int)
    back=relief[np.ix_(rows.clip(0,len(relief)-1),cols.clip(0,relief.shape[1]-1))]
    reflect=raw.astype('f')*.0000275-.2
    color=np.rint(np.sqrt(np.clip(reflect/.32,0,1))*255).astype('u1')
    color[~valid]=back[~valid]
    return color,box,scene,int((~valid).sum())


def highway(dest):
    # A single 4 m photographic grid for a race 10.4 km long. Retain
    # the brightness change between flights over the open Pacific.
    record=read('imagery/register.json')['sheets']['sur-region']
    sheet=check('imagery',record)
    # Leave room in the square trip inset for the start and finish markers.
    box=[595400,4016700,605480,4029900]
    with rio.open(sheet) as ds:
        assert ds.res==(4,4) and ds.crs.to_epsg()==CRS['sur']
        window=from_bounds(*box,transform=ds.transform)
        rgb=np.moveaxis(ds.read([1,2,3],window=window),0,2)
        assert (rgb.max(axis=2)>0).all()
    return pack(dest,'sur-highway',rgb,box,4,[str(sheet.relative_to(HERE))])


def generate(dest):
    dest.mkdir(exist_ok=True,parents=True)
    layers={}
    for area in AREA.values():
        source,bounds,dem=shade(area)
        key=area+'-relief'
        layers[key]=pack(dest,key,source,bounds,16,[str(dem.relative_to(HERE))])
        rgb,box,scene,masked=orbit(area,source)
        key=area+'-wide'
        layers[key]=pack(dest,key,rgb,box,30,[str(p.relative_to(HERE)) for p in [scene,dem]])
        layers[key]['masked']=masked
        print(area,box,masked,flush=True)
    layers['sur-highway']=highway(dest)
    for area in DETAIL:
        layers[area+'-circuit']=detail(dest,area)
    write(dest/'layers.json',layers)


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out',type=Path,default=HERE/'maps')
    generate(parser.parse_args().out)
