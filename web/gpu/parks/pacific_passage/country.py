"""Washington roads in UTM 10N. One pavement for Explore and race timing."""
from pathlib import Path
import sys
import numpy as np
import shapely as sh
from scipy.spatial import cKDTree

ROOT=Path(__file__).resolve().parents[4]
FIELD=ROOT/'geography/fieldwork/pacific-passage'
sys.path[:0]=[str(FIELD),str(ROOT/'web/gpu/parks/blue_ridge'),str(ROOT/'web/gpu')]
from paths import AREA, PARKS, ORIGINS, ZONE, read, xy, utm, HERE
PLAY=("DIAB","DECP","EBEY")
from alignment import fitted, TIES, MAIN
from levels import bounded
from levels import bed,wheels
from heights import ground, sample, follow
from plan import survey as plans, timing_axes, choices, sectors, junction, GRID, connectors
from survey import Ribbon, SCALE, smooth, filt, distances, interp, unit
from itinerary import Trip, timing
from network import RoadNetwork, attach

TITLES=dict(DIAB='Diablo Lake',DECP='Deception Pass',EBEY='Ebey’s Landing')
LAND={AREA[k]:PARKS[k] for k in PLAY}
MAIN_AXES=dict(dia='cascade',pas='strait',pra='landing')
NAMES=dict(
    cascade='North Cascades Highway',dam='Diablo Dam Road',vista='Overlook entrance',turnout='Diablo Lake Overlook',
    launch='Boat launch',camp='Colonial Creek',knobLot='Thunder Knob parking',gorge='Ross Dam trailhead',
    lakeside='South campground',upper='Forest loop',middle='Camp road',north='North campground',bay='North camp loop',
    knob='Thunder Knob Trail',knobView='View spur',forest='Thunder Creek Trail',pyramid='Pyramid Lake Trail',
    inlet='Thunder Woods',peninsula='Shore path',diablo='Diablo Lake Trail',
    strait='State Route 20',rosario='Bowman Bay Road',beach='West Beach Road',west='West Beach',
    northBeach='North Beach Road',northLot='North Beach',bowman='Bowman Bay launch',picnic='Picnic area',
    cranberry='Cranberry Lake camping',point='Lighthouse Point Trail',light='Channel trail',head='Rosario Head Trail',
    cliffs='Rosario Head',lottie='Lottie Bay',pointLoop='Lighthouse Point',bowmanPath='Bowman Bay Trail',
    cross='Discovery Trail',goose='Goose Rock Trail',summit='Goose Rock',discovery='Perimeter Trail',tideline='North Beach Trail',
    landing='Prairie loop',engle='Engle Road',cook='Cook Road',cemetery='Cemetery Road',coupeville='Coupeville',
    terry='Terry Road',bluff='Bluff Trail',shore='Beach walk',casey='Fort Casey',bluffSouth='Landing trail')
# Authored game half-widths in metres. Deliberate passing space on the two
# spans. The 22 foot historical carriageway does not include the walks.
WIDTH=dict(cascade=4.53,dam=2.64,vista=3.48,turnout=3.35,launch=3.20,camp=2.91,knobLot=3.22,
           gorge=3.12,lakeside=2.36,upper=2.52,middle=2.43,north=3.25,bay=2.62,
           strait=4.69,rosario=3.44,beach=3.82,west=3.11,northBeach=3.32,northLot=3.08,
           bowman=2.96,picnic=2.91,cranberry=2.33,landing=3.58,engle=3.68,
           cook=3.17,cemetery=2.8,coupeville=3.41,terry=3.36)
TRAILS=dict(knob=1.22,knobView=1.08,forest=1.38,pyramid=1.02,inlet=1.06,peninsula=1.07,diablo=1.16,
           point=1.25,light=1.18,head=1.17,cliffs=1.14,lottie=1.14,pointLoop=1.03,bowmanPath=1.17,
           cross=1.16,goose=1.17,summit=1.11,discovery=1.15,tideline=1.12,
           bluff=1.22,shore=1.45,casey=1.19,bluffSouth=1.06)
GRAVEL=('gorge','bay','upper','lakeside','picnic','cemetery')
WALKS=set(TRAILS)
DECK_WIDTH=dict(arm=4.36,horsetail=5.206,canoe=3.71,**{'pass':3.71,'wall':2.64})
TRAILS['shelf']=1.22
NAMES['shelf']='Overlook path'
TRAILS['lantern']=1.29
NAMES['lantern']='Lighthouse path'
TITLES_FOR_BRIDGES=dict(arm='Thunder Arm',horsetail='Horsetail Creek',canoe='Canoe Pass',
                         **{'pass':'Deception Pass','wall':'Diablo Dam'})

class Country(RoadNetwork):
    def __init__(self,zone):
        self.zone=zone
        self.name=LAND[zone]
        self.origin=list(ORIGINS[zone])
        # Move only the runtime datum. Preserve the measured 2,538 m peaks
        # within the 16-bit local field while retaining a 1/16 m vertical step.
        if zone=='dia':self.origin[2]=640
        self.roads=[];self.by={}
        self.fits={k:v for k,v in fitted().items() if ZONE[k]==zone}
        # Short pedestrian connection visible in the 60 cm rim tile. Keep
        # it separate from the federal network and the timed centreline.
        ties=dict(TIES)
        if zone=='dia':
            self.fits['shelf']=sh.LineString([follow(self.fits['turnout'],161.8),
              (639991.,5396946.),(639983.,5396945.),(639975.,5396943.),(639965.,5396939.)])
            ties['shelf']=('turnout',None)
        if zone=='pra':
            from beach import berm
            walk=self.fits['shore']=berm()
            # Path to the lighthouse, digitised against pra-casey.
            self.fits['lantern']=sh.LineString([self.fits['casey'].coords[0],
                (523725.,5334096.),(523724.,5334112.),(523719.,5334143.),
                (523698.,5334191.),(523698.,5334201.),(523712.,5334210.),
                (523721.,5334213.)])
            ties['lantern']=('casey',None)
            spur=self.fits['bluffSouth']
            t,q,_=sample(spur,.5)
            goal=walk.interpolate(walk.project(sh.Point(q[-1])))
            q+=(np.asarray(goal.coords[0])-q[-1])*smooth(t[-1]-25.,t[-1],t)[:,None]
            self.fits['bluffSouth']=sh.LineString(q)
        if zone=='pas':
            # The 4 m source cells cannot resolve the pier or a person.
            # Jog the path under the 38 foot approach, clear of the truss
            # support. This is the game path, not a surveyed realignment.
            g=self.fits['cross']
            st,q,_=sample(g,.5)
            q[:,1]-=4.82*smooth(307.,324.,st)*smooth(st[-1],334.,st)
            self.fits['cross']=sh.LineString(q)
        self.spans={}
        self.junctions={}
        for k,g in self.fits.items():
            if k=='cross':
                s,coords,_=sample(g,.5)
                axis,_,values,_,_=bed(k)
                h=np.interp(s,axis,values);bank=np.zeros_like(h);spans=[]
            elif k in ('shelf','shore','bluffSouth','lantern'):
                s,coords,_=sample(g,.5)
                h=bounded(ground(zone,coords),s,.218)
                if k!='shelf':h=np.maximum(h,2.16)
                bank=np.zeros_like(h);spans=[]
            else:s,coords,h,bank,spans=bed(k)
            # The tip of a tight parking loop can sit between two half-metre
            # samples. Retain the actual junction vertex on the parent line.
            if k in ('knobLot','northLot'):
                for name,parents in ties.items():
                    for j,parent in enumerate(parents):
                        if k!=parent:continue
                        at=g.project(sh.Point(self.fits[name].coords[-j]))
                        i=int(np.argmin(abs(s-at)))
                        if 0<i<len(s)-1:
                            s=s.copy();s[i]=at
                coords=follow(g,s)
            half={**WIDTH,**TRAILS}[k]
            material=2 if k in TRAILS else 1
            r=Ribbon(self,k,s,coords,half,material,loop=g.is_ring,sigma=0,heights=h)
            r.y=h-self.origin[2]
            # A walkable gravel strip above the game's chosen tide. Keep
            # the underlying field heights in the survey unchanged.
            if k in ('shore','bluffSouth','bluff','tideline'):r.y=np.maximum(r.y,1.70)
            r.bank=bank.copy()
            r.through=k in MAIN
            r.title=NAMES[k]
            r.road_contact=5
            r.path_contact=1
            r.spans=list(spans)
            for l,u,tag in spans:
                self.spans[tag]=(r,l,u)
                inside=(s>=l)&(s<=u)
                r.structure[inside]=1
                lead=26 if tag in ('arm','canoe','pass') else 10
                w=smooth(l-lead,l,s)*smooth(u+lead,u,s)
                r.width+=w*(DECK_WIDTH[tag]-r.width)
            self.by[k]=r
        self.main=self.by[MAIN_AXES[zone]]
        for k,parents in ties.items():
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
        # Share a single grade over long, shallow parking entrances.
        for k,parent in [('turnout','vista'),('knobLot','north'),('gorge','cascade'),
                         ('west','beach'),('northLot','northBeach'),('bay','knobLot'),
                         # The Perimeter Trail crosses SR 20 at grade.
                         # The Discovery underpass is a separate crossing.
                         ('discovery','strait')]:
            if k not in self.by:continue
            self.apron(self.by[k],self.by[parent])
        if zone=='pra':
            # The pedestrian line at the foot of the bluff rejoins the
            # shoreline on the outside of the road. Preserve the road.
            self.apron(self.by['bluff'],self.by['landing'])
            self.apron(self.by['shore'],self.by['landing'])
            self.apron(self.by['bluffSouth'],self.by['landing'])
        for r in self.roads:
            assert np.isfinite(r.y).all() and (not r.loop or np.allclose(r.y[0],r.y[-1])),r.name
            assert np.min(np.diff(r.s))>0,r.name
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
        if zone=='pas':self.crossing()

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
        # The timer turns off SR 20 onto West Beach Road. Derive the
        # rounded timing line from both physical lanes without duplicating them.
        s,q,_=sample(plans()['crossing'],.5)
        xy0=xy('pas',q)
        z=np.zeros_like(s);width=np.zeros_like(s);gap=np.full_like(s,np.inf)
        start=0.
        for key,lo,hi in connectors(plans())['crossing']:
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
        r=Ribbon(self,'crossing',s,q,4.45,1,sigma=0,heights=z+self.origin[2])
        assert self.roads.pop() is r
        r.y=filt(z,1.15);r.width[:]=width
        r.title=TITLES['DECP']
        self.by['crossing']=r
