"""Tire and camera contact from the highest-detail jointed granite meshes.

The single solid upper envelope is appropriate to a stack resting on the
ground. Bridges, tunnels and other traversable underpasses have separate
decks. The 193-sample footprint puts the crest of a 48 m slab on a 25 cm
grid. No extra render mesh or per-placement data needs to be transferred.
"""
import numpy as np

SIDE=193

def roof(vertices,faces):
    points=vertices.astype('float64').copy()
    points[:,[0,2]]=(points[:,[0,2]]+.5)*(SIDE-1)
    points[:,1]=(points[:,1]+.366)*4094+1
    result=np.zeros((SIDE,SIDE),np.uint16)
    tris=points[np.asarray(faces).reshape(-1,3)]
    a,b,c=tris.transpose(1,0,2)
    u,v=b-a,c-a
    area=u[:,0]*v[:,2]-u[:,2]*v[:,0]
    lo=np.maximum(0,np.ceil(tris.min(axis=1))).astype('i')
    hi=np.minimum(SIDE-1,np.floor(tris.max(axis=1))).astype('i')
    # Walk only covered texels. A single top height is the union of both
    # faces at an undercut or an incised joint. Zero denotes clear ground.
    counts=np.maximum(0,hi-lo+1)
    counts=np.where(np.abs(area)>1e-11,counts[:,0]*counts[:,2],0)
    k=np.repeat(np.arange(len(tris)),counts)
    index=np.arange(len(k))-np.repeat(np.cumsum(counts)-counts,counts)
    stride=(hi[k,0]-lo[k,0]+1)
    x,z=lo[k,0]+index%stride,lo[k,2]+index//stride
    dx,dz=x-a[k,0],z-a[k,2]
    p=(dx*v[k,2]-dz*v[k,0])/area[k]
    q=(dz*u[k,0]-dx*u[k,2])/area[k]
    use=(p>=-1.e-7)&(q>=-1.e-7)&(p+q<=1.0000001)
    y=a[k,1]+p*u[k,1]+q*v[k,1]
    np.maximum.at(result,(z[use],x[use]),np.clip(np.rint(y[use]),1,4095).astype('uint16'))
    if result.max()<3880 or np.count_nonzero(result)<SIDE*SIDE*.32:
        raise ValueError('Incomplete granite height profile')
    # Compress deltas across rows. The loader restores these once per park.
    result[:,1:]-=result[:,:-1]
    return result.astype('<u2')
