"""Fit the public inventory to a paint-neutral road bench. Keep both versions.

Positive offsets point to the driver's right. Never substitute an embankment
for a tunnel deck. The selection is a design estimate, not an agency survey.
"""
import numpy as np
from scipy.ndimage import gaussian_filter1d as blur, uniform_filter1d as box
from scipy.interpolate import CubicSpline
import shapely as sh
from paths import DATA, HERE, digest, write, read
from capture import routes
from heights import sample, follow, fine, ground, units
from transects import tables, AXES, SIDES

MAIN=['boquillas','chisos','ross','santa','west','village']
GRAVEL=['old','oak','hot','dugout','landing']
LOOPS=['boquillasEnd','villageTurn','sotolTurn','muleTurn','santaEnd','santaTurn','campEnd','cottonEnd','landingEnd','window']
# Pass-through intersections have priority over branches. Each link follows
# the fielded line to its surveyed split instead of jumping to a menu pin.
TIES={
    'boquillas':('village',None),'rgv':('village',None),'west':('village',None),
    'chisos':('west',None),'ross':('west',None),'santa':('ross',None),
    'old':('santa','west'),'sotol':('ross',None),'santaView':('santa',None),
    'boquillasView':('boquillas',None),'villageView':('boquillas',None),
    'lowerBasin':('chisos',None),'mule':('ross',None),'burro':('ross',None),
    'castolon':('ross',None),'oak':('ross',None),'cottonwood':('santa',None),
    'landing':('santa',None),'dugout':('village',None),'hot':('village',None),
    'rimTurn':('village',None),'daniels':('rgv',None),'camp':('rgv',None),
    'boquillasEnd':('boquillas','boquillas'),'santaEnd':('santa','santa'),
    'villageTurn':('villageView','villageView'),'sotolTurn':('sotol','sotol'),
    'muleTurn':('mule','mule'),'santaTurn':('santaView','santaView'),
    'campEnd':('camp','camp'),'cottonEnd':('cottonwood','cottonwood'),'landingEnd':('landing','landing'),
}
def smooth(a,sigma,loop=False):
    if loop:
        q=blur(a[:-1],sigma,axis=0,mode='wrap')
        return np.vstack((q,q[0]))
    return blur(a,sigma,axis=0,mode='nearest')

def choose(key,s,h,band,src):
    # Compare opposite shoulders and crossfall. Paved surfaces tend to be
    # less red than the ground with modest IR and a flat four-metre core.
    # NIR alone misses pale chip seal and picks up shaded rock.
    r,g,b,ir=band.transpose(2,0,1).astype('f')
    rough=np.abs(np.gradient(h,axis=1))
    flat=box(np.minimum(rough,.55),5,axis=1)
    slope=np.minimum(2.8,flat*13)
    residual=np.abs(h-box(h,5,axis=1))
    loss=slope*1.15+np.minimum(1.,box(residual,5,axis=1)*6)
    gravel=key in GRAVEL
    if gravel:
        spectral=np.maximum(0,(ir-g-12)/40)+np.maximum(0,(140-g)/48)
    else:
        spectral=np.maximum(0,(ir-g+7)/21)+np.maximum(0,(r-b-26)/31)+np.abs(g-125)/64
    spectral=np.where(src>0,np.minimum(2.9,spectral),1.)
    road=box(spectral,5,axis=1)
    shoulder=.5*(np.roll(road,6,1)+np.roll(road,-6,1))
    cost=loss+(.46 if gravel else 1.28)*(road-.27*shoulder)
    extent=18 if key in MAIN else 12
    candidates=SIDES[24-extent:25+extent]
    local=cost[:,24-extent:25+extent]+.0025*candidates**2
    # Short culverts and every fifth station are excluded from the fit.
    # Use those observations to test the final curve on independent sections.
    local[np.arange(len(s))%5==2]=0
    if key=='village':local[(s>29806)&(s<29923)]=0
    dist=candidates[:,None]-candidates
    penalty=1.2*abs(dist)+.80*dist**2
    pick=np.empty_like(local,dtype=np.int16)
    trace=local[0].copy()
    for j in range(1,len(local)):
        trial=trace+penalty
        pick[j]=trial.argmin(axis=1)
        trace=trial.min(axis=1)+local[j]
    ix=np.empty(len(s),int)
    ix[-1]=trace.argmin()
    for j in range(len(s)-1,0,-1):ix[j-1]=pick[j,ix[j]]
    offset=candidates[ix]
    if key=='village':
        across=(s>=29800)&(s<=29927)
        offset[across]=np.interp(s[across],s[~across],offset[~across])
    return blur(offset,4.,mode='nearest'),spectral,flat

def fit():
    results={};planes={};stats={}
    for key,s,p,n,h,band,src in tables():
        offset,spectral,flat=choose(key,s,h,band,src)
        # Continuous shape without rounding away the Chisos hairpins.
        guess=p+n*offset[:,None]
        width=3.0 if key in MAIN else 2.
        plan=smooth(guess,width)
        w=np.clip(np.minimum(s,s[-1]-s)/14,0,1)
        plan=guess+(plan-guess)*w[:,None]
        if key=='village':
            # No lidar inside. Use an interpolated axis through the limestone.
            span=(s>=29778)&(s<=29956)
            plan[span]=np.stack([np.interp(s[span],s[~span],v[~span]) for v in plan.T],axis=1)
        i=np.arange(2,len(s),5)
        held=i if key!='village' else i[(s[i]<29780)|(s[i]>29952)]
        col=np.clip(24+np.rint(np.sum((plan-p)*n,axis=1)).astype(int),0,48)
        j=col[held]
        def metrics(v):
            return np.percentile(v,[50,90,98,100]).round(3).tolist()
        stats[key]=dict(metres=float(s[-1]),holdouts=len(held),offset=metrics(abs(offset)),
            slopeBefore=metrics(flat[held,24]),slopeAfter=metrics(flat[held,j]),
            colourBefore=metrics(spectral[held,24]),colourAfter=metrics(spectral[held,j]))
        planes[key]=plan
        results[key]=offset
    # Other paths keep their original placement, with only small local fairing.
    lines=routes()
    for key,g in lines.items():
        if key in planes:continue
        s,p,_=sample(g,1.)
        if key in LOOPS:
            planes[key]=smooth(p,1.6,True)
        else:
            planes[key]=smooth(p,1.25)
            planes[key][[0,-1]]=p[[0,-1]]
    ties={}
    for name,(start,end) in TIES.items():
        q=planes[name]
        s=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1))]
        ties[name]=[]
        for index,target in [(0,start),(-1,end)]:
            if not target:continue
            orig=sh.Point(lines[name].coords[index])
            reference=lines[target]
            d=reference.project(orig)
            near=reference.interpolate(d).distance(orig)
            if near>.15:raise ValueError(('tie',name,index,target,near))
            # The target samples are centred on evenly spaced survey stations.
            parent=planes[target]
            step=d/reference.length*(len(parent)-1)
            dest=np.array([np.interp(step,np.arange(len(parent)),v) for v in parent.T])
            delta=dest-q[index]
            t=np.clip(1-abs(s-s[index])/min(s[-1]*.47,22+3*np.linalg.norm(delta)),0,1)
            q+=delta*(t*t*(3-2*t))[:,None]
            ties[name].append(dict(parent=target,index=index,source_m=round(d,3),gap=round(near,3),
                                   shift=delta.round(3).tolist(),endpoint=dest.round(3).tolist()))
    for name,p in planes.items():
        if name in LOOPS: p[-1]=p[0]
        if not np.isfinite(p).all():raise ValueError(('nonfinite',name))
        if not sh.LineString(p).is_simple: print('review intersection',name)
        if name not in stats:continue
        # Symmetric discrepancy, including interpolated samples between the raw vertices.
        g=lines[name]
        road=sh.LineString(p)
        a=distance(g,road);b=distance(road,g)
        stats[name].update(sourceToFit=a,fitToSource=b,length=round(road.length,3))
        print(name,stats[name]['slopeBefore'][:2],stats[name]['slopeAfter'][:2],
            stats[name]['colourBefore'][0],stats[name]['colourAfter'][0],a[-1],b[-1],flush=True)
    file=DATA/'centres.npz'
    np.savez_compressed(file,**{k:np.rint(p*1000).astype('<i8') for k,p in planes.items()})
    write(DATA/'fit.json',dict(file=file.name,sha256=digest(file),bytes=file.stat().st_size,
        ties=ties,statistics=stats,percentiles=[50,90,98,100]))

def distance(a,b):
    s,p,_=sample(a,1.)
    # Densely sampled target bounds the upward error by half a sample.
    from scipy.spatial import cKDTree
    _,q,_=sample(b,.3)
    return np.percentile(cKDTree(q).query(p)[0],[50,90,98,100]).round(3).tolist()

def fitted():
    with np.load(DATA/'centres.npz') as file:
        return {k:sh.LineString(file[k]/1000.) for k in file.files}

if __name__=='__main__':fit()
