"""Short exposed forest, ʻōhiʻa and taller crowns at Kīlauea's crater rims.

An upper return is not a botanical identification. Ask for neighbouring
support before growing a crown. Place stems deterministically inside that
cover and keep scrub on the pit, lava pioneers and clearings independent.
"""
from functools import lru_cache

import numpy as np
import rasterio as rio
from scipy.ndimage import gaussian_filter, median_filter, map_coordinates

from voyage import FIELD, FRAME, read, smooth
from paths import digest
from geometry import place
from forest import tint
from pit import CENTER, grade
from volcanic import AREAS

# Upper-left texel of a 2 m shelf in the spare L of the 2560² relief atlas.
SLOTS={'Iki':(1760,1808),'Puhimau':(2296,1808)}
COOL=['384432','414e35','445637','474932','374333','404a38','3e5739','59603d']
OLIVE=['544f37','485035','475737','454636','575838','495637','3e4a2e','4f5339']


def coords(name):
    w,s,e,n=AREAS[name][0]
    x,z,_=FRAME['HAVO']
    return w-x,z-n,e-x,z-s


def signed(pts,name):
    x,z=pts.T
    a,b,c,d=coords(name)
    return np.minimum(np.minimum(x-a,c-x),np.minimum(z-b,d-z))


def belt(name,pts):
    weight=smooth(.5,28.,signed(pts,name))
    if name=='Puhimau':
        weight*=smooth(136.,183.,np.linalg.norm(pts-CENTER,axis=1))
    return weight


@lru_cache
def names():
    survey=read('canopy/rim.json')
    if set(survey)!=set(SLOTS):raise ValueError('Incomplete rim canopy')
    return tuple(survey)


@lru_cache
def heights(name):
    path=FIELD/'canopy'/(name+'.tif')
    r=read('canopy/rim.json')[name]
    if (r['sha256']!=digest(path) or r['bounds']!=AREAS[name][0]
            or r['ground_sha256']!=read('terrain/local/surfaces.json')[name]['sha256']):
        raise ValueError(name+' canopy and bare earth differ')
    with rio.open(path) as im:
        if (im.scales!=(.25,) or im.nodata!=255 or im.res!=(1.,1.) or
                list(im.bounds)!=r['bounds'] or im.crs.to_epsg()!=26905):
            raise ValueError(name+' canopy registration')
        u=im.read(1)
    # No growth over gaps. A few isolated tall returns on a sharp break in
    # slope do not have the width of a tree.
    live=u!=255
    v=np.where(live,u*.25,0.).astype('f')
    shaft=median_filter(v,3)
    h=gaussian_filter(.72*shaft+.28*np.minimum(v,shaft+1.73),.79)
    weight=gaussian_filter((shaft>2.17).astype('f'),1.36)
    return h*live,weight


def carpet(out):
    for name in names():
        h,weight=heights(name)
        # The far silhouette needs the same negative shape as the mesh.
        # Store the broad cover and a finer texture for sheltered gullies.
        depth=gaussian_filter(h,5.3)
        tone=(h-depth)*.081+.5
        block=np.stack([weight,h/18.,tone,gaussian_filter(weight,4.2)],axis=2)
        m,n=h.shape[0]//2,h.shape[1]//2
        pixels=block.reshape(m,2,n,2,4).mean(axis=(1,3))
        x,y=SLOTS[name]
        page=out[y:y+m,x:x+n]
        if page[...,3].any():raise ValueError(name+' vegetation shelf collision')
        page[:]=np.rint(np.clip(pixels,0.,1.)*63)*4


def retain(pts,variant):
    # Use the existing draw to preserve every other plant's random stream.
    keep=np.ones(len(pts),bool)
    for name in names():
        keep&=variant>=belt(name,pts)
    return keep


def slope_wood(seed):
    """Lower crown skirt with an anchored stem and lopsided outer lobes.

    The steep wall exposes a tree from beneath at more than a kilometre.
    Carry branch tips and a shadowed centre through the whole view.
    """
    from geometry import join,transform
    from forest import twig,UP
    from canopy import bearing
    from broadleaf import crown
    rng=np.random.default_rng(seed)
    boughs=[]
    for j in range(5):
        az=2.39*j+seed
        tip=UP*(.233+.116*j)+bearing(az)*(.271-.043*j)
        branch=twig(-.47*UP,tip,.067,.29,'322c24',4)
        width=rng.uniform(.398,.713)
        height=rng.uniform(.4,.664)
        lobe=crown(width,height,5,seed*20+j,1,droop=.56)
        value=.611+.087*j
        boughs.extend((branch,transform(lobe,place(tip,angle=az,
                       tint=[value*.959,value,value*.93]))))
    return [(join(boughs),0,1560)]


def slopes(g,p,garden):
    rng=np.random.default_rng(112988)
    a,b,c,d=coords('Iki')
    h,w=heights('Iki')
    # Each horizontal metre represents several square metres of steep
    # face in a few places. Sample the folds, including shorter bushes
    # where tall stems are unsupported. Keep most of the ash wall bare.
    pts=rng.uniform([a,b],[c,d],(168219,2))
    idx=(pts[:,::-1]-[b,a]).astype(int)
    i,j=idx.T
    shade=gaussian_filter(w,4.2)[i,j]
    mask=(shade>.235)&(h[i,j]>1.16)&(w[i,j]>.156)
    pts=pts[mask]
    size=h[i[mask],j[mask]]
    steep=grade(p,pts)
    strength=smooth(.28,.94,steep)*belt('Iki',pts)
    keep=rng.random(len(size))<strength*(.61+.214*shade[mask])
    pts=pts[keep]
    size=size[keep]
    d,k=garden.lanes.query(pts)
    y=p.field(*pts.T)
    ok=(d>garden.width[k]+4.36)&garden.reserve(pts,2.35)&garden.sight(pts,.29)
    ok&=(y>431.5)&(p.kind[p.index(*pts.T)]<80)
    pts=pts[ok]
    size=np.minimum(size[ok],8.64)
    print('understorey along Iki shelves',len(pts),flush=True)
    a,b=pts.T
    n=len(a)
    at=np.c_[a,y[ok]-.171,b]
    width=np.minimum(8.65,2.26+size*.901)*rng.uniform(.77,1.24,n)
    tall=(size*.73+1.47)*rng.uniform(.77,1.17,n)
    dwell=np.c_[width,tall,width*rng.uniform(.77,1.12,n)]
    light=rng.uniform(.55,1.02,n)*(.886+.115*np.sin(.238*a+.16*b))
    leaf=tint(COOL+OLIVE,rng.random(n),light)
    yaw=rng.uniform(0,6.28,n)
    stems=place(at,dwell,yaw,leaf,rng.random(n))
    for k in range(2):
        key='shelfWood'+str(k)
        g.models[key]=slope_wood(4283+k)
        g.group(key,stems[k::2])
    if n:g.solid(at,width*.047,tall*.531,base=-.54)


def restore(g,p,garden):
    slopes(g,p,garden)
    for name in names():
        rng=np.random.default_rng({'Iki':118991,'Puhimau':84424}[name])
        h,w=heights(name)
        x,z,X,Z=coords(name)
        # Several narrow crowns can grow along the same rocky ledge.
        # Avoid planting in rows and snapping all heights to the cell centre.
        cells=np.mgrid[0:X-x:4.86,0:Z-z:4.86].reshape(2,-1).T
        local=cells+rng.uniform(.29,4.57,cells.shape)
        pts=local+np.array([x,z])
        def get(image):
            return map_coordinates(image,local[:,::-1].T-.5,order=1,mode='constant')
        crown,support=get(h),get(w)
        shade=get(gaussian_filter(h,4.56))
        height=.78*crown+.22*shade
        typical=.69+.21*smooth(5,13,height)
        grow=(crown>2.64)&(support>.42)&(rng.random(len(pts))<belt(name,pts)*typical)
        pts,height=pts[grow],height[grow]
        gap,k=garden.lanes.query(pts)
        high=p.field(*pts.T)
        ok=(gap>garden.width[k]+np.maximum(2.58,.243*height))
        ok&=garden.reserve(pts,2.17)&garden.sight(pts,.84)&(grade(p,pts)<1.68)
        ok&=p.kind[p.index(*pts.T)]<80
        if name=='Iki':
            ok&=high>435
        else:
            ok&=high>457
        pts,height=pts[ok],height[ok]
        high=high[ok]
        tall=height>rng.uniform(10.84,14.13,len(pts))
        print('return cover',name,len(height),'stems,',int(sum(tall)),'tall',flush=True)
        for key,mask,nominal,rad,palette in (
                ('treeRain',tall,16.36,.46,COOL),('treeLehua',~tall,9.62,.33,OLIVE)):
            a,b=pts[mask].T
            centers=np.c_[a,high[mask]-.29,b]
            n=len(a)
            size=np.clip(height[mask]/nominal,.34,1.51)
            breadth=np.clip(.46+.58*size,.52,1.24)*rng.uniform(.79,1.07,n)
            t=tint(palette,rng.random(n),rng.uniform(.63,1.05,n))
            pose=place(centers,np.c_[breadth,size,breadth],rng.uniform(0,6.28,n),t,rng.random(n))
            g.group(key,pose)
            g.solid(centers,breadth*rad,nominal*size*.49,base=-.63)
