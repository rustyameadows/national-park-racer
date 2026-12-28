"""Fit the two dry footpaths to the channel between measured rock walls.

The NPS visitor line is a guide to the canyon. A straight segment across a
meander in a slot can pass through a fin several storeys above the walk.
Keep the study intact. These are local adjustments for the game only.
"""
import numpy as np
import shapely as sh
from scipy.ndimage import gaussian_filter1d, minimum_filter
from scipy.spatial import cKDTree
from scipy.sparse import csr_array
from scipy.sparse.csgraph import dijkstra
from heights import sample,ground
from levels import bounded,smooth

def floor_line(source):
    # 1 m search grid on the same 2 m samples that support the walking
    # surface. Curved cross sections can cross one another on the bends,
    # so fit in easting and northing with a bounded lateral penalty.
    s,p,_=sample(source,1.)
    lo=np.floor(p.min(0))-29
    size=np.ceil(p.max(0)-lo+30).astype(int)
    grid=np.indices(size).reshape(2,-1).T
    distance,i=cKDTree(p).query(lo+grid)
    inside=distance<26*smooth(10.,120.,s[i])+1.21
    indices=np.nonzero(inside)[0]
    at=grid[indices]
    pts=at+lo
    h=ground('ctr',pts)
    field=np.full(size,np.inf)
    field[tuple(at.T)]=h
    floor=minimum_filter(field,size=19)[tuple(at.T)]
    rise=np.maximum(0.,h-floor-.38)
    cost=1.+.038*distance[inside]**1.36+np.minimum(180.,rise**1.35)
    ids=np.full(size,-1,dtype='i')
    ids[tuple(at.T)]=np.arange(len(pts))
    legs=[]
    for delta in [(0,1),(1,-1),(1,0),(1,1),(1,2),(1,-2),(2,1),(2,-1)]:
        j=ids[tuple((at+delta).T)]
        u=np.flatnonzero(j>=0)
        v=j[u]
        run=np.linalg.norm(delta)
        weight=(cost[u]+cost[v])*.5*run+9.17*(h[u]-h[v])**2/run
        legs.append((u,v,weight))
    a,b,w=(np.concatenate(q) for q in zip(*legs))
    graph=csr_array((w,(a,b)),shape=(len(pts),len(pts)))
    origin=np.argmin(np.linalg.norm(pts-p[0],axis=1))
    distance,prev=dijkstra(graph,directed=False,indices=origin,return_predecessors=True)
    last=i[inside]>=len(s)-2
    last&=np.linalg.norm(pts-p[-1],axis=1)<21.
    assert last.any()
    # Preserve the canyon reach but allow the last point to drop from
    # the wall to the floor. The start stays attached to the road.
    end=np.argmin(np.where(last,distance+cost*13.,np.inf))
    assert np.isfinite(distance[end])
    walk=[end]
    while walk[-1]!=origin:
        walk.append(prev[walk[-1]])
        assert walk[-1]>=0
    x=pts[walk[::-1]]
    x[0]=p[0]
    _,track,_=sample(sh.LineString(x),.5)
    line=gaussian_filter1d(track,4.,axis=0,mode='nearest')
    line[0]=p[0]
    g=sh.LineString(line)
    assert g.is_simple and .91<g.length/source.length<1.125
    return g

def floor_profile(k,g):
    s,p,_=sample(g,.5)
    h=ground('ctr',p)
    # Hold the gradual floor through the very narrow passage at
    # Headquarters. Where neither wall returned a low sample, interpolate
    # between the two visible stretches of the wash.
    if k=='hq':
        f=smooth(1076,1108,s)*smooth(1234,1201,s)
        u=np.array([1080.,1110.,1150.,1190.,1220.])
        h+=f*(np.interp(s,u,[1499.7,1500.1,1501.,1502.,1503.6])-h)
    h=gaussian_filter1d(bounded(h,s,.38),3.76,mode='nearest')
    return s,p,h,np.zeros_like(s),[]
