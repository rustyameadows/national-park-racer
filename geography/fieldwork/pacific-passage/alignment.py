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
from bridges import measured,AXIS
from transects import R,SIDES,tables
from heights import units,follow,sample

MAIN={'cascade','strait','landing','engle','beach'}
LOOPS={k for k,g in routes().items() if g.is_ring}|{'cliffs'}
# Only connect documented junctions. Keep the highway separate from the
# discovery trail under it and the crossing separate from the race circuit.
TIES={
 'vista':('cascade',None),'turnout':('vista','vista'),'gorge':('cascade','cascade'),
 'dam':('cascade',None),'launch':('cascade',None),'camp':('launch','launch'),
 'lakeside':('camp','camp'),'upper':('camp','camp'),'middle':('camp','camp'),
 'north':('cascade',None),'knobLot':('north','north'),'bay':('knobLot','knobLot'),
 'knob':('knobLot',None),'knobView':('knob',None),
 'forest':('camp',None),'inlet':('forest','upper'),
 'rosario':('strait',None),'bowman':('rosario','rosario'),
 'beach':('strait',None),'west':('beach','beach'),'northBeach':('beach',None),
 'northLot':('northBeach','northBeach'),'picnic':('northLot',None),
 'bowmanPath':(None,'point'),'lottie':('point',None),'pointLoop':('lottie','lottie'),
 'cliffs':('head','head'),'light':('point','point'),'goose':('cross',None),
 'summit':('goose','discovery'),
 'engle':('landing',None),'cook':('landing',None),'cemetery':('cook',None),
 'terry':('landing',None),'coupeville':('landing',None),'bluffSouth':('bluff','shore'),
 'hohCamp':('hohRoad',None),'hohLoop':('hohCamp','hohCamp'),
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
    width={'cascade':7,'strait':7,'landing':6,'engle':6,'beach':6}.get(key,5)
    avg=lambda x,w=width:box(x,w,axis=1)
    # A moderate uniform crossfall is valid. Large changes of slope imply an edge.
    slope=abs(np.gradient(h,axis=1))
    flat=avg(np.minimum(slope,.65))
    bend=avg(abs(h-avg(h)))
    loss=np.minimum(3.,flat*16)+np.minimum(2.,bend*12)
    # Deciduous crowns and green verges can be as bright as the road in RGB.
    # The near-infrared band separates them, even in shadow.
    green=np.clip((ir-g-15)/45,0,2)
    chroma=np.clip((abs(r-b)+.8*abs(2*g-r-b)-13)/55,0,1.5)
    score=np.where(src>0,1.6*green+.58*chroma+.31*abs(g-162)/70,1.)
    road=avg(score)
    shoulder=.5*(np.roll(road,width+1,1)+np.roll(road,-width-1,1))
    cost=loss+1.33*(road-.38*shoulder)
    extent=15
    ix=slice(R-extent,R+extent+1)
    candidates=SIDES[ix]
    penalty=.012 if key in MAIN else .023
    local=cost[:,ix]+penalty*candidates**2
    # Road heights collapse to the water here. Deck returns replace these sections below.
    for name,span in read('data/spans.json')['spans'].items():
        if span['key']!=key:continue
        lo,hi=span['bounds']
        local[(s>=lo-5)&(s<=hi+5)]=.04*candidates**2
    # The flat farm bench above the shore is separated from Hill Road by a wall.
    # The 2023 landing photo follows the lower bend. Retain the NPS line there.
    if key=='landing':
        t=np.clip(np.minimum(s-3180,4130-s)/45,0,1)
        local+=t[:,None]*.55*candidates**2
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
    return blur(candidates[ix],2.9 if key in MAIN else 1.9,mode='nearest'),score,flat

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


def insert(v,plan,margin=24):
    g=sh.LineString(v)
    s=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(v,axis=0),axis=1))]
    a,b=sh.line_locate_point(g,sh.points(plan[[0,-1]]))
    assert b>a,(a,b)
    # Keep a buffer of original, correctly directed road on each side.
    # A Hermite transition matches the deck's tangent at the join.
    from scipy.interpolate import CubicHermiteSpline
    def join(f,t):
        x=f[-1];y=t[0];dist=np.linalg.norm(y-x)
        u=units(f[-1]-f[-min(len(f),4)])
        w=units(t[min(3,len(t)-1)]-t[0])
        return CubicHermiteSpline([0,dist],[x,y],[u,w])(np.linspace(0,dist,max(4,round(dist/1.6)))[1:-1])
    head=v[s<a-margin];tail=v[s>b+margin]
    assert len(head)>1 and len(tail)>1
    return np.vstack((head,join(head,plan),plan,join(plan,tail),tail))


def round_turns(k,s,guess,plan):
    # Protect the short brake and turn at the foot of the bluff. Smoothing
    # both legs together crosses the inside of the bend in the 2023 photo.
    if k=='landing':
        # At the prairie intersections a modest lead-in is enough. Leave the
        # photographed double bend on the descent in its original alignment.
        for at in [2034,6092,6628]:
            w=np.clip((45-abs(s-at))/22,0,1)
            plan+=w[:,None]*(smooth(guess,7.1,True)-plan)
        centre=np.array([521693.5,5337706.7])
        angle=np.radians(np.linspace(-135.,-290.,43))
        arc=centre+8.45*np.column_stack((np.cos(angle),np.sin(angle)))
        plan=insert(plan,arc,25)
    if k=='beach':
        # The first section in shade has two abrupt right-angle vertices in
        # the inventory. Limit the rounding to the entrance before the lake.
        w=np.clip((225-s)/40,0,1)
        plan+=w[:,None]*(smooth(guess,6.25)-plan)
    return plan

def island(planes):
    # Both decks are straight. Fit the corner on Pass Island *between*
    # their abutments. An unconstrained smoothing pass bends the last bays.
    from scipy.interpolate import CubicHermiteSpline
    decks=measured()
    p=planes['strait']
    a,b=decks['canoe'][:,:2],decks['pass'][:,:2]
    l=np.argmin(np.linalg.norm(p-a[-1],axis=1))
    r=np.argmin(np.linalg.norm(p-b[0],axis=1))
    assert 50<np.linalg.norm(p[l]-p[r])<80
    length=np.linalg.norm(p[l]-p[r])
    d=np.array([units(a[-1]-a[-2]),units(b[1]-b[0])])
    curve=CubicHermiteSpline([0.,length],p[[l,r]],d)(np.linspace(0.,length,61))
    planes['strait']=np.vstack((p[:l],curve,p[r+1:]))

def finalize(planes):
    ties={}
    for k,ends in TIES.items():
        for idx,base in zip([0,-1],ends):
            if not base:continue
            g=sh.LineString(planes[base])
            p=planes[k];d=g.project(sh.Point(p[idx]));dest=follow(g,d)
            delta=np.linalg.norm(p[idx]-dest)
            assert delta<23,(k,base,delta)
            attach(p,idx,dest)
            ties.setdefault(k,[]).append(dict(end=idx,base=base,distance=round(d,3),adjustment=round(delta,3)))
    return ties

def fit():
    planes={};stats={};lines=routes()
    for key,s,p,n,h,band,src in tables():
        offset,spectral,flat=choose(key,s,h,band,src)
        guess=p+n*offset[:,None]
        loop=key in LOOPS
        sigma={'cascade':5.8,'strait':5.6,'landing':3.5,'engle':4.,'beach':4.1}.get(key,2.15)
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
        planes[key]=round_turns(key,s,guess,plan)
    for key,g in lines.items():
        if key in planes:continue
        if key in ('moss','mini','river','spruce','taft','spruceIn','ferry'):
            planes[key]=np.asarray(g.coords).copy()
            continue
        _,p,_=sample(g,1.)
        if key in LOOPS:planes[key]=smooth(p,1.55,True)
        else:
            planes[key]=smooth(p,1.65)
            planes[key][[0,-1]]=p[[0,-1]]
    for name,deck in measured().items():
        key=AXIS[name]
        planes[key]=insert(planes[key],deck[:,:2],18 if name=='arm' else 22)
    island(planes)
    ties=finalize(planes)
    for name in stats:
        road=sh.LineString(planes[name])
        a,b=comparison(lines[name],road),comparison(road,lines[name])
        stats[name].update(sourceToFit=a,fitToSource=b,length=round(road.length,3))
        print(name,stats[name]['slopeBefore'][1],stats[name]['slopeAfter'][1],
              stats[name]['colourBefore'][0],stats[name]['colourAfter'][0],a[-1],b[-1],flush=True)
    file=DATA/'centres.npz'
    np.savez_compressed(file,**{k:np.rint(p*1000).astype('<i8') for k,p in planes.items()})
    for k,g in fitted().items():
        assert g.is_simple and g.is_ring==(k in LOOPS),(k,g.is_simple,g.is_ring)
    write(DATA/'fit.json',dict(file=file.name,sha256=digest(file),bytes=file.stat().st_size,
          ties=ties,percentiles=[50,90,98,100],roads=stats,
          note='Holdout colour and absolute cross-slope are at unscored sections before deck insertion and attachment. Source distances use the final line both ways. Millimetre storage does not imply survey precision.'))

def fitted():
    with np.load(DATA/'centres.npz') as file:
        return {k:sh.LineString(file[k]/1000.) for k in file.files}

if __name__=='__main__':fit()
