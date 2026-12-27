"""Tileable material channels for the mountain shader.

R is canopy relief, G is its light response, B is tuft shading, A is scattered
leaves on the ground. The renderer builds a full mip pyramid at load time.
"""
from functools import lru_cache

import numpy as np
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

from geometry import place, column, transform, join
from survey import smooth, unit

N=512


@lru_cache
def fabric():
    rng=np.random.default_rng(1619)
    h=np.zeros((N,N),'f')
    for size,count,high in ((22,926,.91),(10,2280,.95),(6,4000,.42)):
        z,x=np.mgrid[-size:size+1,-size:size+1]
        for _ in range(count):
            a=rng.random()*6.28
            u=(x*np.cos(a)+z*np.sin(a))/rng.uniform(size*.67,size)
            v=(z*np.cos(a)-x*np.sin(a))/rng.uniform(size*.49,size)
            i,j=rng.integers(N,size=2)
            y=(i+z)%N;w=(j+x)%N
            lobe=(1.-u*u-v*v)*rng.uniform(.37,high)
            h[y,w]=np.maximum(h[y,w],lobe)
    h=gaussian_filter(h,.65,mode='wrap')
    z,x=np.gradient(h)
    n=unit(np.stack((x*5,z*5,np.ones_like(z)),axis=-1))
    light=(n@[-.74,-.51,.4])*.38+h*.585+.072
    tuft=np.zeros_like(h)
    litter=np.zeros_like(h)
    i,j=np.mgrid[-10:11,-10:11]
    for k in range(11000):
        angle=rng.uniform(0,2*np.pi)
        length=rng.uniform(4.2,9.35)
        xx,zz=rng.integers(N,size=2)
        x=(xx+j)%N;z=(zz+i)%N
        u=(j*np.cos(angle)+i*np.sin(angle))/length
        v=(i*np.cos(angle)-j*np.sin(angle))/length
        r=np.sqrt(u*u+v*v)
        theta=np.arctan2(v,u)
        if k<3260:
            lobe=.53+.18*np.cos(theta*5)+.044*np.cos(theta*11)
            leaf=(1.-smooth(lobe-.081,lobe,r))*(.68+.27*u)*rng.uniform(.8,1.42)
            litter[z,x]=np.maximum(litter[z,x],leaf)
        v*=rng.uniform(1.4,3.)
        grow=(1.-smooth(.74,1.,abs(u)+v*v))
        lt=rng.uniform(.45,1.07)*(.77+.24*u+.16*v+.12*(abs(v)<.11))
        tuft[z,x]+=grow*(lt-tuft[z,x])
    fabric=np.stack((h,light,tuft,litter),axis=-1)
    return np.clip(np.rint(fabric*255),0,255).astype('u1').reshape(-1,4)


def outlying(g,p):
    """Larger groups of crowns continue up the hillside beyond the drive.
    Accumulate one deterministic cluster per open cell, never a screen quad.
    """
    from forest import tint, RUSSET
    if 'hillside' not in g.models:
        pieces=[]
        for i,(ox,oy,oz,s) in enumerate([(0,6.,0,1.),(.43,4.1,-.33,.74),(-.41,3.75,.35,.8)]):
            v,indices=column([(-.61,.23),(-.07,.53),(.32,.36),(.54,.024)],5,0,
                             phase=.37,ruffle=.21,seed=i*9)
            v[:,6:9]*=np.clip(.762+v[:,1:2]*.5,.35,.99)
            pieces.append(transform((v,indices),place([ox*13,oy,oz*13],[15*s,15*s,15*s])))
        g.models['hillside']=[(join(pieces),0,2410. if p.area.name=='peaks' else 1650.)]
    rng=np.random.default_rng(817)
    z,x=np.mgrid[p.z+5:p.Z-5:14,p.x+5:p.X-5:14]
    points=np.c_[x.ravel(),z.ravel()]+rng.uniform(-6.2,6.2,(x.size,2))
    peaks=p.area.name=='peaks'
    # Keep the tree line on Sharp Top from the north shore of Abbott Lake,
    # including its reflection. Retain a shorter band in the long corridors.
    extent=1960 if peaks else 976
    d=cKDTree(p.paths[::17]).query(points,distance_upper_bound=extent+1.)[0]
    keep=(d>144)&(d<extent)
    if peaks:
        keep &= (d<976) | ((points[:,1]>415) & (np.abs(points[:,0])<1190)) | ((points[:,1]>-2100) & (np.abs(points[:,0])<1810))
    pts=points[keep]
    dist=d[keep]
    x,z=pts.T
    density=p.cover[((z-p.z)/p.pitch).astype(int),((x-p.x)/p.pitch).astype(int)]/255.
    far=smooth(971,484,dist)
    if peaks:
        reach=np.maximum(smooth(1150.,680.,abs(x))*smooth(418,792,z),
                         smooth(1810.,950.,abs(x))*smooth(-2100.,-740.,z))
        far=np.maximum(far,reach*smooth(1950,1360,dist))
    density*=.78*smooth(147,256,dist)*far
    keep=rng.uniform(size=len(x))<density
    x,z=x[keep],z[keep]
    y=p.field(x,z)
    n=len(x)
    size=rng.uniform(.8,1.43,n)
    seed=rng.uniform(size=n)
    key=.55+np.sin(x*.031)*.137+np.cos(z*.061+x*.034)*.187+.52*(seed-.5)
    hue=tint(RUSSET,key,rng.uniform(.79,.99,n))
    hue[seed<.17]=[.19,.31,.18]
    g.group('hillside',place(np.c_[x,y,z],np.c_[size,size*rng.uniform(.74,1.24,n),size],
                            seed*6.28,hue,seed))

def cover(g,p):
    """Canopy density and baked ground contact share one terrain byte.
    Compute shade in survey space, before the renderer selects a mesh tier.
    A tree or a bridge still touches the earth beyond the dynamic sun map.
    """
    close=np.zeros(p.grid,'f')
    canopy=np.zeros_like(close)
    def splat(raster,x,z,w):
        i=np.rint((z-p.z)/p.pitch).astype(int)
        j=np.rint((x-p.x)/p.pitch).astype(int)
        ok=(i>=0)&(i<raster.shape[0])&(j>=0)&(j<raster.shape[1])
        np.add.at(raster,(i[ok],j[ok]),np.broadcast_to(w,x.shape)[ok])
    for (kind,mode,end),sets in g.groups.items():
        if mode==1 or kind not in ('rock','treeOak','treeMaple','treeFir','rhodo','hillside','box5'):continue
        for t in sets:
            x,y,z=t[:,3],t[:,7],t[:,11]
            high=np.linalg.norm(t[:,[1,5,9]],axis=1)
            width=np.linalg.norm(t[:,[0,4,8]],axis=1)
            if kind=='box5':
                near=(width>1)&(high>.6)&(y-high*.5<p.field(x,z)+1.)
                splat(close,x[near],z[near],2.0)
            elif kind=='hillside':
                splat(canopy,x,z,3.2)
            elif kind.startswith('tree'):
                splat(canopy,x,z,width*width)
                splat(close,x,z,width*.55)
            else:
                scale=.44 if kind=='rock' else .57
                splat(close,x,z,np.minimum(2.,width*scale))
    for r in p.area.roads:
        if r.name not in ('viaduct','fork','lake','descent'):continue
        mask=r.structure==1
        q=r.p[mask]
        splat(canopy,q[:,0],q[:,1],.27)
    wide=gaussian_filter(canopy,4.7/p.pitch,truncate=2.)
    wide*=19./(p.pitch**2)
    contact=gaussian_filter(close,1.68/p.pitch,truncate=2.)
    contact*=7.5/(p.pitch**2)
    # The low five bits carry occlusion. Seven cover steps suffice for
    # the interpolated transitions between open grass and forest floor.
    strength=np.minimum(1.,np.minimum(.61,wide)+np.minimum(.72,contact))
    p.cover=((np.rint(p.cover*(7./255)).astype('u1')<<5) |
             np.rint(31*strength).astype('u1'))
