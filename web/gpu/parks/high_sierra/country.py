"""Physical lanes and walks on the same grid as the timed High Sierra roads."""
from pathlib import Path
import sys
from functools import lru_cache
import numpy as np
import shapely as sh
from scipy.spatial import cKDTree

ROOT=Path(__file__).resolve().parents[4]
FIELD=ROOT/'geography/fieldwork/high-sierra'
sys.path[:0]=[str(FIELD),str(ROOT/'web/gpu/parks/blue_ridge'),str(ROOT/'web/gpu')]
from paths import AREA, PARKS, ORIGINS, ZONE, read, xy, utm
from alignment import TIES
import museum
from levels import bed,wheels
from walkways import walks
from heights import ground,sample,follow
from plan import survey as plans,timing_axes,choices,sectors,junction,MEADOW,connectors
from survey import Ribbon,SCALE,smooth,filt,distances,interp,unit
from itinerary import Trip,timing
from network import RoadNetwork,attach

PLAY=('SEQU','KICA','TIOG')
TITLES=dict(SEQU='Sequoia',KICA='Kings Canyon',TIOG='Tioga Pass')
LAND={AREA[k]:PARKS[k] for k in PLAY}
MAIN_AXES=dict(seq='giants',kin='canyon',tio='tioga')
NAMES=dict(
    giants='Generals Highway',ascent='Generals Highway climb',bypass='Tunnel Log bypass',moro='Moro Rock turn',
    turn='Moro Rock Loop',crescentLot='Crescent Meadow parking',museum='Giant Forest Museum',museumLoop='Museum lot',
    wolverton='Wolverton Road',shermanParking='Sherman Tree parking',sherman='Sherman Tree Trail',
    giant='General Sherman Tree',returnGiant='Return path',photo='Sherman Tree spur',accessible='Accessible trail',
    foyer='Museum to Round Meadow',bigTrees='Big Trees Trail',round='Round Meadow',congress='Congress Trail',summit='Moro Rock',
    wall='Moro Rock Trail',crescent='Crescent Meadow',tharp='Tharp’s Log Trail',
    canyon='Kings Canyon Scenic Byway',roadsLoop='Road’s End',turnaround='Return lane',
    north='North Side Road',lodge='Cedar Grove',river='Riverside loop',sentinel='Sentinel Campground',
    sentinelLoop='Sentinel loop',swale='Camp road',swaleLoop='Camp loop',moraine='Moraine Campground',
    stone='Moraine loop',falls='Roaring River Falls',bank='Cedar Grove River Trail',
    zumwalt='Zumwalt Meadow',talus='Talus trail',muir='Muir Rock',pool='River access',
    tioga='Tioga Road',lake='Tioga Pass Road',eastLake='Tioga Lake',lakeside='Tioga Lake loop',
    lodgeRoad='Lodge road',parking='Trailhead parking',meadows='Tuolumne Meadows',
    campRoad='Camp entrance',campWest='West campground',campLoop='Camp loop',campEast='East campground',
    lodgeWalk='Parsons Memorial Lodge',soda='Soda Springs',oldRoad='Old Tioga spur',
    parsons='Old Tioga Road',dome='Lembert Dome',dog='Dog Lake trail',spur='Dome trail',
    trail='Pacific Crest Trail',gaylor='Gaylor Lakes Trail',basin='High country trail')

# Half widths for play in unscaled metres. Deck widths come from the 2025
# survey and the timber opening has its own 17-foot constraint.
WIDTH=dict(giants=4.14,ascent=4.06,bypass=2.41,moro=3.16,turn=2.94,crescentLot=2.89,
    museum=3.30,museumLoop=2.82,wolverton=3.94,shermanParking=3.0,
    canyon=4.51,roadsLoop=2.66,turnaround=2.55,north=3.85,lodge=4.01,river=2.74,
    sentinel=2.84,sentinelLoop=2.6,swale=2.72,swaleLoop=2.58,moraine=2.96,stone=2.48,
    tioga=4.68,lake=4.54,eastLake=3.14,lakeside=2.84,lodgeRoad=3.36,parking=2.84,
    meadows=3.32,campRoad=3.36,campWest=2.92,campLoop=2.59,campEast=2.62)
TRAILS=dict(sherman=1.39,giant=1.56,returnGiant=1.39,photo=1.21,accessible=1.21,
    foyer=1.2,bigTrees=1.34,round=1.19,congress=1.2,summit=.96,wall=1.12,crescent=1.28,tharp=1.05,
    falls=1.36,bank=1.14,zumwalt=1.31,talus=1.07,muir=1.15,pool=1.08,
    lodgeWalk=1.16,soda=1.12,oldRoad=1.23,parsons=1.32,dome=1.09,dog=1.04,spur=1.02,trail=1.08,gaylor=1.02,basin=1.05)
WALKS=set(TRAILS)
GRAVEL={'campWest','campLoop','campEast','stone','swaleLoop','sentinelLoop','lakeside','river'}
RIDES={'giants','ascent','canyon','north','lodge','tioga','lake'}
BRIDGES=read('data/spans.json')['spans']
TITLES_FOR_BRIDGES=dict(lewis='Lewis Creek',westFork='South Fork Kings River',eastFork='South Fork Kings River',
    roaring='Roaring River',granite='Granite Creek',cedar='Cedar Grove',tuolumne='Tuolumne River')
LOG=read('data/timber.json')['tunnel']
ARCH=LOG['station']

def lanes(k):
    if k=='tioga':
        # Keep the section east of the approach. Reproject the bridge
        # endpoints instead of assuming the sampled curve has no chord loss.
        g=plans()[k]
        s,p,_=sample(g,.5)
        a,q,z,b,decks=bed('pass')
        d=s+MEADOW
        spans=[(g.project(sh.Point(follow(plans()['pass'],lo))),
                g.project(sh.Point(follow(plans()['pass'],hi))),tag) for lo,hi,tag in decks]
        return s,p,np.interp(d,a,z),np.interp(d,a,b),spans
    if k in ('giants','ascent','bypass'):
        s,h=wheels(k)
        return s,follow(plans()[k],s),h,np.zeros_like(s),[]
    return bed(k)

def fit_junction(r,parent,end,at):
    i=-1 if end else 0
    target=parent.pos(at)[[0,2]]
    delta=target-r.p[i]
    if np.linalg.norm(delta)>.135:
        # The rounded timing line replaces the original vertex at forks.
        # Carry the short joining road with it, with a tangent at each end.
        assert np.linalg.norm(delta)<5.4,(r.name,parent.name,delta)
        t=smooth(0.,min(18.,r.length*.4),abs(r.axis-r.axis[i]))
        r.p+=(1-t[:,None])*delta
        r.forward=unit(np.gradient(r.p,axis=0))
        r.right=r.forward[:,::-1]*[-1,1]
        r.s=distances(r.p)
        r.length=r.s[-1]
    attach(r,parent,end,at)

def edge_vectors(r):
    """Distribute a hard corner over the kerb without moving the survey.

    At an acute centre vertex the ordinary offset polyline can double back.
    Ease the lateral vectors only where the *inner* edge stops advancing.
    The sign test includes the entire shoulder, on both sides of every bend.
    """
    from scipy.ndimage import gaussian_filter1d,maximum_filter1d
    p=r.p
    a=p[1:]-p[:-1]
    extra=.42 if r.material==2 else 1.02
    mode='wrap' if r.loop else 'nearest'
    tangents=r.forward.copy()
    def soften(steps,sigma):
        data=steps[:-1] if r.loop else steps
        result=gaussian_filter1d(data,sigma,axis=0,mode=mode)
        return np.concatenate([result,result[:1]]) if r.loop else result
    def test(v):
        t=unit(v[1:]+v[:-1])
        delta=np.diff(v[:,::-1]*[-1,1]*(r.width+extra)[:,None],axis=0)
        return ((t*a).sum(axis=1)-np.abs((t*delta).sum(axis=1)))/np.linalg.norm(a,axis=1)
    for factor in [.55,.85,1.2,1.65,2.3,3.2,4.2]:
        issue=test(tangents)<.065
        if not issue.any():break
        sigma=(r.half+extra)*factor*2
        problem=np.r_[issue,issue[0] if r.loop else issue[-1]]
        mask=soften(maximum_filter1d(problem,int(6*sigma)+1,mode=mode).astype(float),sigma*.64)
        tangents=unit(tangents+(unit(soften(r.forward,sigma))-tangents)*mask[:,None])
    low=test(tangents)
    assert low.min()>0,(r.name,low.min(),r.axis[low.argmin()])
    r.forward=tangents
    r.right=tangents[:,::-1]*[-1,1]

class Country(RoadNetwork):
    def __init__(self,zone):
        self.zone=zone
        self.name=LAND[zone]
        self.origin=list(ORIGINS[zone])
        # The local Kings Canyon grid includes a summit at 3,623 m.
        # Centre its signed 1/16 m vertical encoding above the river floor.
        if zone=='kin':self.origin[2]=1730
        self.roads=[];self.by={};self.spans={};self.walks={};self.junctions={}
        remove={'generals','front','fork','grove','pass','climb','grade'}
        keys=[k for k in ZONE if ZONE[k]==zone and k not in remove]
        if zone=='seq':keys=['giants','ascent','bypass']+keys
        if zone=='tio':keys=['tioga']+keys
        self.fits={k:plans()[k] for k in keys}
        parents=dict(generals='giants',front='giants',fork='giants',grove='giants',
                     grade='ascent',climb='ascent',**{'pass':'tioga'})
        ties={k:tuple(parents.get(a,a) for a in rule) for k,rule in TIES.items() if k in self.fits}
        if zone=='seq':
            self.fits['foyer']=museum.approach()
            ties.update(ascent=(None,'giants'),bypass=('giants','giants'),foyer=('museum','round'))
        # Attach to the true meeting point even at a hairpin or a cul-de-sac.
        # Two samples, either side of that vertex, can cut across the turn.
        for k,g in self.fits.items():
            s,coords,h,bank,spans=museum.levels(g) if k=='foyer' else lanes(k)
            half={**WIDTH,**TRAILS}[k]
            material=2 if k in TRAILS else 1
            # These two rings meet a parent as a Y. Give each approach
            # its own tangent at that junction, like the two arms of a fork.
            fork=k in ('turn','campLoop')
            name='tiogaLake' if k=='lake' else k
            r=Ribbon(self,name,s,coords,half,material,loop=g.is_ring and not fork,sigma=0,heights=h)
            r.name=k
            r.y=h-self.origin[2]
            r.bank=bank.copy()
            r.through=k in RIDES
            r.title=NAMES[k]
            r.road_contact=6 if k in GRAVEL else 5
            r.path_contact=1
            r.spans=list(spans)
            if k=='giants':
                r.width-=.46*smooth(4260.,4550.,s)
                w=smooth(27.,4.2,abs(s-ARCH))
                r.width+=w*(LOG['width']*.5-.08-r.width)
            for l,u,tag in spans:
                spans_by_type=self.walks if tag.startswith('walk-') else self.spans
                spans_by_type[tag]=(r,l,u)
                r.structure[(s>=l)&(s<=u)]=1
                w=smooth(l-20,l,s)*smooth(u+20,u,s)
                half=walks()[k]['width_m']*.5 if material==2 else BRIDGES[tag]['pavement_m']*.5
                r.width+=w*(half-r.width)
            self.by[k]=r
        self.main=self.by[MAIN_AXES[zone]]
        for k,rule in ties.items():
            r=self.by[k];positions=[]
            if self.fits[k].is_ring and None in rule:rule=(next(iter(x for x in rule if x)),)*2
            for i,parent in enumerate(rule):
                if parent:
                    other=self.by[parent]
                    at=self.fits[parent].project(sh.Point(self.fits[k].coords[-i]))
                    fit_junction(r,other,bool(i),at)
                    positions.append(at)
                else:positions.append(None)
            if r.loop:
                r.y[-1]=r.y[0];r.bank[-1]=r.bank[0]
            self.junctions[k]=tuple(positions)
        for r in self.roads:edge_vectors(r)
        # Keep both approaches on a common plane wherever the pavements
        # overlap. This also covers the spread between a split and its gore.
        for k,pair in ties.items():
            r=self.by[k]
            for parent in dict.fromkeys(pair):
                if parent:self.apron(r,self.by[parent])
        for r in self.roads:
            assert np.isfinite(r.y).all() and (not r.loop or np.allclose(r.y[0],r.y[-1])),r.name
            assert np.min(np.diff(r.s))>0,r.name
            assert np.max(np.abs(r.p))<8192-160,r.name
        self.points=np.vstack([r.p for r in self.roads])
        self.tree=cKDTree(self.points)
        self.widths=np.concatenate([r.width for r in self.roads])
        # The closest centreline need not own the closest pavement edge.
        # Measure both the asphalt and the hiking trails at a junction.
        self.edges=[]
        for low,high in [(0.,2.3),(2.3,3.7),(3.7,5.1),(5.1,7.2),(7.2,10.)]:
            use=(self.widths>low)&(self.widths<=high)
            if use.any():
                self.edges.append((cKDTree(self.points[use]),self.widths[use]))
        if zone=='kin':self.crossing()

    def gap(self,q):
        dist,idx=self.tree.query(q)
        gap=dist-self.widths[idx]
        # Only the first 18 m are used to fit individual features. Keep
        # the cheap distance for regional queries well outside this strip.
        near=dist<28.
        if near.any():
            here=q[near]
            edge=gap[near]
            for tree,width in self.edges:
                d,i=tree.query(here,distance_upper_bound=28.)
                edge=np.minimum(edge,d-width[np.minimum(i,len(width)-1)])
            gap[near]=edge
        return gap

    def apron(self,r,parent):
        d,j=cKDTree(parent.p).query(r.p)
        at=parent.axis[j]
        slope=np.interp(at,parent.axis,np.gradient(parent.y,parent.axis))
        plane=parent.right[j]*parent.bank[j,None]+slope[:,None]*parent.forward[j]
        t=smooth(parent.half+r.half+4.5,parent.half+.65,d)
        r.y+=t*(parent.y[j]+(plane*(r.p-parent.p[j])).sum(axis=1)-r.y)
        r.bank+=t*((r.right*plane).sum(axis=1)-r.bank)

    def crossing(self):
        # Race west, cross the river and turn onto North Side Road. Derive the
        # rounded timing line from both physical lanes without duplicating them.
        s,q,_=sample(plans()['descent'],.5)
        xy0=xy('kin',q)
        z=np.zeros_like(s);width=np.zeros_like(s);gap=np.full_like(s,np.inf)
        start=0.
        for key,lo,hi in connectors(plans())['descent']:
            r=self.by[key]
            size=abs((hi if hi is not None else r.axis[-1])-(lo if lo is not None else r.axis[-1]))
            part=np.flatnonzero((s>=start-32)&(s<=start+size+32))
            d,j=cKDTree(r.p).query(xy0[part])
            use=d<gap[part]
            ix=part[use];p=j[use]
            ds=xy0[ix]-r.p[p]
            along=r.axis[p]+np.sum(ds*r.forward[p],axis=1)
            side=np.sum(ds*r.right[p],axis=1)
            z[ix]=np.interp(along,r.axis,r.y)+side*np.interp(along,r.axis,r.bank)
            width[ix]=np.interp(along,r.axis,r.width)
            gap[ix]=d[use]
            start+=size
        assert (gap-width).max()<-.23,(gap-width).max()
        r=Ribbon(self,'descent',s,q,4.45,1,sigma=0,heights=z+self.origin[2])
        assert self.roads.pop() is r
        r.y=filt(z,1.15);r.width[:]=width
        r.road_contact=5;r.path_contact=1
        r.title=TITLES['KICA']
        self.by['descent']=r
