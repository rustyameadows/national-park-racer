"""Fit the public asphalt. Preserve the measured chain and keep judgement visible.

At 2 m stations compare local colour, near infrared, wheel crossfall and the
contrast to the shoulder. One station in five contributes no local score.
A closed end is two topological lines, a stem and a ring, even if a source
feature draws both without a break.
"""
from pathlib import Path
import numpy as np
import shapely as sh
from scipy.ndimage import gaussian_filter1d as blur, uniform_filter1d as box
from scipy.spatial import cKDTree
from paths import DATA, ZONE, digest, write, read, routes
from transects import tables, SIDES, R
from heights import follow, sample, units

MAIN = ['entrance','loop','drive']
TERMINAL = ['entrance','visitor','grandview','lipan','moran','lava']
LOOPS = ['cinderTurn']+[k+'Turn' for k in TERMINAL]
TIES = {'lava':('loop',None),'cinder':('loop',None),'visitor':('loop',None),
        'grandview':('drive',None),'moran':('drive',None),'lipan':('drive',None),
        'duck':('drive','drive'),'navajo':('drive','drive'),
        'parking':('drive',None),'parkingExit':('parking','drive')}

def smooth(a,sigma,loop=False):
    if loop:
        v=blur(a[:-1],sigma,axis=0,mode='wrap')
        return np.vstack((v,v[0]))
    return blur(a,sigma,axis=0,mode='nearest')

def choose(key,s,h,band,src):
    r,g,b,ir=band.transpose(2,0,1).astype('f')
    rough=np.abs(np.gradient(h,axis=1))
    flat=box(np.minimum(rough,.5),5,axis=1)
    loss=1.25*np.minimum(2.8,flat*15)+np.minimum(1.,box(np.abs(h-box(h,5,axis=1)),5,axis=1)*8)
    # The warm aggregate on the Flagstaff approaches and the nearly
    # neutral grey in the eastern sections have different IR signatures.
    if key=='entrance':
        score=np.maximum(0,(ir-g-2)/18)+np.maximum(0,(r-b-15)/23)+np.abs(g-114)/59
    elif key in ['loop','cinder']:
        score=np.maximum(0,(ir-g+9)/15)+np.maximum(0,(r-b-12)/17)+np.abs(g-(132 if key=='loop' else 111))/52
    else:
        score=np.maximum(0,(ir-g+11)/16)+np.maximum(0,(r-b+2)/23)+np.abs(g-91)/72
    score=np.where(src>0,np.minimum(3.2,score),1.)
    road=box(score,5,axis=1)
    shoulder=.5*(np.roll(road,7,1)+np.roll(road,-7,1))
    cost=loss+1.34*(road-.32*shoulder)
    extent=26 if key in MAIN else 18
    ix=slice(R-extent,R+extent+1)
    candidates=SIDES[ix]
    local=cost[:,ix]+.002*candidates**2
    # A long USFS chord near the saddle sits east of all four bands of
    # pavement. Use the centre of the opposing shoulder pair there.
    if key=='loop':
        local[(s>=19500)&(s<=21900)]-=.0015*candidates**2
    local[np.arange(len(s))%5==2]=0
    dist=candidates[:,None]-candidates
    penalty=1.0*abs(dist)+.82*dist**2
    pick=np.empty_like(local,dtype=np.int16)
    trace=local[0].copy()
    for j in range(1,len(local)):
        trial=trace[:,None]+penalty
        pick[j]=trial.argmin(axis=0)
        trace=trial.min(axis=0)+local[j]
    ix=np.empty(len(s),int)
    ix[-1]=trace.argmin()
    for j in range(len(s)-1,0,-1):ix[j-1]=pick[j,ix[j]]
    return blur(candidates[ix],3.7 if key in MAIN else 2.1,mode='nearest'),score,flat

def metrics(a):
    return np.percentile(a,[50,90,98,100]).round(3).tolist()

def comparison(a,b):
    # Dense target samples bound the additional error by 0.15 m.
    _,p,_=sample(a,1.)
    _,q,_=sample(b,.3)
    return metrics(cKDTree(q).query(p)[0])

def attach(q,idx,dest,spread=16):
    s=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1))]
    delta=dest-q[idx]
    t=np.clip(1-abs(s-s[idx])/max(spread,np.linalg.norm(delta)*4),0,1)
    q+=delta*(t*t*(3-2*t))[:,None]

def finalize(planes,lines):
    ties={}
    for name,(start,end) in TIES.items():
        q=planes[name]
        ties[name]=[]
        for i,target in [(0,start),(-1,end)]:
            if not target:continue
            source=sh.Point(lines[name].coords[i])
            parent=sh.LineString(planes[target])
            dist=parent.project(source)
            if target=='parking' or target=='drive' and name.startswith('parking'):
                dist=parent.length
            dest=np.asarray(parent.interpolate(dist).coords[0])
            gap=np.linalg.norm(dest-q[i])
            attach(q,i,dest)
            ties[name].append(dict(parent=target,index=i,station=round(dist,3),pre_join_gap_m=round(gap,3),
                                   endpoint=dest.round(3).tolist()))
    for name in TERMINAL:
        p=planes[name]
        # The parking return is not a shortcut into the trunk.
        s=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
        end=sh.Point(lines[name].coords[-1])
        j=sh.LineString([*lines[name].coords][:-4]).project(end)
        index=np.argmin(abs(s/s[-1]-j/lines[name].length))
        ring=p[index:].copy()
        attach(ring,-1,ring[0],14)
        if len(ring)<8:raise ValueError((name,len(ring)))
        ring=smooth(ring,1.1,True)
        stem=p[:index+1].copy()
        attach(stem,-1,ring[0])
        planes[name+'Turn']=ring
        planes[name]=stem
        ties[name+'Turn']=dict(parent=name,stem_m=round(sh.LineString(stem).length,3),
                               ring_m=round(sh.LineString(ring).length,3),source_cut_m=round(j,3))
    planes['cinderTurn']+=planes['cinder'][-1]-planes['cinderTurn'][0]
    return ties

def fit():
    planes={};stats={};lines=routes()
    for key,s,p,n,h,band,src in tables():
        offset,spectral,flat=choose(key,s,h,band,src)
        guess=p+n*offset[:,None]
        plan=smooth(guess,4.4 if key in MAIN else 1.7)
        w=np.clip(np.minimum(s,s[-1]-s)/14,0,1)
        plan=guess+(plan-guess)*w[:,None]
        held=np.arange(2,len(s),5)
        col=np.clip(R+np.rint(np.sum((plan-p)*n,axis=1)).astype(int),0,R*2)
        j=col[held]
        stats[key]=dict(metres=float(s[-1]),holdouts=len(held),offset=metrics(abs(offset)),
            slopeBefore=metrics(flat[held,R]),slopeAfter=metrics(flat[held,j]),
            colourBefore=metrics(spectral[held,R]),colourAfter=metrics(spectral[held,j]))
        planes[key]=plan
    for key,g in lines.items():
        if key in planes:continue
        _,p,_=sample(g,1.)
        if key in LOOPS:planes[key]=smooth(p,1.6,True)
        else:
            planes[key]=smooth(p,1.8)
            planes[key][[0,-1]]=p[[0,-1]]
    ties=finalize(planes,lines)
    from controls import overlay
    overlay(planes,ties)
    for name,p in planes.items():
        if name in LOOPS:p[-1]=p[0]
        if not sh.LineString(p).is_simple:print('review intersection',name)
        if name not in stats:continue
        road=sh.LineString(np.vstack((p,planes[name+'Turn'][1:]))) if name in TERMINAL else sh.LineString(p)
        a,b=comparison(lines[name],road),comparison(road,lines[name])
        stats[name].update(sourceToFit=a,fitToSource=b,length=round(road.length,3))
        print(name,stats[name]['slopeBefore'][1],stats[name]['slopeAfter'][1],
              stats[name]['colourBefore'][0],stats[name]['colourAfter'][0],a[-1],b[-1],flush=True)
    file=DATA/'centres.npz'
    np.savez_compressed(file,**{k:np.rint(p*1000).astype('<i8') for k,p in planes.items()})
    write(DATA/'fit.json',dict(file=file.name,sha256=digest(file),bytes=file.stat().st_size,
          ties=ties,statistics=stats,percentiles=[50,90,98,100]))

def fitted():
    with np.load(DATA/'centres.npz') as file:
        return {k:sh.LineString(file[k]/1000.) for k in file.files}

if __name__=='__main__':fit()
