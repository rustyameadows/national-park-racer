"""Fit road centres to the local bench, orthophotos and near-infrared imagery.

All distances are in metres. Keep the signed paths intact for comparison.
Footpaths keep their mapped line apart from the three walking spans. On roads, one section in five has no cost,
so we can check the result against the unscored ground and colour samples.
"""
import numpy as np
import shapely as sh
from scipy.ndimage import gaussian_filter1d as blur, uniform_filter1d as box
from scipy.spatial import cKDTree
from paths import DATA, ZONE, digest, write, read, routes
from transects import R,SIDES,tables
from heights import units,follow,sample
from walkways import align

MAIN={'generals','front','grade','climb','grove','canyon','pass','lake','drives','exit','oak'}
LOOPS={k for k,g in routes().items() if g.is_ring}
# Tie only mapped junctions. Keep footpath approaches separate where the
# official data leave a gap. Parking spaces and walking arrivals may differ.
TIES={
 'grade':(None,'generals'),
 'front':('generals','fork'),
 'grove':('fork',None),
 'crescentLot':('grove','grove'),
 'moro':('front','front'),
 'turn':('moro',None),
 'climb':(None,'grade'),
 'museum':('grade',None),
 'museumLoop':('museum',None),
 'wolverton':('generals',None),
 'shermanParking':('wolverton',None),
 'returnGiant':('giant','giant'),
 'sherman':(None,'giant'),
 'photo':('giant','returnGiant'),
 'accessible':('giant',None),
 'congress':('giant',None),
 'tharp':('crescent',None),
 'roadsLoop':('canyon','canyon'),
 'turnaround':('canyon','canyon'),
 'north':('canyon','canyon'),
 'lodge':('canyon','north'),
 'river':('lodge','lodge'),
 'sentinel':('lodge',None),
 'sentinelLoop':('sentinel',None),
 'swale':('canyon',None),
 'swaleLoop':('swale',None),
 'moraine':('canyon',None),
 'stone':('moraine','moraine'),
 'talus':('zumwalt',None),
 'bank':('falls','zumwalt'),
 'pool':('muir',None),
 'lake':('pass',None),
 'eastLake':('lake',None),
 'lakeside':('eastLake',None),
 'lodgeRoad':('pass',None),
 'campRoad':('pass',None),
 'campEast':('campRoad',None),
 'campWest':('campRoad',None),
 'campLoop':('campWest',None),
 'meadows':('pass',None),
 'lodgeWalk':('parsons','meadows'),
 'soda':('meadows','meadows'),
 'oldRoad':('parsons','meadows'),
 'dog':('dome',None),
 'spur':(None,'dome'),
 'exit':('drives',None),
 'oak':('exit',None),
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
    width=7 if key in ('pass','lake','drives','exit','oak','generals') else 5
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
    sierra=key in {"generals","grade","climb","front","grove","wolverton","turn"}
    extent=19 if sierra else 15
    ix=slice(R-extent,R+extent+1)
    candidates=SIDES[ix]
    penalty=.0038 if sierra else .012 if key in MAIN else .023
    local=cost[:,ix]+penalty*candidates**2
    # A sudden loss of the local bench can mean water below a deck.
    # Respect the stored centre through the gap instead of chasing a bank.
    if not sierra:local[np.min(loss[:,R-4:R+5],axis=1)>3.5]=.06*candidates**2
    # At the return on the western shoulder, two parallel benches fit
    # the same cross section. Keep the lower lane on the way in (seq-reach).
    # At the shaded return in seq-bends the inventory cuts across the
    # hillside north of the road. The only continuous grade lies to its right.
    def anchor(a,b,positions,values,power):
        t=np.clip(np.minimum(s-a,b-s)/15,0.,1.)
        u=np.interp(s,positions,values)
        local[:]+=power*t[:,None]*(candidates-u[:,None])**2
    if key=='climb':
        anchor(7520.,7732.,[7543,7580,7624,7674,7708],[0,-2,-5,-3,-3],.057)
        anchor(11075.,11239.,[11085,11112,11139,11154,11185,11211,11235],[4,5,11,13,11,7,0],.09)
    if key=='lake':
        # The through road stays on the high side of the turnout in tio-basin.
        anchor(1244.,1385.,[1250,1292,1310,1336,1373],[-3,-7,-8,-6,-3],.08)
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


def finalize(planes):
    ties={}
    for k,ends in TIES.items():
        for idx,base in zip([0,-1],ends):
            if not base:continue
            g=sh.LineString(planes[base])
            p=planes[k];d=g.project(sh.Point(p[idx]));dest=follow(g,d)
            # Shared inventory endpoints must remain identical even when
            # the fitted verge projects a few metres along a through road.
            if d<5 or g.length-d<5:
                d=0 if d<5 else g.length
                dest=follow(g,d)
            delta=np.linalg.norm(p[idx]-dest)
            assert delta<23,(k,base,delta)
            attach(p,idx,dest)
            if k in LOOPS:
                attach(p,-1,dest)
                p[-1]=p[0]
            ties.setdefault(k,[]).append(dict(end=idx,base=base,distance=round(d,3),adjustment=round(delta,3)))
    return ties

def fit():
    planes={};stats={};lines=routes()
    for key,s,p,n,h,band,src in tables():
        offset,spectral,flat=choose(key,s,h,band,src)
        guess=p+n*offset[:,None]
        loop=key in LOOPS
        sigma={'pass':6.,'canyon':5.1,'generals':4.,'front':3.3,'grove':3.,
               'grade':3.3,'climb':3.,'lake':4.,'fork':1.9,'north':3.1,'drives':5.,'oak':5.}.get(key,2.15)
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
        if key in LOOPS:planes[key]=smooth(p,1.55,True)
        else:
            planes[key]=smooth(p,1.65)
            planes[key][[0,-1]]=p[[0,-1]]
    planes={k:align(k,v) for k,v in planes.items()}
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
          note='Holdout colour and absolute cross-slope are at unscored sections before final attachment. Source distances use the final line both ways. Millimetre storage does not imply survey precision.'))

def fitted():
    with np.load(DATA/'centres.npz') as file:
        return {k:sh.LineString(file[k]/1000.) for k in file.files}

if __name__=='__main__':fit()
