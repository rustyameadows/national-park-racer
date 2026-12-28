"""Fit road centres to the local bench, orthophotos and original Cedar Mesa survey.

All distances are in metres. Keep the signed paths intact for comparison.
Footpath exceptions are listed in controls.py. On roads, one section in five has no cost,
so we can check the result against the unscored ground and colour samples.
"""
import numpy as np
import shapely as sh
from scipy.ndimage import gaussian_filter1d as blur, uniform_filter1d as box
from scipy.spatial import cKDTree
from paths import DATA, ZONE, digest, write, read, routes
from paths import BELT,cedar
from controls import local,lot,TIES as SHORT
from transects import tables, SIDES, R
from heights import follow, sample, units


MAIN=('rim','eastRim','drive','valley','dug')
LOOPS=('circle',)
GRAVEL=('muley','dug','valley','eastRim','rimWest','rimCut')
WIDTH={k:(5 if k in GRAVEL else 7) for k in MAIN}
TIES={
    'return':('valley',None),'south261':('return','valley'),'east':(None,'valley'),'mexican':('return',None),
    'neck':('south261',None),'ascent':('valley',None),'muley':(None,'ascent'),
    'high':('ascent',None),'bear':('high',None),'gate':('bear',None),'visitor':('gate',None),
    'lot':('visitor','visitor'),'lotEast':('lot','lot'),'nature':('lotEast',None),
    'camp':('visitor',None),'circle':('camp','camp'),
    'driveIn':('visitor','drive'),'driveOut':('drive','visitor'),
    'sipapu':('drive',None),'upper':('drive',None),'kachina':('drive',None),
    'owachomo':('drive',None),'under':('owachomo',None),
    'mesa':('drive','drive'),'south':('drive','mesa'),**SHORT,
}

def smooth(a,sigma,loop=False):
    if loop:
        v=blur(a[:-1],sigma,axis=0,mode='wrap')
        return np.vstack((v,v[0]))
    return blur(a,sigma,axis=0,mode='nearest')

def choose(key,s,h,band,src):
    r,g,b,ir=band.transpose(2,0,1).astype('f')
    # A local tangent plane is stable at a banked turn and under forest,
    # where a green canopy can completely cover a road in a photo.
    width=WIDTH.get(key,5 if key in GRAVEL or key in ('lot','camp','circle') else 7)
    rough=np.nan_to_num(abs(np.gradient(h,axis=1)),nan=1.)
    avg=lambda x,w=width:box(x,w,axis=1)
    flat=avg(np.minimum(rough,.6))
    bend=avg(abs(h-avg(h)))
    loss=1.35*np.minimum(3.,flat*13)+np.minimum(2.5,np.nan_to_num(bend,nan=1.)*14)
    if key in GRAVEL:
        score=.62*abs(g-189)/52+.41*abs(r-b-60)/35+.25*abs(ir-g-15)/52
    else:
        # Neutral asphalt is considerably less red than the soil. A large
        # infrared response places a candidate in foliage along the edge.
        score=.63*abs(g-129)/68+.84*abs(r-b-8)/37+.15*np.maximum(0,ir-r)/32
    score=np.where(src>0,np.minimum(3.5,score),1.)
    road=avg(score)
    shoulder=.5*(np.roll(road,width+1,1)+np.roll(road,-width-1,1))
    cost=loss+(1.18 if key in MAIN else .83)*(road-.39*shoulder)
    if key in BELT:return np.zeros_like(s),score,flat
    extent=17 if key in MAIN else 12
    ix=slice(R-extent,R+extent+1)
    candidates=SIDES[ix]
    local=cost[:,ix]+(.011 if key in MAIN else .023)*candidates**2
    local[np.arange(len(s))%5==2]=0
    dist=candidates[:,None]-candidates
    penalty=.68*abs(dist)+.74*dist**2
    pick=np.empty_like(local,dtype=np.int16)
    trace=local[0].copy()
    for j in range(1,len(local)):
        trial=trace[:,None]+penalty
        pick[j]=trial.argmin(axis=0)
        trace=trial.min(axis=0)+local[j]
    ix=np.empty(len(s),int)
    ix[-1]=trace.argmin()
    for j in range(len(s)-1,0,-1):ix[j-1]=pick[j,ix[j]]
    return blur(candidates[ix],2.45 if key in MAIN else 1.8,mode='nearest'),score,flat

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


def finalize(planes):
    ties={}
    for k,ends in TIES.items():
        for idx,base in zip([0,-1],ends):
            if not base:continue
            g=sh.LineString(planes[base])
            p=planes[k]
            d=g.project(sh.Point(p[idx]))
            dest=follow(g,d)
            assert np.linalg.norm(p[idx]-dest)<28,(k,base,np.linalg.norm(p[idx]-dest))
            attach(p,idx,dest)
            ties.setdefault(k,[]).append(dict(end=idx,base=base,distance=round(d,3)))
    return ties

def join(a,b,trim=0.):
    # A designed bend through the visitor forecourt. Leave the last
    # twenty metres toward the overlook for a short walk.
    la,lb=sh.LineString(a),sh.LineString(b)
    station=la.project(sh.Point(b[0]))
    if trim==0:
        assert np.linalg.norm(a[-1]-b[0])<.01
        return np.vstack([a,b[1:]])
    from shapely.ops import substring
    left=np.asarray(substring(la,0,station-trim).coords)
    right=np.asarray(substring(lb,trim,lb.length).coords)
    p=left[-1];q=right[0]
    head=p+units(p-left[-2])*trim*.70
    tail=q-units(right[1]-q)*trim*.70
    t=np.linspace(0.,1.,65)[1:-1,None]
    turn=(1-t)**3*p+3*(1-t)**2*t*head+3*(1-t)*t**2*tail+t**3*q
    return np.vstack([left,turn,right])

def composed(src):
    # Timer runs towards the mesa. Reuse Cedar's shelf edits in their
    # original order before reversing the resulting chain.
    d=dict(src)
    d['valley']=sh.reverse(d['valley'])
    d['ascent']=sh.LineString(np.vstack([np.asarray(d[k].coords)[::-1][0 if k=='base' else 1:]
                                         for k in ['base','dug','mesaTop']]))
    x=d['rim'];y=d['eastRim']
    from shapely.ops import substring
    d['neck']=sh.LineString([*substring(x,0,x.project(sh.Point(y.coords[0]))).coords,*list(y.coords)[1:]])
    return d

def fit():
    planes={};stats={};lines=routes()
    pinned=cedar('design')
    for key,s,p,n,h,band,src in tables():
        offset,spectral,flat=choose(key,s,h,band,src)
        guess=p+n*offset[:,None]
        loop=key in LOOPS
        sigma={'rim':2.9,'high':2.8,'drive':2.5,'eastRim':2.2,'lot':1.18,'circle':1.3}.get(key,2.)
        plan=smooth(guess,sigma,loop)
        if not loop:
            w=np.clip(np.minimum(s,s[-1]-s)/14,0,1)
            plan=guess+(plan-guess)*w[:,None]
        if key in BELT:
            plan=np.asarray(pinned[key].coords).copy()
            # Project locally even where the road doubles back. These
            # sections test Cedar Mesa. They do not steer its centreline.
            _,dense,_=sample(pinned[key],.3)
            nearest=dense[cKDTree(dense).query(p)[1]]
            offset=np.sum((nearest-p)*n,axis=1)
        held=np.arange(2,len(s),5)
        col=np.clip(R+np.rint((offset if key in BELT else np.sum((plan-p)*n,axis=1))).astype(int),0,R*2)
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

    for name in stats:
        road=sh.LineString(planes[name])
        a,b=comparison(lines[name],road),comparison(road,lines[name])
        stats[name].update(sourceToFit=a,fitToSource=b,length=round(road.length,3))
        print(name,stats[name]['slopeBefore'][1],stats[name]['slopeAfter'][1],
              stats[name]['colourBefore'][0],stats[name]['colourAfter'][0],a[-1],b[-1],flush=True)
    planes['neck']=join(planes.pop('rim'),planes.pop('eastRim'),37.)
    planes['valley']=planes['valley'][::-1]
    legs=[planes.pop(k)[::-1] for k in ['base','dug','mesaTop']]
    planes['ascent']=join(join(*legs[:2]),legs[2])
    for k in ('rimWest','rimCut','link'):del planes[k]
    local(planes)
    planes['lot']=lot(planes['lot'])
    ties=finalize(planes)
    lines=composed(lines)
    for k in ('ascent','neck','lot','lotEast','upper','nature'):
        road=sh.LineString(planes[k])
        stats[k]={**stats.get(k,{}),**dict(metres=lines[k].length,length=road.length,sourceToFit=comparison(lines[k],road),
                      fitToSource=comparison(road,lines[k]))}
    for k,p in planes.items():
        assert sh.LineString(p).is_simple,k
    file=DATA/'centres.npz'
    np.savez_compressed(file,**{k:np.rint(p*1000).astype('<i8') for k,p in planes.items()})
    write(DATA/'fit.json',dict(file=file.name,sha256=digest(file),bytes=file.stat().st_size,
          ties=ties,statistics=stats,percentiles=[50,90,98,100]))

def fitted():
    with np.load(DATA/'centres.npz') as file:
        return {k:sh.LineString(file[k]/1000.) for k in file.files}

if __name__=='__main__':fit()
