"""Shared survey and export sampling. Coordinates here are always easting/northing."""
from functools import lru_cache
import numpy as np
from scipy.ndimage import map_coordinates
import rasterio as rio
from capture import LOCAL, OUTER, TERRAIN
from paths import ORIGIN, read

def xy(points):
    return (np.asarray(points)-ORIGIN[:2])*[1,-1]

def utm(points):
    return np.asarray(points)*[1,-1]+ORIGIN[:2]

@lru_cache(None)
def posts(key):
    with rio.open(TERRAIN/(key+'.tif')) as ds:
        return ds.read(1).astype('f')/16+ORIGIN[2]

@lru_cache(None)
def pages():
    with np.load(TERRAIN/'corridor.npz') as data:
        xz=data['xz']
        delta=data['dy']
        h=np.cumsum(delta,axis=2,dtype='<i2')
        h=np.where(h==-32768,np.nan,h.astype('f')/16+ORIGIN[2])
    left,top,right,bottom=LOCAL
    idx=np.full(((bottom-top)//128,(right-left)//128),-1,'i')
    idx[(xz[:,1]-top)//128,(xz[:,0]-left)//128]=np.arange(len(xz))
    return xz,h,idx

def coarse(points,sky=False):
    points=np.asarray(points)
    left,top,_,_=OUTER if sky else LOCAL
    scale=32 if sky else 16
    coord=(xy(points).reshape(-1,2)-[left,top])/scale
    data=posts('skyline' if sky else 'regional')
    return map_coordinates(data,coord[:,::-1].T,order=1,mode='constant',cval=np.nan).reshape(points.shape[:-1])

def fine(points):
    pts=np.asarray(points)
    xz,h,idx=pages()
    pos=xy(pts).reshape(-1,2)-LOCAL[:2]
    col,row=(pos//128).astype(int).T
    covered=(row>=0)&(col>=0)&(row<idx.shape[0])&(col<idx.shape[1])
    ids=np.full(len(row),-1,'i')
    ids[covered]=idx[row[covered],col[covered]]
    x,z=(pos%128*.5).T
    i,j=x.astype(int),z.astype(int)
    s,t=x-i,z-j
    a=h[ids,j,i]*(1-s)+h[ids,j,i+1]*s
    b=h[ids,j+1,i]*(1-s)+h[ids,j+1,i+1]*s
    return np.where(ids>=0,a*(1-t)+b*t,np.nan).reshape(pts.shape[:-1])

def ground(points):
    y=fine(points)
    fallback=coarse(points)
    if not np.isfinite(fallback).all():
        fallback=np.where(np.isfinite(fallback),fallback,coarse(points,True))
    return np.where(np.isfinite(y),y,fallback)

def follow(g,s):
    p=np.asarray(g.coords)[:,:2]
    a=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
    return np.stack([np.interp(s,a,v) for v in p.T],-1)

def units(p):
    return p/np.maximum(np.linalg.norm(p,axis=-1,keepdims=True),1e-9)

def bearing(vector):
    return np.degrees(np.arctan2(vector[...,0],vector[...,1]))%360

def sample(g,step):
    s=np.linspace(0,g.length,max(round(g.length/step),1)+1)
    points=follow(g,s)
    return s,points,units(np.gradient(points,axis=0))
