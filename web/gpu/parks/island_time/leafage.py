"""Silhouettes for the two windward parks.

Grow short sprays on the outermost ring of an existing mesh. The shared
vertex stays embedded in its branch as the stem leans or the limb turns.
No alpha testing, screen-aligned quads or view-dependent placement.
"""
import numpy as np
from geometry import column, join, transform, place
from survey import unit


def fringe(anchors, radius, seed, *, drape=0., tint=(1.,1.,1.), count=3):
    """Forked bud, with the smaller outer leaves drooping independently."""
    rng=np.random.default_rng(seed)
    xyz=np.asarray(anchors)
    m=len(xyz)
    roots=np.repeat(xyz,count,axis=0)
    roll=np.tile(np.arange(count)*2*np.pi/count,m)
    theta=np.repeat(rng.uniform(0,6.283,m),count)+roll+rng.normal(0,.29,len(roots))
    dir=np.c_[np.cos(theta),np.zeros(len(theta)),np.sin(theta)]
    y=np.array([0.,1.,0.])
    size=np.repeat(np.broadcast_to(radius,(m,)),count)[:,None]*rng.uniform(.61,1.16,(len(roots),1))
    lift=rng.uniform(-.64,.83,size.shape)-drape
    leaf=(dir+y*lift)*size
    side=np.cross(y,dir)*size*rng.uniform(.278,.462,size.shape)
    ridge=roots+leaf*.477+size*.19*y
    pts=np.stack((roots,ridge+side,roots+leaf,ridge-side),axis=1)
    v=np.zeros((len(roots),4,13),dtype='f')
    v[:,:,:3]=pts
    v[:,:,3:6]=unit(y-dir*lift)[:,None,:]
    # Keep the light side of a folded blade paler even in indirect light.
    v[:,:,6:9]=np.array([.57,.81,1.1,.97])[None,:,None]*np.asarray(tint)
    v[:,:,9]=1.
    v[:,:,10:12]=[[.5,0],[1,.48],[.5,1],[0,.48]]
    v[:,:,12]=12
    i=np.arange(len(roots))[:,None]*4+[0,1,2,0,2,3]
    return v.reshape(-1,13),i.ravel().astype('<u4')


def rim_forest():
    """Four overlapping cloud-shaped layers. Keep the footprint and
    the apex of the long-distance silhouette of the same tree."""
    crest=[]
    for i in range(4):
        seed=330+i
        shift=np.array([np.cos(i*2.4),0.,np.sin(i*2.4)])*(.315 if i else .025)
        shift[1]=.555 if not i else .394+.063*np.sin(i*1.48)
        rings=[(-.55,.027),(-.13,.397),(.109,.468),(.29,.354),(.371,.224),(.397,.01)]
        v,ix=column(rings,7,0,phase=.382,ruffle=.196,seed=seed)
        v[:,6:9]*=np.clip(.833+v[:,1:2]*.637,.49,1.063)*[.95,.966,1.]
        roots=v.reshape(len(rings),8,13)[2:5,:7,:3].reshape(-1,3)
        tips=fringe(roots[1::2],.103,seed+4,count=2)
        crown=join([(v,ix),tips])
        crest.append(transform(crown,place(shift,[.868,1.,.816],i*2.33)))
    remote=column([(-.47,.055),(.286,.535),(.681,.46),(.911,.319),(.962,.013)],
                  7,0,phase=.31,ruffle=.21,seed=531)
    return [(join(crest),0,492),(remote,492,1480)]
