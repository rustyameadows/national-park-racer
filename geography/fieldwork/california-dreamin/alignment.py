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
from bridges import measured, PICKS
from transects import tables, SIDES, R
from heights import follow, sample, units


MAIN=('bald','one','snake','pch')
LOOPS=('grove','parking','window','heeser','willow','keepers')
# Ground width of the bench being looked for, not a visible road dimension.
WIDTH=dict(bald=5,creek=4,heeser=5,village=6,spur=4,one=7,snake=5,pch=12,
           beach=5,camp=4,tent=3,**{'return':3})
TIES={
 'creek':('bald','parking'),'lower':('parking',None),
 'approach':(None,'grove'),'berry':('grove',None),
 'spur':('heeser',None),'village':('heeser','heeser'),
 'arch':('bluffs','window'),'main':('window','village'),
 'ukiah':('village','village'),'albion':('village','village'),
 'kasten':('village','heeser'),'william':('ukiah','heeser'),'ford':('ukiah','heeser'),
 'calpella':('village','kasten'),
 'switch':('station','station'),'link':('station','keepers'),
 'snake':(None,'pch'),'beach':('pch',None),'camp':('beach',None),
 'tent':('camp','camp'),'return':('camp','camp'),
 'trail':('beach','willow'),'ridge':('willow',None)}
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
    colour=ZONE[key]
    if colour=='red':
        score=.23*np.maximum(0,(ir-g+2)/18)+abs(g-129)/136
    elif colour=='men':
        score=np.maximum(0,(ir-g+34)/24)+abs(g-198)/57+.4*abs(r-b-21)/24
    elif colour=='sur':
        score=np.maximum(0,(ir-g+52)/22)+abs(g-204)/48+abs(r-b-3)/22
    else:
        score=np.maximum(0,(ir-g+(27 if key=='snake' else 17))/24)+abs(g-166)/85+abs(r-b-17)/42
        if key in ('camp','tent','return'):score*=.38
    score=np.where(src>0,np.minimum(3.5,score),1.)
    road=avg(score)
    shoulder=.5*(np.roll(road,width+2,1)+np.roll(road,-width-2,1))
    cost=loss+1.32*(road-.39*shoulder)
    if key=='one':
        # Where the highway has two painted lines, a bright yellow pair
        # between cool grey wheel paths is better evidence than a level
        # bench. At turnouts even a wide patch of gravel can be flat.
        warm=r-b
        stripe=np.clip((warm-avg(warm,7)-7)/20,0.,1.)*np.clip((g-140)/40,0,1)
        lane=np.clip((11-warm)/18,0,1)*np.clip(1.-abs(g-190)/62.,0,1)
        lane=avg(lane,3)
        both=.5*(np.roll(lane,2,1)+np.roll(lane,-2,1))
        cost=.63*cost-1.05*avg(stripe,3)-2.4*both-.92*stripe*both
        # A banked road produces a uniform lateral slope. Prefer it to
        # an equally smooth level line beyond the edge of the shoulder.
        cost-=.65*np.clip((.2-flat)/.18,0,1)
    extent=26 if key in MAIN else 17
    ix=slice(R-extent,R+extent+1)
    candidates=SIDES[ix]
    local=cost[:,ix]+(.00055 if key=='one' else .0025 if key in MAIN else .006)*candidates**2
    # These sections are elevated. Neither bare ground nor a vehicle roof
    # is suitable evidence here. The independent laser axes take over.
    for _,road,l,u,_ in PICKS.values():
        if key!=road:continue
        if key=='beach':local[(s>375)&(s<440)]=0
        local[(s>=l)&(s<=u)]*=.85
    if key=='bald':local[:28]=.25*candidates**2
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

def control(planes):
    # Leo Carrillo has three genuine road decks. The public inventory
    # also invents a pair of level junctions where Beach Road passes
    # under the highway. Keep the two levels separate at this crossing.
    from scipy.interpolate import CubicSpline
    def curve(x):
        d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(x,axis=0),axis=1))]
        return CubicSpline(d,x,bc_type='natural')(np.linspace(0,d[-1],round(d[-1]/1.6)))
    spans=measured()
    for k,points in spans.items():
        if k in ('campground','park'):continue
        name=PICKS[k][1]
        planes[name]=insert(planes[name],points[:,:2],36 if name=='one' else 44)
    # Controls on leo-sequit and leo-valley, overlaid with the laser points.
    a=spans['park'][:,:2]
    bend=np.array([[401.,934.],[396.6,929.],[395.3,924.],[397.,918.],[410.,898.],
        [423.,878.],[431.9,864.],[442.,850.],[450.,835.],[451.,822.],
        [449.,813.],[444.,804.],[437.,797.],[426.,791.],[411.,788.],[390.,788.]])+[321000,3768000]
    planes['beach']=insert(planes['beach'],curve(np.vstack((a[0],a[6],a[-1],bend))),19)
    b=spans['campground'][:,:2]
    turns=np.array([[427.,895.],[426.,916.],[425.,931.],[391.,959.],[390.,974.],[394.,992.]])+[321000,3769000]
    planes['camp']=insert(planes['camp'],curve(np.vstack((turns[:3],b[0],b[7],b[-1],turns[3:]))),16)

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
        sigma={'one':4.7,'bald':3.6,'snake':2.7,'pch':4.4,'heeser':3.6}.get(key,2.2)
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
    control(planes)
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
