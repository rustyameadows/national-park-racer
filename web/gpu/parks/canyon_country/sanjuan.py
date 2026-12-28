"""The San Juan. Use one set of triangles for its colour, edge and water contact."""
import numpy as np
from scipy.spatial import cKDTree
from country import unit,smooth
from geometry import grid

def install(g,p):
    flow=p.basin.rivers
    points=flow[:,:2]
    s=flow[:,4]
    n=unit(np.gradient(points,axis=0))[:,::-1]*[-1.,1.]
    half=flow[:,3]
    # Fade out in the narrow rock gates beyond the park. Carry the
    # centre strip far enough to be legible from the high mesa.
    across=np.array([-1.26,-1.,-.88,-.6,-.34,0.,.34,.6,.88,1.,1.26])
    loc=points[:,None]+n[:,None]*(half[:,None]*across)[:,:,None]
    level=(flow[:,2,None]-.025*across**2-.53*smooth(.84,1.21,abs(across))-
           1.56*smooth(130.,0.,np.minimum(s-s[0],s[-1]-s))[:,None])
    bed=p.field(*np.moveaxis(loc,-1,0))
    v=np.stack((loc[...,0],level,loc[...,1]),-1)
    uv=np.stack(np.broadcast_arrays(across,s[:,None]),axis=-1)
    show=level>bed-.02
    active=show[:,len(across)//2]
    print('San Juan visible centre',active.sum(),'of',len(s),flush=True)
    assert np.mean(active)>.985
    for j in range(0,len(v)-1,39):
        sl=slice(j,j+40)
        if show[sl].any():g.static(grid(v[sl],'77917e',42,uv[sl]),end=12360)
    p.riparian=(cKDTree(points),half)

def contacts(g):
    spans=[];first=0
    for (v,ix),*rest in g.views:
        k=int(v[0,12])
        if k in (7,33,42) or k==18 and id(v) in g.openings:
            assert np.all(v[:,12]==k)
            assert np.max(np.ptp(v[ix.reshape(-1,3),:3:2],axis=1))<32
            spans.append([first,len(ix),k])
        first+=len(ix)
    assert spans
    return spans
