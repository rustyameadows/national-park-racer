"""Test two camera heights and preserve the first visible wedge, not just a summit pin."""
from pathlib import Path
from functools import lru_cache
import argparse
import numpy as np
from scipy.ndimage import gaussian_filter1d
from paths import HERE, AREA, features, write
from heights import follow, sample, units, ground, coarse, bearing
from plan import VIEWS, TARGETS, TERRAIN_LOOKS, survey
from crowns import mask

@lru_cache(None)
def targets():
    f=features()
    return {**{k:np.array(f[i].geoms[j].coords[0]) for k,(i,j) in TARGETS.items()},
            **{k:np.array(p,dtype=float) for k,p in TERRAIN_LOOKS.items()}}

def sight(area,p,level,aim):
    distance=np.linalg.norm(aim-p)
    along=np.r_[np.arange(2.,min(distance,200.),1.),np.arange(200.,min(distance,1600.),4.),
                np.arange(1600.,distance,12.),distance]
    q=p+along[:,None]*units(aim-p)
    y=ground(area,q)
    if not np.isfinite(y).all():raise ValueError(('extend horizon',area,p,aim))
    close=along<300
    trees=mask(area,q[close])
    bounds=along<distance-10
    result=[]
    for height in [1.15,3.4]:
        a=np.degrees(np.arctan2(y-level-height,along))
        pos=int(a[bounds].argmax())
        envelope=a.copy()
        envelope[close]=np.degrees(np.arctan2(y[close]+np.nan_to_num(trees)-level-height,along[close]))
        index=int(envelope[bounds].argmax())
        result.append(dict(eye=height,distance=round(float(distance),1),target=round(float(a[-1]),3),
                    high=round(float(a[pos]),3),highAt=round(float(along[pos]),1),
                    margin=round(float(a[-1]-a[pos]),3),coverSamples=int(np.isfinite(trees).sum()),
                    envelopeHighAt=round(float(along[index]),1),envelopeMargin=round(float(a[-1]-envelope[index]),3)))
    return result

def look(area,title,path,at,target):
    g=survey()[path]
    p=follow(g,at)
    h=float(ground(area,p))
    direction=bearing(follow(g,at+6)-follow(g,at-6))
    aim=targets()[target]
    head=bearing(aim-p)
    low,chase=sight(area,p,h,aim)
    ref=TARGETS.get(target)
    return dict(name=title,path=path,station=at,utm=p.round(3).tolist(),altitude=round(h,3),
                forward=round(float(direction),2),target=target,id=ref[0] if ref else None,
                index=ref[1] if ref else None,aim=aim.round(3).tolist(),bearing=round(float(head),3),
                turn=round(float((head-direction+180)%360-180),2),low=low,chase=chase)

def approach(key,a,b,spacing=4):
    g=survey()[key];stations=np.arange(a,b+.1,spacing)
    p=follow(g,stations);y=ground('rim',p)
    yaw=bearing(follow(g,stations+7)-follow(g,stations-7))
    rays=np.arange(-36.,37.,2.)
    theta=np.radians(yaw[:,None]+rays)
    vec=np.stack([np.sin(theta),np.cos(theta)],axis=-1)
    d=np.r_[np.arange(3,200,1.),np.arange(200,600,6.),np.arange(600,2000,12.),
            np.arange(2000,6500,45.),np.arange(6500,25001,90.)]
    allrows=[]
    for i in range(0,len(stations),12):
        cut=np.s_[i:i+12]
        q=p[cut,None,None,:]+vec[cut,:,None,:]*d[None,None,:,None]
        yy=ground('rim',q)
        if not np.isfinite(yy).all():raise ValueError('horizon coverage')
        cover=mask('rim',q[:,:,:197])
        rows=[stations[cut],*p[cut].T,y[cut],yaw[cut]]
        for eye in [1.15,3.4]:
            slope=np.degrees(np.arctan2(yy-y[cut,None,None]-eye,d))
            wall=slope[:,:,d>=6500].max(axis=-1)
            # Sky-to-rim angular span visible above the first 1.5 km,
            # capped so a steep dip cannot dominate the mean.
            for upper in (False,True):
                if upper:
                    slope[:,:,:197]=np.degrees(np.arctan2(yy[:,:,:197]+np.nan_to_num(cover)-y[cut,None,None]-eye,d[:197]))
                near=slope[:,:,d<1500].max(axis=-1)
                band=np.clip(wall-near,0.,18.)
                rows.extend([band.mean(axis=-1),np.mean(band>=2.,axis=-1),
                             np.mean(band[:,12:25],axis=-1)])
        rows.append(np.mean(np.isfinite(cover),axis=(1,2)))
        allrows.extend(np.stack(rows,axis=1).round(4).tolist())
    return allrows

def build(dest):
    views={k:[look(AREA[k],*v) for v in group] for k,group in VIEWS.items()}
    write(dest/'profiles/sightlines.json',views)
    names=['station','E','N','bare','bearing']
    for eye in ['low','chase']:
        for setting in ['ground','envelope']:
            names.extend([eye+'_'+setting+'_'+k for k in ['gap','fraction','centre']])
    names.append('sampled')
    sweeps={}
    for k,a,b in [('approach',7440,7960),('moranTurn',12,192),('lipanTurn',6,178)]:
        sweeps[k]=approach(k,a,b)
        t=np.array(sweeps[k])
        order=np.argsort(t[:,14])[-4:]
        print(k,'most open high envelope',t[order][:,[0,4,11,14,15,16,17]].tolist())
    write(dest/'profiles/reveal.json',dict(columns=names,ground_distance=1500,horizon_m=[6500,25000],
          eyes=[1.15,3.4],fan_deg=[-36,36,2],cover_m=[3,199],units='angular gap in degrees, fraction with 2+ degrees, central +/-12 degrees',
          sweeps=sweeps))

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output',type=Path,default=HERE)
    build(parser.parse_args().output)
