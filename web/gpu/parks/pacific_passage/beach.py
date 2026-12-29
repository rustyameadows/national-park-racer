"""Select a game beach walk above the tide from the local height field.

The federal shoreline is a trace along the water, including wet sand and
open water. Keep it unchanged in the research. For foot contact use the
nearest continuous berm along the same beach at our nominal tide.
"""
from functools import lru_cache
import numpy as np
import shapely as sh
from shapely.ops import substring
from scipy.ndimage import gaussian_filter,gaussian_filter1d
from rasterio.features import shapes
from rasterio.transform import from_origin
from heights import ground, sample
from alignment import fitted

@lru_cache(1)
def berm():
    source=fitted()['shore']
    l,b,r,t=source.bounds
    west=int(l)-168;north=int(t)+229
    x=np.arange(west,int(r)+248,2)
    y=np.arange(north,int(b)-170,-2)
    a=np.empty((len(y),len(x)),'f')
    for j in range(0,len(y),64):
        pts=np.stack(np.meshgrid(x,y[j:j+64]),axis=-1)
        a[j:j+64]=ground('pra',pts)
    land=gaussian_filter(a,1.55)>2.84
    mask=from_origin(west-1,north+1,2,2)
    ridge=max((sh.geometry.shape(o) for o,k in shapes(land.astype('u1'),transform=mask) if k),key=lambda v:v.area)
    edge=sh.LineString(ridge.exterior)
    # Use the portion on the west shore. Rotate the ring so that
    # the clipping point is inland of both ends.
    p=np.asarray(edge.coords)[:-1]
    p=np.roll(p,-np.argmax(p[:,0]+p[:,1]),axis=0)
    edge=sh.LineString(np.vstack([p,p[0]]))
    start,end=[edge.project(sh.Point(source.coords[i])) for i in (0,-1)]
    path=substring(edge,start,end)
    st,q,d=sample(path,1.)
    q=gaussian_filter1d(q,4.35,mode="nearest",axis=0)
    # A high bluff cell can move the smoothed berm out to sea. Find
    # the first walkable post landward of the dip and ease in over 4 m.
    from scipy.ndimage import maximum_filter1d
    q=sample(sh.LineString(q),1.)[1]
    for _ in range(4):
        h=ground('pra',q)
        low=h<2.07
        if not low.any():break
        normal=np.gradient(q,axis=0)[:,::-1]*[-1,1]
        normal/=np.maximum(np.linalg.norm(normal,axis=1)[:,None],1e-5)
        step=np.arange(.25,8.26,.25)
        check=q[low,None,:]+step[None,:,None]*normal[low,None,:]
        first=ground('pra',check)>2.21
        move=np.zeros(len(q))
        move[low]=step[first.argmax(axis=1)]
        q+=gaussian_filter1d(maximum_filter1d(move,9),2.2)[:,None]*normal
    walk=sh.LineString(q)
    assert walk.is_simple and 5100<walk.length<6000,walk.length
    return walk

if __name__=='__main__':
    walk=berm()
    st,q,_=sample(walk,1.)
    print(walk.bounds,walk.length)
    print('metres above datum',np.percentile(ground('pra',q),[0,1,10,50,99,100]))
    roads=fitted()
    for k in ['shore','bluffSouth','landing','casey']:
        d=sh.distance(roads[k],sh.points(q))
        print(k,d.min(),np.sum(d<5),np.round(np.percentile(d,[10,50,90,99,100]),2))
