"""Station lookup for a streamed park with no separate, resident walk.

One x,y,z point per ~7 metres, in renderer units. The journal's circular
measure and the kart's 1 m contact grid have independent resolutions.
"""
import numpy as np
from blocks import store,save

def journal(code,route,datum,scale,sun):
    p=np.vstack([np.column_stack((np.round(xz,1),h.astype('<f4'))) for _,_,xz,h in route])
    ds=np.hypot(*np.diff(p[:,:2],axis=0).T)
    assert np.max(ds)<28. and np.linalg.norm(p[0,:2]-p[-1,:2])<.16
    p=p[np.r_[True,ds>.01]]
    s=np.r_[0.,np.cumsum(np.hypot(*np.diff(p[:,:2],axis=0).T))]
    t=np.linspace(0,s[-1],int(np.ceil(s[-1]/7)),endpoint=False)
    samples=np.stack([np.interp(t,s,q)for q in [p[:,0],p[:,2]-datum,p[:,1]]],axis=1)
    reference=store((samples*scale).astype('<f4'),predict=True)
    assert np.isfinite(samples).all()
    name=code+'-walk'
    save(name,dict(version=3,name=name,regionOnly=True,scale=scale,origin=datum,sun=sun,
                   map=[-42,-42,84,-1050,1390],visit=dict(extent=[-100000,-100000,0,0]),
                   loopLength=float(s[-1]),files=dict(journal=reference),instances=128,pages=[],draws=[],finder=[]))
