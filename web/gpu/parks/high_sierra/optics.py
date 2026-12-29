"""Protect sightlines between the race camera and both sides of the lane."""
import numpy as np
from scipy.spatial import cKDTree
from country import PLAY, AREA, timing_axes

# Watch shots in local metres. Keep in sync with RaceScenic.
SEQU = [
    [707,815,[1.83,2.83,-7.95],[4.2,3.32,-7.31],[0,0.87,0],56],
    [3724,3858,[7,3.82,5.8],[6.2,4.11,8.16],[0,1.16,0],59],
    [6708,6812,[138.4,-52.8,978],[148,-53.3,971.9],[159.54,-53.76,968.15],54,1]
]
KICA = [
    [983,1127,[-3,11,14],[8,9,11],[0,1,0],51],
    [2765,2907,[17,7,-6],[7,6,-14],[0,2,0],51],
    [8655,8771,[-21,11,2],[-7,14,15],[2,1,0],47]
]
TIOG = [
    [2138,2326,[-33,12,-16],[8,23,-29],[2,3,1],45],
    [4538,4680,[26,12,16],[30,23,-3],[0,1,2],46],
    [13697,13860,[-27,17,-15],[-34,8,-9],[1,4,-1],43]
]
CUTS=dict(SEQU=SEQU,KICA=KICA,TIOG=TIOG)
FINISH={
    'SEQU':[[137.3,-53.46,981.3],[146.2,-53.93,972.9],[159.54,-53.67,968.15],51],
    'KICA':[[3659,-205.6,-15],[3674,-206.8,-24],[3901,68,-1710],56],
    'TIOG':[[-3980,-380,1240],[-3938,-383,1234],[-2102,-118,385],42],
}

def corridor(area):
    code=next(key for key in PLAY if AREA[key]==area.zone)
    key,start,_=timing_axes()[code]
    road=area.by[key]
    rays=[]
    def include(eye,tip):
        delta=tip-eye
        span=np.maximum(1.,np.linalg.norm(delta,axis=1))
        delta*=np.minimum(1.,102./span)[:,None]
        n=2+int(np.max(np.linalg.norm(delta,axis=1))/.85)
        v=eye[:,None]+delta[:,None]*np.linspace(0,1,n)[None,:,None]
        rays.append(v.reshape(-1,3))
    for lo,hi,a,b,c,fov,*fixed in CUTS[code]:
        u=np.linspace(0,1,int(hi-lo)*2+1)
        blend=(u*u*(3-2*u))[:,None]
        base=road.pos(start+lo+(hi-lo)*u)
        eye=np.asarray(a)+(np.subtract(b,a))*blend
        if fixed:
            include(eye,np.broadcast_to(c,eye.shape))
        else:
            eye+=base
            include(eye,base+[0,1.,0])
            include(eye,base+c)
    a,b,c,_=FINISH[code]
    eye=np.linspace(a,b,71)
    include(eye,np.broadcast_to(c,eye.shape))
    # Additional low views of the meadow, the museum and the lodge.
    for a,b in {
        'SEQU':[([1092,50,-2209],[1109,92,-2249]),
                ([-846,-94,-415],[-833,-93,-400]),([1828,19,130],[1838,19,121])],
        'KICA':[([-2590,-312,-16],[-2577,-314,50])],
        'TIOG':[([-3898,-376,753],[-3907,-374,736])]
    }[code]:
        include(np.array([a],float),np.array([b],float))
    points=np.vstack(rays)
    return cKDTree(points),points.min(axis=0),points.max(axis=0)

def visible(window,q,y,h,spread,giant):
    """Test the bole and successive crown levels, not just the foot point."""
    tree,lo,hi=window
    keep=np.ones(len(h),bool)
    near=(q[:,0]>lo[0]-17)&(q[:,0]<hi[0]+17)&(q[:,1]>lo[2]-17)&(q[:,1]<hi[2]+17)
    near&=(y<hi[1]+3.)&(y+h+2.>lo[1])
    ids=np.flatnonzero(near)
    if not len(ids):return keep
    u=np.linspace(0.,1.,18)
    v=np.broadcast_to(q[ids,None,:],(len(ids),len(u),2))
    points=np.stack([v[...,0],y[ids,None]+h[ids,None]*u,v[...,1]],axis=2)
    d,_=tree.query(points,distance_upper_bound=20,workers=3)
    crowns=np.where(giant,(u>.36)*7.46+2.88,np.where(u>.112,6.06-3.81*u,.77))
    keep[ids]=np.all(d>crowns[None,:]*spread[ids,None]+1.03+h[ids,None]*.024,axis=1)
    return keep
