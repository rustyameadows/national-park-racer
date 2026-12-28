"""One Utah road network, from the San Juan to Bridge View Drive."""
from pathlib import Path
import sys
import numpy as np
import shapely as sh
from scipy.spatial import cKDTree

ROOT=Path(__file__).resolve().parents[4]
FIELD=ROOT/'geography/fieldwork/canyon-country'
sys.path[:0]=[str(FIELD),str(ROOT/'web/gpu/parks/blue_ridge'),str(ROOT/'web/gpu')]
from paths import PLAY, AREA, PARKS, ORIGINS, ZONE, read, xy, utm, HERE
from alignment import fitted, TIES, MAIN
from levels import bed,wheels
from heights import ground, sample, follow
from plan import survey as plans, timing_axes, choices, sectors, junction
from survey import Ribbon, SCALE, smooth, filt, distances, interp, unit
from itinerary import Trip, timing
from network import RoadNetwork, attach, pace

TITLES=dict(GOOS='San Juan Rim',VALL='Valley of the Gods',MOKI='Moki Dugway',NABR='Bridge View Drive')
LAND=dict(mes='Canyon Country')
NAMES={
  'neck':'UT 316 and east rim','point':'Goosenecks overlook','riverbend':'East rim walk',
  'valley':'Valley of the Gods Road','return':'US 163','east':'US 163 east','mexican':'US 163 south',
  'south261':'UT 261 · south','ascent':'Moki Dugway','muley':'Muley Point Road','ledge':'Muley Point',
  'high':'UT 261 · Cedar Mesa','bear':'UT 95','gate':'UT 275','visitor':'Visitor Center Road',
  'lot':'Visitor parking','lotEast':'Inner parking loop','camp':'Campground road','circle':'Campground loop',
  'drive':'Bridge View Drive','driveIn':'Loop entrance','driveOut':'Loop exit',
  'sipapu':'Sipapu viewpoint','upper':'Upper Sipapu Trail','kachina':'Kachina viewpoint',
  'owachomo':'Owachomo viewpoint','under':'Owachomo Trail','nature':'Solar trail',
  'mesa':'Mesa trail','south':'South mesa trail'}
WIDTH={'neck':3.74,'valley':3.21,'return':3.82,'east':3.82,'mexican':3.82,'south261':3.74,
       'ascent':3.24,'muley':2.66,'high':3.69,'bear':3.87,'gate':3.64,'visitor':3.41,'lot':2.91,
       'lotEast':2.84,'camp':2.74,'circle':2.4,'drive':3.55,'driveIn':3.49,'driveOut':3.49}
TRAILS=dict(point=1.55,riverbend=1.16,ledge=1.38,sipapu=1.43,upper=1.14,kachina=1.52,
            owachomo=1.52,under=1.19,nature=1.49,mesa=1.12,south=1.1)
GRAVEL=('muley','valley')
WALKS=set(TRAILS)
GRADES={'neck':(5698.,),'ascent':(832.,5181.)}

def shoulders(r):
    """Carry the old district's shelf allowances into the ascent.

    Use a graded surface on the mixed roads. Soften the perpendicular at
    tight corners so a wide shoulder cannot cross its own centreline.
    """
    if r.name not in ('neck','ascent','valley','muley','upper','under','drive','south','nature'):return
    from importlib.util import module_from_spec,spec_from_file_location
    spec=spec_from_file_location('cedar_widths',ROOT/'web/gpu/parks/cedar/alignment.py')
    cedar=module_from_spec(spec);spec.loader.exec_module(cedar)
    s=r.axis
    if r.name=='neck':
        a,=GRADES[r.name]
        r.kind[s>=a]=4
        r.width+=.98*np.exp(-((s-a+5)/31)**2)-.53*smooth(a+8,a+71,s)
    if r.name=='ascent':
        a,b=GRADES[r.name]
        dirt=smooth(a-5,a+8,s)*smooth(b+5,b-9,s)
        r.kind[(s>=a)&(s<b)]=4
        edit=np.interp(b-s,*np.array(cedar.SHELVES[cedar.DUG]).T)
        r.width=3.69*(1.-dirt)+(2.997+.68*edit)*dirt
    if r.name in GRAVEL:
        x=s[-1]-s if r.name=='valley' else s
        wide=np.interp(x,*np.array(cedar.SHELVES[cedar.VALLEY if r.name=='valley' else cedar.MESA]).T)
        r.width+=wide*.55
    if r.name in ('ascent','valley','upper','under','neck','drive'):
        r.forward=unit(filt(r.forward,3.6 if r.material!=2 else 1.4))
        r.right=r.forward[:,::-1]*[-1,1]
    if r.name=='drive':
        for key in ('sipapu','upper','kachina','owachomo'):
            at=junction(plans()[r.name],key)
            r.width+=.78*np.exp(-((s-at)/26)**2)
    if r.name in ('south','nature'):
        # Drape the crossing on the lane. A trail must not put a ridge
        # in the middle of a high-speed corner.
        name='drive' if r.name=='south' else 'visitor'
        other=r.area.by[name]
        g=sh.LineString(other.p)
        for hit in sh.get_parts(g.intersection(sh.LineString(r.p))):
            v=g.project(hit)
            centre=other.pos(v)
            delta=r.p-centre[[0,2]]
            grade=np.interp(v,other.axis,np.gradient(other.y,other.axis))
            d=interp(v,other.axis,other.forward)
            target=centre[1]+grade*(delta@d)
            w=smooth(16.,other.half+1.6,np.linalg.norm(delta,axis=1))
            r.y+=w*(target-r.y)
            r.bank+=w*(grade*(r.right@d)-r.bank)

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
            half={**WIDTH,**TRAILS}[k]
            material=2 if k in TRAILS else 4 if k in GRAVEL else 1
            r=Ribbon(self,k,s,coords,half,material,loop=g.is_ring,sigma=0,heights=h)
            r.y=h-self.origin[2]
            r.bank=bank.copy()
            r.through=k in ('neck','valley','drive','ascent','south261','high','return','bear','gate','visitor')
            r.title=NAMES[k]
            r.road_contact=5
            r.path_contact=1
            r.gravel_contact=6
            r.spans=list(spans)
            self.by[k]=r
            shoulders(r)
        self.main=self.by['ascent']
        for k,parents in TIES.items():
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
        # The shoulders of the dirt turnoffs share an apron with the travel
        # lane. Drape the pavement where the two overlap, including the exit.
        for k in ('lot','lotEast','camp','driveIn','sipapu','kachina','owachomo'):
            if k not in self.by:continue
            parent=self.by[(TIES)[k][0]]
            line=sh.LineString(parent.p)
            r=self.by[k]
            order=line.project(sh.points(r.p))
            path=parent.pos(order)
            run=r.p-path[:,[0,2]]
            lateral=interp(order,parent.axis,parent.right)
            cross=np.interp(order,parent.axis,parent.bank)
            slope=np.interp(order,parent.axis,np.gradient(parent.y,parent.axis))
            plane=cross[:,None]*lateral+slope[:,None]*interp(order,parent.axis,parent.forward)
            t=smooth(parent.half+r.half+6.,parent.half+r.half,np.linalg.norm(run,axis=1))
            r.y+=t*(path[:,1]+(plane*run).sum(axis=1)-r.y)
            r.bank+=t*((r.right*plane).sum(axis=1)-r.bank)
        # A second tie or a sloping apron can move the first end of a
        # short link. Fit the remaining error without shifting its far end.
        for k,parents in TIES.items():
            if k not in self.by:continue
            r=self.by[k]
            for j,parent in enumerate(parents):
                if not parent:continue
                u=self.junctions[k][j]
                e=self.by[parent].pos(u)[1]-r.y[-j]
                r.y+=e*smooth(min(r.axis[-1]*.81,14),0,abs(r.axis-r.axis[-j]))
        for r in self.roads:
            assert np.isfinite(r.y).all() and (not r.loop or np.allclose(r.y[0],r.y[-1])),r.name
            assert np.min(np.diff(r.s))>0,r.name
        self.points=np.vstack([r.p for r in self.roads])
        self.tree=cKDTree(self.points)
        self.widths=np.concatenate([r.width for r in self.roads])
        # The closest centreline need not own the closest pavement edge.
        self.edges=[]
        for low,high in [(0.,2.3),(2.3,3.7),(3.7,5.1),(5.1,7.2),(7.2,10.)]:
            use=(self.widths>low)&(self.widths<=high)
            if use.any():
                self.edges.append((cKDTree(self.points[use]),self.widths[use]))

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
