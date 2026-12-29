"""Registered lateral scans. Store RGB + near infrared at native survey pitch
where possible, marking the wider, coarser reconnaissance frames separately.
"""
import argparse
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter1d, map_coordinates
from aerials import VIEWS, WIDE
from heights import sample, units,ground
from paths import HERE, DATA, ZONE, digest, write, read, routes

AXES=['generals','front','fork','grove','crescentLot','moro','turn','grade','climb',
       'museum','wolverton','canyon','north','lodge','river','moraine','pass','lake','lodgeRoad','campRoad',
       'meadows','drives','exit','oak']
R=26
SIDES=np.arange(-R,R+1,1.)

def sections():
    lines=routes()
    for k in AXES:
        s,p,t=sample(lines[k],2.)
        d=units(gaussian_filter1d(t,3,axis=0,mode='wrap' if lines[k].is_ring else 'nearest'))
        yield k,s,p,d[:,::-1]*[1,-1]

def collect(cache):
    info={};primary={}
    for k,s,p,d in sections():
        points=p[:,None]+d[:,None]*SIDES[None,:,None]
        h=ground(ZONE[k],points)
        assert np.isfinite(h).all(),k
        x,y=points.reshape(-1,2).T
        rgbn=np.zeros((len(x),4),'u1');src=np.zeros(len(x),'u1')
        for i,(name,((l,b,r,t),step)) in enumerate(VIEWS.items(),1):
            if name[:3]!=ZONE[k]:continue
            idx=np.flatnonzero((x>=l+step)&(x<=r-step)&(y>=b+step)&(y<=t-step))
            if not len(idx):continue
            data=np.load(cache/f'rgbn-{name}.npy',mmap_mode='r')
            coord=np.array([(t-y[idx])/step-.5,(x[idx]-l)/step-.5])
            color=np.stack([map_coordinates(a,coord,order=1) for a in data],axis=1)
            ok=np.any(color>0,axis=1)
            rgbn[idx[ok]]=color[ok];src[idx[ok]]=i
        rgbn=rgbn.reshape(*points.shape[:2],4)
        src=src.reshape(points.shape[:2])
        near=src>len(WIDE)
        primary[k+'-bands']=rgbn;primary[k+'-src']=src
        info[k]=dict(count=len(s),observed=int(np.count_nonzero(src[:,R])),
                     native=int(near[:,R].sum()),support=int(near.any(axis=1).sum()))
        print(k,info[k])
    path=DATA/'sides.npz'
    np.savez_compressed(path,**primary)
    write(DATA/'sides.json',dict(file=path.name,sha256=digest(path),bytes=path.stat().st_size,
      note='Positions every 2 m, right positive, lateral interval 1 m. Centre at 26. Image IDs count from 1. Zero is unobserved.',
      sheets=list(VIEWS),axes=info))

def tables():
    with np.load(DATA/'sides.npz') as store:
        for k,s,p,d in sections():
            band=store[k+'-bands'];src=store[k+'-src']
            h=ground(ZONE[k],p[:,None]+d[:,None]*SIDES[None,:,None])
            assert h.shape==src.shape and np.isfinite(h).all()
            yield k,s,p,d,h,band,src

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    collect(cli.parse_args().cache)
