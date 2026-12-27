"""Two-metre envelopes of classified laser returns over public approach roads.

Grid bins are half-open. Height above ground is measured against the class
2 returns in each bin where present. Unclassified returns can include a roof,
rock or parked vehicle. The hard envelope intentionally overstates occlusion.
"""
import argparse,json
from pathlib import Path
import numpy as np
from functools import lru_cache
from paths import DATA,write,read,digest
from heights import fine

DISTRICT={'rim':'rim','shade':'rim','moran':'rim','lipan':'rim','walnut':'walnut','lava':'loop','cinders':'loop','grass':'loop'}
PITCH=2
def publish(cache):
    archive=json.loads((cache/'index.json').read_text())
    out={}
    for k,spec in archive['sites'].items():
        e,n=spec['centre']
        a,b=spec['extent']
        pts=np.load(cache/(k+'.npy'),mmap_mode='r')
        w,h=a,b
        x=np.arange(w)*PITCH+e-a+1
        z=n+b-np.arange(h)*PITCH-1
        p=np.stack(np.meshgrid(x,z),-1)
        easting,north,y,kind=pts.T[:4]
        i,j=np.floor((n+b-north)*.5).astype(int),np.floor((easting-e+a)*.5).astype(int)
        valid=(i>=0)&(i<h)&(j>=0)&(j<w)
        floor=np.full((h,w),np.nan)
        cover=floor.copy()
        keep=valid&(kind==2)
        np.fmin.at(floor,(i[keep],j[keep]),y[keep])
        # Compare a regular subset of laser ground returns with the actual
        # smooth 3DEP surface. The shared source makes this a registration
        # check, not an independent estimate of vertical accuracy.
        take=np.flatnonzero(keep)[::7]
        delta=y[take]-fine(DISTRICT[k],pts[take,:2])
        keep=valid&(kind==1)
        np.fmax.at(cover,(i[keep],j[keep]),y[keep])
        empty=~np.isfinite(floor)
        fields=fine(DISTRICT[k],p)
        floor[empty]=fields[empty]
        canopy=cover-floor
        crown=np.where(np.isfinite(canopy)&(canopy>1.)&(canopy<42.),canopy,0)
        out[k]=np.rint(crown*10).astype('<u2')
        out[k+'_empty']=np.packbits(empty,axis=1)
        spec.update(area=DISTRICT[k],pitch=PITCH,fallthrough=int(empty.sum()),
                    checkedGround=int(np.isfinite(delta).sum()),
                    difference_m_p05_p50_p95=np.nanpercentile(delta,[5,50,95]).round(3).tolist(),
                    above_2m=float(np.round(np.mean(crown>2),4)),
                    height_m_p90_p95_p99=np.percentile(crown,[90,95,99]).round(2).tolist())
        print(k,spec['above_2m'],spec['height_m_p90_p95_p99'])
    target=DATA/'obstruction.npz'
    np.savez_compressed(target,**out)
    archive.update(file=target.name,sha256=digest(target),bytes=target.stat().st_size,decimetres=True)
    write(DATA/'laser.json',archive)

@lru_cache(None)
def register():
    info=read('data/laser.json')['sites']
    with np.load(DATA/'obstruction.npz') as heights:
        return [(k,r['area'],np.array(r['centre']),np.array(r['extent']),heights[k].astype(float)/10) for k,r in info.items()]

def mask(area,points):
    p=np.asarray(points).reshape(-1,2)
    result=np.full(len(p),np.nan)
    # Smaller overlapping zones are surveyed in the same acquisition.
    for k,a,centre,span,cover in register():
        if area!=a:continue
        q=(p-centre)*[1,-1]+span
        hit=np.flatnonzero((q[:,0]>=0)&(q[:,1]>=0)&(q[:,0]<span[0]*2)&(q[:,1]<span[1]*2))
        if not len(hit):continue
        x,z=np.floor(q[hit].T/PITCH).astype(int)
        result[hit]=cover[z,x]
    return result.reshape(np.shape(points)[:-1])

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    publish(cli.parse_args().cache)
