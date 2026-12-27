"""Join the narrow Iki loop to the crater wall at one-metre intervals.

Road height and width are fixed by the survey fit. The 4 m parent sheet
has been cut below the lower of two adjacent treads. Resolve that cut at
1 m where its original cells straddle the upper tread as well. The new
heights and the residuals share every fourth vertex, like the lidar insets.
"""
import numpy as np
from scipy.ndimage import maximum_filter
from scipy.spatial import cKDTree
from insets import METRES, SIDE, UNITS, upsample, validate, Relief
from landform import smooth


def tie_trail(p):
    r=p.area.by['iki']
    x,z=(np.floor((r.p.min(0)-16)/METRES).astype(int))*METRES
    X,Z=(np.ceil((r.p.max(0)+16)/METRES).astype(int))*METRES
    sl,_=p.selection(x,z,X,Z)
    base=p.y[sl]
    height=upsample(base,4)
    relief=p.insets
    table=relief.data[:relief.count].reshape(relief.h,relief.w).copy()
    pages=list(relief.data[relief.count:].reshape(-1,SIDE,SIDE))

    def visit():
        for v in range(0,Z-z,METRES):
            for u in range(0,X-x,METRES):
                idy,idx=(z+v-p.z)//METRES,(x+u-p.x)//METRES
                yield (slice(v,v+SIDE),slice(u,u+SIDE)),(idy,idx),int(table[idy,idx])-1

    # Read the existing patches, including sparse tiles bordering a cut.
    correction=np.zeros(height.shape,'<i2')
    for patch,_,index in visit():
        if index>=0:
            correction[patch]=pages[index]
    height+=correction.astype('f')/UNITS

    ui,vi=np.rint(r.p-[x,z]).astype(int).T
    mask=np.zeros(height.shape,bool)
    mask[vi,ui]=True
    v,u=np.nonzero(maximum_filter(mask,size=17))
    points=np.c_[u+x,v+z]
    # Project onto both intervals adjacent to the nearest station. On
    # tight turns the sampled supports are closer than a grid step.
    _,k=cKDTree(r.p[:-1]).query(points)
    i=np.stack(((k-1)%(len(r.p)-1),k),axis=1)
    a=r.p[i]
    step=r.p[i+1]-a
    off=points[:,None,:]-a
    t=np.clip(np.sum(step*off,axis=2)/np.sum(step*step,axis=2),0,1)
    d=np.linalg.norm(off-step*t[:,:,None],axis=2)
    ix=np.arange(len(u)),np.argmin(d,axis=1)
    y=(r.y[i]+(r.y[i+1]-r.y[i])*t)[ix]
    gap=d[ix]-r.half
    # The outer bank fades back into the measured surface.
    # Keep the full running width clear at diagonals and changes of grade.
    weight=smooth(4.8,.97,gap)
    for key in ('rim','walk','ikiRoad'):
        q=p.area.by[key]
        near=cKDTree(q.p).query(points,distance_upper_bound=12)[0]-q.half
        if key=='walk':
            near=np.maximum(near,1.1-2.*gap)
        weight*=smooth(.8,2.33,np.minimum(near,12))
    target=y-.125-.091*smooth(0.,1.24,gap)
    old=height[v,u]
    height[v,u]=old+(target-old)*weight

    # Quantise parent heights first, preserving the lower relief field
    # exactly outside the regraded corridor, even in partially cut cells.
    base[:]=np.round(height[::4,::4]*16)/16
    height[::4,::4]=base
    delta=np.rint((height-upsample(base,4))*UNITS)
    assert np.isfinite(delta).all() and np.max(abs(delta))<=32767
    for patch,cell,index in visit():
        vals=delta[patch].astype('<i2')
        if index>=0:
            pages[index]=vals
        elif vals.any():
            pages.append(vals)
            table[cell]=len(pages)
    data=np.concatenate([table.ravel(),np.asarray(pages).ravel()])
    validate(data,relief.w,relief.h)
    p.insets=Relief(p,data)
    print('With Iki banks',len(pages),'metre patches',data.nbytes,'bytes',flush=True)
