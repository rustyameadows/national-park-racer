"""Read the road bench and four aerial bands along the same cross sections."""
from pathlib import Path
import argparse
import numpy as np
from scipy.ndimage import gaussian_filter1d, map_coordinates
from capture import Tiles, TILES, routes
from aerials import VIEWS
from heights import sample, units
from paths import HERE, DATA, digest, write, read

# Keep the trail alternatives in terrain alone. No claim of paving.
AXES=['boquillas','boquillasView','village','rgv','daniels','west','chisos','lowerBasin','ross',
      'sotol','burro','mule','castolon','santa','santaView','old','dugout','oak','hot','landing','cottonwood']
SIDES=np.arange(-24,25,1.)
def sections():
    lines=routes()
    for key in AXES:
        s,p,t=sample(lines[key],2.)
        # A symmetric baseline avoids discontinuities in the normal at inventory joins.
        d=units(gaussian_filter1d(t,4,axis=0,mode='nearest'))
        yield key,s,p+d*0,d[:,::-1]*[1,-1]

def collect(cache):
    from aerials import VIEWS
    parts=list(sections());ranges=np.cumsum([0]+[len(s) for _,s,p,t in parts])
    points=np.concatenate([p[:,None]+d[:,None]*SIDES[None,:,None] for _,s,p,d in parts])
    points=points.reshape(-1,2)
    elev=np.full(len(points),np.nan);rgbn=np.zeros((len(points),4),'u1')
    src=np.zeros(len(points),'u1')
    ground=Tiles(cache);x,y=points.T
    for k in TILES:
        west=int(k[:2])*1e4;north=int(k[2:])*1e4
        sel=(x>=west)&(x<west+10000)&(y>north-10000)&(y<=north)
        if not sel.any():continue
        elev[sel]=ground.height(k,x[sel],y[sel])
    # Prefer the smallest ground sampling interval at every observed point.
    for i,(key,(bounds,step)) in sorted(enumerate(VIEWS.items(),1),key=lambda v:-v[1][1][1]):
        l,b,r,t=bounds
        sel=np.flatnonzero((x>=l+step)&(x<=r-step)&(y>=b+step)&(y<=t-step))
        if not len(sel):continue
        a=np.load(cache/('rgbn-'+key+'.npy'),mmap_mode='r')
        coords=[(t-y[sel])/step-.5,(x[sel]-l)/step-.5]
        v=np.stack([map_coordinates(ch,coords,order=1) for ch in a],axis=-1)
        ok=v.max(axis=-1)>0
        rgbn[sel[ok]]=v[ok];src[sel[ok]]=i
    h=np.where(np.isfinite(elev),np.rint(elev*16),-32768).astype('<i2')
    shape=(-1,len(SIDES))
    h=h.reshape(shape)
    h[:,1:]-=h[:,:-1].copy()
    file=DATA/'sections.npz'
    np.savez_compressed(file,breaks=ranges,dh=h,band=rgbn.reshape(*shape,4),source=src.reshape(shape))
    details={}
    for k,(a,b) in enumerate(zip(ranges,ranges[1:])):
        s=np.s_[a*len(SIDES):b*len(SIDES)]
        missing=np.isnan(elev[s]).reshape(shape)
        noimage=(src[s]==0).reshape(shape)
        name=AXES[k]
        details[name]=dict(stations=int(b-a),pitch=float(parts[k][1][1]),demVoids=int(missing.sum()),noAerial=int(noimage.sum()),
                           centreDEM=int(missing[:,24].sum()),centreAerial=int(noimage[:,24].sum()))
        if np.any(missing|noimage):print(name,details[name],flush=True)
    write(DATA/'sections.json',dict(file=file.name,sha256=digest(file),bytes=file.stat().st_size,
          order=AXES,cover=['none',*VIEWS],sideMetres=[-24,24],axis='positive right looking along assembly',
          step=1,bands=['red','green','blue','near infrared'],paths=details))

def tables():
    with np.load(DATA/'sections.npz') as data:
        r,delta,band,source=[data[k] for k in ('breaks','dh','band','source')]
    h=np.cumsum(delta,axis=1,dtype='<i2')
    h=np.where(h==-32768,np.nan,h.astype('f')/16)
    for (key,s,p,n),l,u in zip(sections(),r,r[1:]):
        assert len(s)==u-l
        yield key,s,p,n,h[l:u],band[l:u],source[l:u]

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('cache',type=Path)
    collect(parser.parse_args().cache)
