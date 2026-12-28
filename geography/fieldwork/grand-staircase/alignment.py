"""Fit road centres to the local bench, orthophotos and laser decks.

All distances are in metres. Keep the signed paths intact for comparison.
Footpaths use their mapped line. On roads, one section in five has no cost,
so we can check the result against the unscored ground and colour samples.
"""
import numpy as np
import shapely as sh
from scipy.ndimage import gaussian_filter1d as blur, uniform_filter1d as box
from scipy.spatial import cKDTree
from paths import DATA, ZONE, digest, write, read, routes
import controls
from transects import tables, SIDES, R
from heights import follow, sample, units


MAIN=('highway','burr','fold')
LOOPS=('inspireLot','sunsetLot','fairyLot','navajo','peek','postLot')
WIDTH=dict(park=7,point=6,inspire=5,sunset=6,lodge=5,fairy=5,morning=5,
           highway=7,burr=6,fold=5,post=4,calf=4,upper=3,wolverine=3,notom=5)
# Parent before child. Stubs and overlaid entrances are in controls.py.
TIES={
 'point':('park',None),'inspire':('point','inspireLot'),'sunset':('park','sunsetLot'),
 'fairy':('park','fairyLot'),'lodge':('park','park'),'morning':('lodge',None),
 'under':('rim','peek'),'rise':('lodge','rim'),'trail':('rim','navajo'),
 'queens':('rim','navajo'),'link':('queens','peek'),'window':('sunsetLot','rim'),
 'spur':('sunsetLot','sunsetLot'),'bluff':('inspireLot','rim'),
 'burr':('highway',None),'fold':('burr',None),'post':('fold','postLot'),
 'calf':('highway',None),'falls':('calf',None),'notom':('fold',None),
 'upper':('fold',None),'strike':('upper',None),'surprise':('fold',None),
 'hq':('fold',None),'wolverine':('burr',None)}

def smooth(a,sigma,loop=False):
    if loop:
        v=blur(a[:-1],sigma,axis=0,mode='wrap')
        return np.vstack((v,v[0]))
    return blur(a,sigma,axis=0,mode='nearest')

def choose(key,s,h,band,src):
    r,g,b,ir=band.transpose(2,0,1).astype('f')
    # A local tangent plane is stable at a banked turn and under forest,
    # where a green canopy can completely cover a road in a photo.
    width=WIDTH[key]
    rough=np.nan_to_num(abs(np.gradient(h,axis=1)),nan=1.)
    avg=lambda x,w=width:box(x,w,axis=1)
    flat=avg(np.minimum(rough,.6))
    bend=avg(abs(h-avg(h)))
    loss=1.35*np.minimum(3.,flat*13)+np.minimum(2.5,np.nan_to_num(bend,nan=1.)*14)
    if ZONE[key]=='bry':
        score=abs(g-112)/50+.65*abs(r-b-10)/22
    elif key=='highway':
        score=abs(g-156)/61+abs(r-b-31)/22
    elif key=='burr':
        # Neutral pavement at the bottom of the canyon, with shadows where
        # the walls turn abruptly. East of the narrows the sand turns red.
        score=.64*abs(g-166)/75+abs(r-b-19)/29+.2*abs(r-g-7)/12
    elif key in ('fold','notom'):
        score=abs(g-222)/58+.72*abs(r-b-57)/40
    else:
        score=.45*abs(g-163)/92
    score=np.where(src>0,np.minimum(3.5,score),1.)
    road=avg(score)
    shoulder=.5*(np.roll(road,width+1,1)+np.roll(road,-width-1,1))
    cost=loss+(1.18 if key in MAIN else .83)*(road-.39*shoulder)
    extent=17 if key in MAIN else 12
    ix=slice(R-extent,R+extent+1)
    candidates=SIDES[ix]
    local=cost[:,ix]+(.011 if key in MAIN else .023)*candidates**2
    # The terrain under the bridge measures the river channel, not the road.
    if key=='highway':
        local[(s>6120)&(s<6280)]=.14*candidates**2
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


def finalize(planes,lines):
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

def fit():
    planes={};stats={};lines=routes()
    for key,s,p,n,h,band,src in tables():
        offset,spectral,flat=choose(key,s,h,band,src)
        guess=p+n*offset[:,None]
        loop=key in LOOPS
        sigma={'highway':3.12,'burr':2.66,'fold':1.95,'upper':1.52,'calf':1.42,'post':1.55}.get(key,2.)
        plan=smooth(guess,sigma,loop)
        if not loop:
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
    controls.place(planes)
    for name in stats:
        road=sh.LineString(planes[name])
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
