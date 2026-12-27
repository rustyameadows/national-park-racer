"""Warm broken scree, volcanic blocks and loose gravel on the surveyed slope."""
import numpy as np
from scipy.spatial import cKDTree
from geometry import place, rgb, column
from bend import smooth

def install(g,p):
    rng=np.random.default_rng(271033)
    area=p.area
    pads=np.array(g.pads)
    gaps=cKDTree(pads[:,:2])
    for i in range(3):
        layers=[(-.67,.03),(-.39,.48),(.18,.49),(.39,.41),(.51,.03)]
        near=column(layers,7+i,18,phase=.071,ruffle=.227,seed=i)
        far=column(layers[::2],5,18,phase=.04,ruffle=.22,seed=i)
        g.models['scree'+str(i)]=[(near,0.,112.),(far,112.,631.)]
        g.spacing['scree'+str(i)]=114
    for k in range(5):
        idx=rng.integers(len(p.xz),size=101000)
        q=p.xz[idx]+rng.uniform(0,128,(len(idx),2))
        x,z=q.T
        y=p.field(x,z)
        rise=np.hypot(p.field(x+2,z)-p.field(x-2,z),p.field(x,z+2)-p.field(x,z-2))/4
        gap=area.gap(q)
        d,j=gaps.query(q)
        water,bed=p.basin.river(x,z)
        broken=smooth(.11,.75,rise)
        odds=.068+.79*broken+.32*smooth(18,2,gap)
        width=(.24+2.67*broken)*rng.uniform(.54,1.86,len(x))
        keep=(gap>width+.75)&(d>pads[j,2]+width)&(water>.3)&(rng.random(len(x))<odds)&(rise<1.53)
        q=q[keep];width=width[keep]
        h=y[keep];grade=rise[keep]
        high=smooth(355.,951.,h)
        a=smooth(-19.,-175.,h)*(1-smooth(9000,14000,np.abs(q[:,0]+21800)))
        shade=(1-high[:,None])*rgb('b89479')+high[:,None]*rgb('81675d')
        shade=shade*(1.-a[:,None])+a[:,None]*rgb('deba95')
        shade*=rng.uniform(.736,1.098,(len(q),1))
        scale=width[:,None]*rng.uniform([1.,.44,.64],[1.49,1.16,1.39],(len(q),3))
        at=np.c_[q[:,0],h-.126*width,q[:,1]]
        t=place(at,scale,rng.uniform(0.,3.14,len(q)),shade,rng.random(len(q)))
        for i in range(3):g.group('scree'+str(i),t[i::3])
        # The large boulders remain physical even when coarser visual
        # geometry is substituted by a far LOD.
        tall=scale[:,1]>1.1
        if tall.any():g.solid(at[tall],.428*width[tall],.429*scale[tall,1],base=-1.24)
    # Two small washes of pale gravel along the dry approaches.
    for key,start,finish in [('bank',141,200),('canyonWalk',491,1017),('santa',5429,5468)]:
        road=area.by[key]
        s=rng.uniform(start,finish,1664)
        side=rng.uniform(-17.,17.,len(s))
        x,_,z=road.pos(s,side).T
        y=p.field(x,z)
        wet,bed=p.basin.river(x,z)
        ok=(wet>0)&((abs(side)>road.half+.4)|(key=='santa'))
        n=ok.sum()
        colour=rng.uniform(.59,1.,(n,1))*rgb('edd3ab')
        g.group('rock',place(np.c_[x[ok],y[ok],z[ok]],rng.uniform(.071,.42,(n,1))*[1.18,.57,1.],s[ok],colour),end=121)
