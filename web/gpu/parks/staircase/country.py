"""The amphitheater and the eastbound drive from the Escalante River to The Post."""
from pathlib import Path
import sys
import numpy as np
import shapely as sh
from scipy.spatial import cKDTree

ROOT=Path(__file__).resolve().parents[4]
FIELD=ROOT/'geography/fieldwork/grand-staircase'
sys.path[:0]=[str(FIELD),str(ROOT/'web/gpu/parks/blue_ridge'),str(ROOT/'web/gpu')]
from paths import PLAY, AREA, PARKS, ORIGINS, ZONE, read, xy, utm, HERE
from alignment import fitted, TIES, MAIN
from controls import TIES as LOCAL_TIES
from levels import bed,wheels
from washes import floor_line,floor_profile
from heights import ground, sample, follow
from plan import survey as plans, timing_axes, choices, sectors, junction
from survey import Ribbon, SCALE, smooth, filt, distances, interp, unit
from itinerary import Trip, timing
from network import RoadNetwork, attach, pace

TITLES=dict(AMPH='Bryce Amphitheater',HOGB='The Hogback',LCYN='Long Canyon',BURR='Burr Trail Switchbacks')
LAND=dict(bry='Bryce Canyon',ctr='Grand Staircase')
MAIN_AXES=dict(bry='park',ctr='highway')
NAMES=dict(
    park='Bryce Canyon Road',point='Bryce Point Road',inspire='Inspiration Point Road',
    inspireLot='Inspiration Point parking',sunset='Sunset Point Road',sunsetLot='Sunset Point loop',
    lodge='Lodge Loop Road',fairy='Fairyland Road',fairyLot='Fairyland parking',morning='Sunrise Point Road',
    rise='Sunrise path',trail='Sunset Point descent',navajo='Navajo Loop',rim='Rim Trail',queens='Queen’s Garden',
    peek='Peekaboo Loop',link='Peekaboo connector',under='Under the Rim',window='Sunset Point overlook',
    spur='Sunset path',bluff='Inspiration Point',pointLot='Bryce Point parking',lookout='Bryce Point overlook',
    twins='Two Bridges',
    highway='Scenic Byway 12',burr='Burr Trail Road',fold='Burr Trail and Notom–Bullfrog Road',post='The Post Road',
    postLot='The Post parking',calf='Calf Creek',notom='Notom–Bullfrog Road',upper='Upper Muley Road',
    strike='Strike Valley Overlook',surprise='Surprise Canyon',hq='Headquarters Canyon',muley='Upper Muley Twist',
    wolverine='Wolverine Loop Road',falls='Lower Calf Creek Falls',pool='Upper Calf Creek Falls',
    escalante='Escalante River Trail',portal='Escalante River parking',register='River access',
    pullout='Upper Falls turnout',poolPath='Upper Falls approach',cottonwood='Calf Creek footbridge',
    turnout='Long Canyon turnout',singing='Singing Canyon',camp='Slickrock camp',canvas='Tent path',
    twist='Muley trailhead')

# Physical metres either side of the fitted centre. The game opens the dirt
# bends into two racing lines. Road width is an interpretation throughout.
WIDTH=dict(park=3.83,point=3.67,inspire=3.39,inspireLot=3.1,sunset=3.42,sunsetLot=3.12,lodge=3.25,
           fairy=3.18,fairyLot=3.08,morning=3.23,pointLot=2.91,highway=3.96,burr=3.64,fold=3.29,
           post=2.54,postLot=2.6,calf=2.38,notom=3.07,upper=2.46,wolverine=2.74,
           portal=2.54,pullout=2.61,turnout=2.79,camp=2.32)
TRAILS=dict(stoop=1.32,rise=1.38,trail=1.49,navajo=1.25,rim=1.43,queens=1.11,peek=1.19,link=1.1,under=1.12,
            window=1.55,spur=1.38,bluff=1.44,lookout=1.43,twins=.95,strike=1.22,surprise=1.52,
            hq=1.4,muley=1.38,falls=1.18,pool=1.17,escalante=1.37,register=1.25,poolPath=1.19,
            cottonwood=1.24,singing=1.18,canvas=1.1,twist=1.42)
GRAVEL=('fold','post','postLot','notom','upper','wolverine','portal','pullout','turnout','camp')
WALKS=set(TRAILS)
DECK_WIDTH=dict(river=4.46,wash=3.79,ford=2.47,walk=1.24,loop=2.46)
TITLES_FOR_BRIDGES=dict(river='Escalante River',wash='Wolverine Wash',ford='Calf Creek',
                         walk='Cottonwood crossing',loop='Campground crossing')

def approaches(area):
    """Local arrivals traced on bry-sunset and ctr-boulder.

    Restrict these to the 2 m inserts. Driveways, the turn at the pond
    and the walk to the steps are game links within the two sites. None
    affects a primary alignment or contributes to a racing line.
    """
    from heights import fine
    from scipy.interpolate import CubicSpline

    def lane(name,title,width,points,first,last=None,surface=1):
        parent,at=first
        a=area.by[parent]
        points=[a.pos(at)[[0,2]],*points]
        if last:
            k,s=last
            b=area.by[k]
            points.append(b.pos(s)[[0,2]])
        # Interpolate the hand-picked bends, then station at half metres.
        axis=distances(np.asarray(points))
        c=CubicSpline(axis,points,bc_type='natural')
        q=c(np.linspace(0,axis[-1],round(axis[-1]*6)))
        track=distances(q)
        u=np.linspace(0,track[-1],int(np.ceil(track[-1]*2))+1)
        path=utm(area.zone,interp(u,track,q))
        y=fine(area.zone,path)
        assert np.isfinite(y).all(),name
        r=Ribbon(area,name,u,path,width,surface,sigma=0,heights=y)
        r.title=title
        r.road_contact,r.path_contact,r.gravel_contact=5,1,6
        r.through=name=='orchard'
        attach(r,a,False,at)
        if last:attach(r,b,True,s)
        area.by[name]=r
        return r

    if area.zone=='bry':
        # Lodge Loop Road bends above the parking court. Leave the
        # driveway behind the cabins open at both ends.
        court=lane('court','Bryce Lodge',2.91,[
            (-232.,-627.),(-225.,-614.),(-215.,-606.),(-208.,-595.),
            (-203.,-589.),(-197.,-588.),(-191.,-593.),(-191.,-606.),
            (-186.,-618.),(-166.,-624.),(-151.,-627.),(-139.,-631.),
            (-134.,-640.),(-144.,-655.),(-150.,-679.)],
            ('lodge',1198.),('lodge',1084.))
        i=np.argmin(np.linalg.norm(court.p-[-197.,-588.],axis=1))
        lane('stoop','Lodge steps',1.32,[(-191.,-585.6),(-185.52,-584.3)],
             ('court',court.axis[i]),surface=2)
    else:
        # The federal byway line ends at the western corner of the
        # junction. Carry the double yellow round the actual bend to a
        # turning place beside the pond, with the Burr Trail fork intact.
        road=area.by['highway']
        side=lane('orchard','Boulder',road.half,[
            (-17363.1,-2949.72),(-17353.,-2959.),(-17346.,-2972.),
            (-17342.,-2991.),(-17339.8,-3023.),(-17339.,-3077.),
            (-17339.,-3102.),(-17339.,-3134.)],('highway',road.axis[-1]))
        side.forward[0]=road.forward[-1]
        side.right[0]=road.right[-1]
        lane('farm','Boulder fields',2.23,[
            (-17320.,-3098.),(-17305.,-3098.),(-17288.,-3091.),
            (-17259.,-3084.),(-17221.,-3070.),(-17195.,-3061.),
            (-17166.,-3056.),(-17149.,-3040.),(-17145.,-3004.),
            (-17148.,-2966.)],('orchard',167.),('burr',228.),surface=4)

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
            if k in ('hq','surprise'):
                self.fits[k]=floor_line(g)
                s,coords,h,bank,spans=floor_profile(k,self.fits[k])
            else:
                s,coords,h,bank,spans=bed(k)
            half={**WIDTH,**TRAILS}[k]
            material=2 if k in TRAILS else 4 if k in GRAVEL else 1
            r=Ribbon(self,k,s,coords,half,material,loop=g.is_ring,sigma=0,heights=h)
            r.y=h-self.origin[2]
            r.bank=bank.copy()
            r.through=k in MAIN or k=='park'
            r.title=NAMES[k]
            r.road_contact=5
            r.path_contact=1
            r.gravel_contact=6
            r.spans=list(spans)
            for l,u,tag in spans:
                self.spans[tag]=(r,l,u)
                inside=(s>=l)&(s<=u)
                r.structure[inside]=1
                lead=18 if tag=='river' else 8
                w=smooth(l-lead,l,s)*smooth(u+lead,u,s)
                r.width+=w*(DECK_WIDTH[tag]-r.width)
            self.by[k]=r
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
        # The shoulders of the dirt turnoffs share an apron with the travel
        # lane. Drape the pavement where the two overlap, including the exit.
        for k in ('turnout','portal','pullout','camp','pointLot','spur'):
            if k not in self.by:continue
            parent=self.by[({**TIES,**LOCAL_TIES})[k][0]]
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
        for k,parents in {**TIES,**LOCAL_TIES}.items():
            if k not in self.by:continue
            r=self.by[k]
            for j,parent in enumerate(parents):
                if not parent:continue
                u=self.junctions[k][j]
                e=self.by[parent].pos(u)[1]-r.y[-j]
                r.y+=e*smooth(min(r.axis[-1]*.81,14),0,abs(r.axis-r.axis[-j]))
        approaches(self)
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
