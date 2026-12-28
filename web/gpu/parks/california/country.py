"""Four separate UTM visits. A timed route may switch both road and level."""
from pathlib import Path
import sys
import numpy as np
import shapely as sh
from scipy.spatial import cKDTree

ROOT=Path(__file__).resolve().parents[4]
FIELD=ROOT/'geography/fieldwork/california-dreamin'
sys.path[:0]=[str(FIELD),str(ROOT/'web/gpu/parks/blue_ridge'),str(ROOT/'web/gpu')]
from paths import PLAY, AREA, PARKS, ORIGINS, ZONE, read, xy, utm, HERE
from alignment import fitted, TIES, MAIN
from controls import TIES as LOCAL_TIES
from levels import bed,wheels
from heights import ground, sample, follow
from plan import survey as plans, timing_axes, choices, sectors, junction, GRID, connectors
from survey import Ribbon, SCALE, smooth, filt, distances, interp, unit
from itinerary import Trip, timing
from network import RoadNetwork, attach

TITLES=dict(BALD='Bald Hills and the Grove',MEND='Heeser Drive',PSUR='Highway 1',
            LEOC='Mulholland to North Beach')
LAND={v:PARKS[k] for k,v in AREA.items()}
MAIN_AXES=dict(red='bald',men='heeser',sur='one',leo='snake')
NAMES=dict(
    bald='Bald Hills Road',creek='Redwood Creek Road',parking='Creek parking',lower='Redwood Creek Trail',
    groveLot='Grove parking',approach='Grove footbridge',grove='Lady Bird Johnson Grove',berry='Berry Glen Trail',
    heeser='Heeser Drive',village='Main Street and Heeser Street',spur='Headlands turn',
    ukiah='Ukiah Street',albion='Albion Street',william='William Street',ford='Ford Street',
    kasten='Kasten Street',calpella='Calpella Street',bigRiver='Big River Bridge',
    river='Big River Beach',main='Main Street bluff',window='Headlands loop',
    arch='South bluff',bluffs='Headlands Trail',
    one='Highway 1',castle='North turnout',hurricane='Hurricane Point turnout',sand='Little Sur turnout',
    causeway='Station access',station='Lightstation walk',keepers='Keepers’ loop',
    switch='Lower return',link='Upper path',
    snake='Mulholland Highway',pch='Pacific Coast Highway',beach='North Beach Road',daylot='Day use',
    camp='Campground road',tent='Sycamore loop',trail='Trail entrance',willow='Willow Creek loop',
    ridge='Ridge trail',north='North Beach',sequit='Sequit Point',point='Bluff path',south='South Beach',
    access='Point access',dune='Dune stairs',low='Bluff link',tide='South cove',shore='Point path',
    southEnd='Arroyo crossing',**{'return':'Campground return'})

WIDTH=dict(bald=3.64,creek=2.79,parking=2.47,groveLot=3.,
  heeser=3.98,village=3.56,spur=2.76,ukiah=3.31,albion=2.98,william=3.,ford=3.,kasten=3.12,calpella=3.,
  one=4.16,castle=3.28,hurricane=3.56,sand=2.9,
  snake=3.85,pch=7.72,beach=3.68,camp=2.89,tent=2.7,daylot=3.06,**{'return':2.6})
TRAILS=dict(grove=1.63,approach=1.43,berry=1.09,lower=1.28,
  bluffs=1.04,arch=1.08,window=1.08,main=1.12,river=2.55,
  station=1.93,switch=1.18,link=1.38,keepers=1.69,trail=1.12,willow=1.28,ridge=1.1,
  north=2.37,sequit=1.22,point=1.35,south=2.38,shore=1.35,low=1.35,tide=1.15,
  southEnd=1.46,dune=1.25,access=1.3)
SCENERY=dict(causeway=1.61,bigRiver=5.36)
GRAVEL=('creek','parking','castle','hurricane','sand','causeway')
WALKS=set(TRAILS)
DECK_WIDTH=dict(rocky=3.78,bixby=3.78,little=4.43,park=3.46,prairie=3.72,
               sequit=9.45,campground=3.24,timber=1.43,estuary=5.12)
TITLES_FOR_BRIDGES=dict(bixby='Bixby Creek Bridge',rocky='Rocky Creek Bridge',little='Little Sur River Bridge',
                         prairie='Prairie Creek',timber='Grove footbridge',sequit='Arroyo Sequit',
                         campground='Campground crossing',park='Park bridge',estuary='Big River Bridge')

class Country(RoadNetwork):
    def __init__(self,zone):
        self.zone=zone
        self.name=LAND[zone]
        self.origin=ORIGINS[zone]
        self.roads=[];self.by={};self.backdrop=[]
        self.fits={k:v for k,v in fitted().items() if ZONE[k]==zone}
        self.spans={}
        self.junctions={}
        for k,g in self.fits.items():
            s,coords,h,bank,spans=bed(k)
            half={**WIDTH,**TRAILS,**SCENERY}[k]
            material=2 if k in TRAILS else 1
            r=Ribbon(self,k,s,coords,half,material,loop=g.is_ring,sigma=0,heights=h)
            r.y=h-self.origin[2]
            r.bank=bank.copy()
            r.through=k in MAIN or k=='heeser'
            r.title=NAMES[k]
            r.road_contact=5
            r.path_contact=1
            r.spans=list(spans)
            for l,u,tag in spans:
                self.spans[tag]=(r,l,u)
                inside=(s>=l)&(s<=u)
                r.structure[inside]=1
                lead=26 if tag in ('bixby','sequit','rocky') else 10
                w=smooth(l-lead,l,s)*smooth(u+lead,u,s)
                r.width+=w*(DECK_WIDTH[tag]-r.width)
            self.by[k]=r
            if k in SCENERY:
                self.backdrop.append(self.roads.pop())
        self.main=self.by[MAIN_AXES[zone]]
        for k,parents in {**TIES,**LOCAL_TIES}.items():
            if k not in self.by:continue
            r=self.by[k];positions=[]
            for i,parent in enumerate(parents):
                if parent:
                    other=self.by[parent]
                    at=self.fits[parent].project(sh.Point(self.fits[k].coords[-i]))
                    attach(r,other,bool(i),at)
                    positions.append(at)
                else:positions.append(None)
            self.junctions[k]=tuple(positions)
        if zone=='sur':
            # The three turnouts peel off at very shallow angles. Where the
            # pavements overlap, match the local grade of the highway across
            # the entire apron, not just the end of the side-road centreline.
            parent=self.by['one']
            highway=sh.LineString(parent.p)
            for k in ('castle','hurricane','sand'):
                r=self.by[k]
                order=highway.project(sh.points(r.p))
                path=parent.pos(order)
                run=r.p-path[:,[0,2]]
                lateral=interp(order,parent.axis,parent.right)
                cross=np.interp(order,parent.axis,parent.bank)
                slope=np.interp(order,parent.axis,np.gradient(parent.y,parent.axis))
                plane=cross[:,None]*lateral+slope[:,None]*interp(order,parent.axis,parent.forward)
                t=smooth(13.,7.,np.linalg.norm(run,axis=1))
                r.y+=t*(path[:,1]+(plane*run).sum(axis=1)-r.y)
                r.bank+=t*((r.right*plane).sum(axis=1)-r.bank)
        if zone=='men':
            # The two northbound streets also meet the east-west streets
            # in their interiors. Set one rolling surface at every crossing.
            for k in ['kasten','william','ford']:
                for j in ['ukiah','albion','calpella']:
                    a,b=self.fits[k],self.fits[j]
                    for pt in sh.get_parts(a.intersection(b)):
                        i,jx=a.project(pt),b.project(pt)
                        if min(i,a.length-i,jx,b.length-jx)>4:self.meet(self.by[k],i,self.by[j],jx)
        for r in self.roads:
            assert np.isfinite(r.y).all() and (not r.loop or np.allclose(r.y[0],r.y[-1])),r.name
            assert np.min(np.diff(r.s))>0,r.name
        self.points=np.vstack([r.p for r in self.roads])
        self.tree=cKDTree(self.points)
        self.widths=np.concatenate([r.width for r in self.roads])
        # The closest centreline need not own the closest pavement edge.
        # Heeser has a narrow trail beside a much wider roadway, and the
        # road back from the campground passes under both lanes of PCH.
        self.edges=[]
        for low,high in [(0.,2.3),(2.3,3.7),(3.7,5.1),(5.1,7.2),(7.2,10.)]:
            use=(self.widths>low)&(self.widths<=high)
            if use.any():
                self.edges.append((cKDTree(self.points[use]),self.widths[use]))
        if zone=='leo':self.coast_run()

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

    def meet(self,r,i,m,j):
        c=m.pos(j);d=r.p-c[[0,2]]
        grade=np.interp(j,m.axis,np.gradient(m.y,m.axis))
        plane=grade*interp(j,m.axis,m.forward)
        w=smooth(16,m.half+.15,abs(r.axis-i))
        r.y+=w*(c[1]+d@plane-r.y)
        r.bank+=w*(r.right@plane-r.bank)

    def coast_run(self):
        # The timing line bends through two junctions. Never add a second
        # pavement. Use ordered road ranges to distinguish Arroyo Sequit's
        # upper crossing from its lower return, even at identical XZ.
        s,q,_=sample(plans()['descent'],.5)
        xy0=xy('leo',q)
        z=np.zeros_like(s);width=np.zeros_like(s);gap=np.full_like(s,np.inf)
        start=0.
        for key,lo,hi in connectors(plans())['descent']:
            r=self.by[key];size=(hi if hi is not None else r.axis[-1])-lo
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
        r=Ribbon(self,'pacific',s,q,3.66,1,sigma=0,heights=z+self.origin[2])
        assert self.roads.pop() is r
        r.y=filt(z,1.15);r.width[:]=width
        r.title=TITLES['LEOC']
        self.by['descent']=r
