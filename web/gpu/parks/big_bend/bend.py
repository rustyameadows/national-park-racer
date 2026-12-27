"""One fixed Texas frame. Field archive coordinates in, physics metres out at timing only."""
from pathlib import Path
import sys

import numpy as np
from scipy.spatial import cKDTree
import shapely as sh

ROOT=Path(__file__).resolve().parents[4]
FIELD=ROOT/'geography/fieldwork/big-bend'
sys.path[:0]=[str(FIELD),str(ROOT/'web/gpu/parks/blue_ridge'),str(ROOT/'web/gpu')]
from paths import PLAY, ORIGIN, LINES, read
from alignment import fitted, MAIN, GRAVEL, LOOPS, TIES
from heights import xy, utm, ground, sample, follow
from plan import OPTIONS, SECTORS, BRIDGE, TUNNEL, wheel
from survey import Ribbon, SCALE, smooth, filt, distances, interp, unit
from itinerary import Trip, timing

TITLES=dict(BOQU='Boquillas Canyon',CHIS='Chisos Basin',ROSS='Ross Maxwell Scenic Drive',ELEN='Santa Elena Canyon')
PARK='Big Bend National Park'
# Half widths are game choices. Only the longitudinal profiles are measured.
HALF=dict(village=3.93,west=3.97,boquillas=3.64,chisos=3.66,ross=3.79,santa=3.65,
          old=3.18,rgv=3.56,hot=2.19,oak=2.47,dugout=2.43,landing=2.61,landingEnd=2.52)
MAVERICK=20263.35
SPANS={'village':(*TUNNEL,'tunnel'),'santa':(*BRIDGE,'concrete')}

# Links are interpretive game paths. Cut the mesa trail at the base of the
# pouroff. Enter Tuff Canyon from the paved lookout end of the mapped line.
LINKS={
    'canyonWalk':('boquillasEnd',75.2,0,None),
    'window':('chisos',10149.4,0,None),
    'lostMine':('chisos',8244.9,0,None),
    'tuff':('ross',31931.8,813.2,0),
    'mesas':('burro',2916.2,0,768.),
    'muleWalk':('muleTurn',114.8,0,None),
    'nature':('dugout',635.4,162.5,None),
    'farm':('santa',8593.1,0,None),
}
# Hand trace in local metres of the light path in the 2024 elenaRim sheet.
# Stop on the north bank. No ford or path across the Rio Grande.
RIVER=[(-32873,8680),(-32878,8695),(-32903,8716),(-32914,8730),
       (-32927,8752),(-32929,8790),(-32936,8816),(-32943,8830),(-32957,8844)]

def attach(road,other,end=False,at=None):
    """Extend the tangent plane of a through lane across the side-road apron."""
    index=-1 if end else 0
    if at is None:
        at=sh.LineString(other.p).project(sh.Point(road.p[index]))
    centre=other.pos(at)
    assert np.linalg.norm(road.p[index]-centre[[0,2]])<.14,(road.name,other.name,at)
    delta=road.p-centre[[0,2]]
    g=np.interp(at,other.axis,np.gradient(other.y,other.axis))
    f=interp(at,other.axis,other.forward)
    side=f[::-1]*[-1,1]
    b=np.interp(at,other.axis,other.bank)
    plane=g*f+b*side
    w=smooth(19 if road.material!=2 else 23,other.half+.3,abs(road.axis-road.axis[index]))
    road.y+=w*(centre[1]+delta@plane-road.y)
    road.bank+=w*(road.right@plane-road.bank)

def foot(area,key,pts,title,loop=False,width=1.32):
    span=distances(pts)
    s=np.linspace(0,span[-1],int(span[-1]*2)+1)
    points=interp(s,span,pts)
    # Smooth out single-post serrations and the cramped ends of switchbacks.
    points=filt(points,3.8,loop)
    if loop:points[-1]=points[0]
    h=ground(utm(points))
    r=Ribbon(area,key,s,utm(points),width,2,loop=loop,sigma=0,heights=h)
    r.title=title
    r.path_contact=1
    area.by[key]=r
    return r

class Bend:
    name='Big Bend'
    origin=ORIGIN
    def __init__(self):
        self.roads=[]
        self.by={}
        self.fits=routes=fitted()
        info={v['id']:v['properties'] for v in read('data/features.geojson')['features']}
        for key,line in routes.items():
            if key in LINKS or key=='riverSpur':continue
            s,coords,_=sample(line,.5)
            h=ground(coords)
            r=Ribbon(self,key,s,coords,HALF.get(key,2.83 if key in LOOPS else 3.03),
                     4 if key in GRAVEL else 1,loop=key in LOOPS,sigma=0,heights=wheel(key,s,h))
            r.title=info[abs(LINES[key][0])]['name']
            r.through=key in MAIN
            r.road_contact=5
            if key=='old':
                r.kind[s>=MAVERICK]=1
                r.width+=.79*smooth(MAVERICK-33,MAVERICK+15,s)
            if key in SPANS:
                a,b,style=SPANS[key]
                r.spans=[SPANS[key]]
                r.structure[(s>=a)&(s<=b)]=2 if style=='tunnel' else 1
                # Protect the measured bridge polynomial and portal grade
                # from the generic running grade/smoothing in Ribbon.
                exact=wheel(key,np.clip(s,a-3,b+3),h)-ORIGIN[2]
                w=smooth(a-10,a,s)*smooth(b+10,b,s)
                r.y+=w*(exact-r.y)
            self.by[key]=r
        self.main=self.by['village']
        for key,ends in TIES.items():
            for end,parent in enumerate(ends):
                if parent:attach(self.by[key],self.by[parent],bool(end))
        for key,(parent,at,a,b) in LINKS.items():
            road=self.by[parent]
            title=info[abs(LINES[key][0])]['name']
            pt=road.pos(at)[[0,2]]
            g=routes[key]
            end=g.length if b is None else b
            path=xy(follow(g,np.linspace(a,end,int(abs(end-a))+1)))
            if key=='window':
                # Separate walk from parking. Keep the viewpoint on its
                # own closed survey loop at the original measured station.
                r=foot(self,key,path,title,True,1.57)
                link=foot(self,'basinWalk',np.array([pt,pt+[-29,15],pt+[-60,28],
                          r.p[0]+[42,-15],r.p[0]]),'Basin path',width=1.66)
                attach(link,road,at=at)
                attach(link,r,True,0.)
            else:
                path=np.vstack([pt,path])
                r=foot(self,key,path,title)
                attach(r,road,at=at)
        loop=self.by['santaEnd']
        path=np.vstack([loop.pos(123.55)[[0,2]],RIVER])
        bank=foot(self,'bank',path,'Santa Elena riverbank',width=1.68)
        attach(bank,loop,at=123.55)
        self.junctions={key:tuple(sh.LineString(self.by[v].p).project(sh.Point(self.by[key].p[-i])) if v else None
                        for i,v in enumerate(ends)) for key,ends in TIES.items()}
        for r in self.roads:
            assert np.isfinite(r.y).all()
            assert not r.loop or np.allclose(r.y[0],r.y[-1])
        self.points=np.vstack([r.p for r in self.roads])
        self.tree=cKDTree(self.points)
        self.widths=np.concatenate([r.width for r in self.roads])

    def geo(self,x,z):
        return x+ORIGIN[0],ORIGIN[1]-z

    def gap(self,xz):
        d,i=self.tree.query(xz)
        return d-self.widths[i]

    def guide(self,steps):
        """Join only at real intersections. Ease the steering over an apron."""
        portions=[]
        for name,lo,hi in steps:
            road=self.by[name]
            a=lo if lo is not None else road.axis[-1]
            b=hi if hi is not None else road.axis[-1]
            t=np.linspace(a,b,round(abs(a-b)*2)+1)
            piece=interp(t,road.axis,road.p)
            if portions:
                assert np.linalg.norm(portions[-1][-1]-piece[0])<.24,(name,lo,hi)
                piece=piece[1:]
            portions.append(piece)
        p=filt(np.vstack(portions),4.1)
        d=distances(p)
        s=np.linspace(0,d[-1],round(d[-1]/.42)+1)
        xz=interp(s,d,p)
        return pace(xz,s)

def pace(xz,s):
    # Match the 12 m/s sightseeing cruise used by Blue Ridge. Rear
    # approach, steering and braking are specific to each direction.
    facing=unit(np.gradient(xz,axis=0))
    k=np.linalg.norm(facing[14:]-facing[:-14],axis=1)/5.88
    target=np.clip(np.sqrt(3.3/np.maximum(.001,np.pad(k,7,mode='edge'))),3.6,12.)
    # Begin coasting before each tight bend.
    speed=np.minimum.accumulate((target**2+3.6*s)[::-1])[::-1]-3.6*s
    v=np.minimum(np.sqrt(speed),3+.5*(s[-1]-s))
    return np.c_[xz,s,v].astype('<f4')
