"""Field heights in NAVD88 metres. Input points are NAD83 easting/northing."""
from functools import lru_cache
import numpy as np
from scipy.ndimage import map_coordinates
import rasterio as rio
from paths import LOCAL, OUTER, TERRAIN, ORIGINS, xy, utm

@lru_cache(3)
def posts(area,key):
    with rio.open(TERRAIN/(area+'-'+key+'.tif')) as ds:
        data=ds.read(1)
        # Missing offshore posts are kept in the survey. A flat sea-level fallback
        # for the far horizon is checked independently of all road and path samples.
        return np.where(data==-32768,0.,data.astype('f')*ds.scales[0])

@lru_cache(2)
def pages(area):
    with np.load(TERRAIN/(area+'-corridor.npz')) as data:
        xz=data['xz']
        h=np.cumsum(data['dy'],axis=2,dtype='<i2')
        h=np.where(h==-32768,np.nan,h.astype('f')/16+ORIGINS[area][2])
    left,top,right,bottom=LOCAL[area]
    idx=np.full(((bottom-top)//128,(right-left)//128),-1,'i')
    idx[(xz[:,1]-top)//128,(xz[:,0]-left)//128]=np.arange(len(xz))
    return xz,h,idx

def coarse(area,points,sky=False):
    points=np.asarray(points)
    left,top,_,_=OUTER[area] if sky else LOCAL[area]
    scale=32 if sky else 16
    coord=(xy(area,points).reshape(-1,2)-[left,top])/scale
    data=posts(area,'skyline' if sky else 'regional')
    return map_coordinates(data,coord[:,::-1].T,order=1,mode='constant',cval=np.nan).reshape(points.shape[:-1])

def fine(area,points):
    pts=np.asarray(points)
    if area=='sea':return np.full(pts.shape[:-1],np.nan)
    _,h,idx=pages(area)
    pos=xy(area,pts).reshape(-1,2)-LOCAL[area][:2]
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

def ground(area,points):
    shape=np.shape(points)[:-1]
    pts=np.asarray(points).reshape(-1,2)
    y=fine(area,pts)
    valid=~np.isfinite(y)
    if valid.any():y[valid]=coarse(area,pts[valid])
    valid=~np.isfinite(y)
    if valid.any():y[valid]=coarse(area,pts[valid],True)
    return y.reshape(shape)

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
