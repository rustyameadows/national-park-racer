"""Four visits, three UTM frames, one road between the volcanic field and the prairie."""
from pathlib import Path
import sys

import numpy as np
from scipy.spatial import cKDTree
import shapely as sh

ROOT=Path(__file__).resolve().parents[4]
FIELD=ROOT/'geography/fieldwork/grand-canyon-country'
sys.path[:0]=[str(FIELD),str(ROOT/'web/gpu/parks/blue_ridge'),str(ROOT/'web/gpu')]
from paths import PLAY, AREA, PARKS, ORIGINS, ZONE, read, xy, utm
from alignment import fitted, MAIN, TIES
from controls import lot
from heights import ground, sample, follow
from plan import survey, choices, sectors, RIM_FORK, RIM_START
from survey import Ribbon, SCALE, smooth, filt, distances, interp, unit
from itinerary import Trip, timing
from network import RoadNetwork, attach

TITLES=dict(WACA='Walnut Canyon',BONI='Sunset Crater Volcano',WUPA='Wupatki',GRCA='Grand Canyon South Rim')
LAND=dict(walnut='Walnut Canyon',loop='Sunset Crater and Wupatki',rim='Grand Canyon South Rim')
ROADS=dict(entrance='Walnut Canyon Road',rimWalk='Rim Trail',upperWalk='Upper path',
           loop='Loop Road',lava='Lava Flow turn',bonito='Bonito path',cinder='Cinder Hills Overlook',
           visitor='Visitor center',drive='Desert View Drive',duck='Duck on a Rock',
           grandview='Grandview Point',moran='Moran Point',lipan='Lipan Point',
           navajo='Navajo Point',parking='Desert View',approach='Grandview finish')
# Full region in survey metres. Widths, verges and apron pitches are game choices.
HALF=dict(entrance=3.62,loop=3.8,drive=3.94,grandview=3.68,grandviewTurn=3.49,parking=3.62,
          lipan=3.43,moran=3.36,duck=3.22,navajo=3.28,cinder=3.05,cinderTurn=2.74)
WALKS=('rimWalk','upperWalk','bonito')
# Hand traces in NAD83/12N at the paved ends of public walks. Compare
# grandview-2023, lipan-2023, moran-2023, apron-2023 and tower-2023.
# These short walks stop above the drop, before any backcountry descent.
LOOKOUTS={
 'pointWalk':('Grandview rim','grandviewTurn',159.17,[(410971,3984190),(410971,3984206),
        (410968,3984220),(410967,3984229),(410972,3984233)]),
 'moranWalk':('Moran Point walk','moranTurn',104.73,[(416717,3984887),(416707,3984895),
        (416701,3984905),(416704,3984913),(416696,3984916)]),
 'lipanWalk':('Lipan Point walk','lipanTurn',16.94,[(423155,3987944),(423150,3987951),
        (423147,3987962),(423147,3987971)]),
 'towerWalk':('Desert View walk','parkingTurn',281.76,[(425489,3988893),(425489,3988917),
        (425497,3988942),(425530,3988938),(425549,3988942),(425551,3988958),
        (425543,3988971),(425546,3988984),(425563,3989001),(425573,3989026),
        (425589,3989028),(425600,3989045),(425590,3989067),(425585,3989086),
        (425598,3989103),(425594,3989117),(425585,3989126),(425571,3989134)]),
}
PRIMARY=dict(walnut='entrance',loop='loop',rim='drive')

def resample(pts,step=.5):
    axis=distances(pts)
    s=np.linspace(0,axis[-1],round(axis[-1]/step)+1)
    return s,interp(s,axis,pts)

class Country(RoadNetwork):
    def __init__(self,zone):
        self.zone=zone
        self.name=LAND[zone]
        self.origin=ORIGINS[zone]
        self.roads=[]
        self.by={}
        fits=fitted()
        self.fits={k:v for k,v in fits.items() if (ZONE.get(k) or ZONE[k[:-4]])==zone}
        if zone=='rim':
            # Merge the two inventory directions on the shared approach.
            self.fits.pop('parkingExit')
            stem,ring=lot(self.fits['parking'])
            self.fits['parking']=sh.LineString(stem)
            self.fits['parkingTurn']=sh.LineString(ring)
        for key,line in self.fits.items():
            if key in WALKS:continue
            s,coords,_=sample(line,.5)
            h=ground(zone,coords)
            r=Ribbon(self,key,s,coords,HALF.get(key,3.07 if line.is_ring else 3.21),1,
                     loop=line.is_ring,sigma=0,heights=h)
            r.title=ROADS[key.removesuffix('Turn')]
            r.through=key in MAIN
            r.road_contact=5
            self.by[key]=r
        self.main=self.by[PRIMARY[zone]]
        self.junctions={}
        for key,r in list(self.by.items()):
            if key in TIES:
                parents=TIES[key]
            elif r.loop:parents=(key[:-4],key[:-4])
            else:continue
            for j,parent in enumerate(parents):
                if parent:attach(r,self.by[parent],bool(j))
            self.junctions[key]=tuple(self.fits[k].project(sh.Point(self.fits[key].coords[-i])) if k else None
                                      for i,k in enumerate(parents))
        if zone=='walnut':
            self.walk('rimWalk','entranceTurn',120.66)
            self.walk('upperWalk','entranceTurn',149.02,True,'rimWalk')
        if zone=='loop':self.walk('bonito','lavaTurn',52.27)
        if zone=='rim':
            for key,(title,start,at,controls) in LOOKOUTS.items():
                self.walk(key,start,at,observations=controls,title=title)
        for r in self.roads:
            assert np.isfinite(r.y).all() and (not r.loop or np.allclose(r.y[0],r.y[-1])),r.name
            assert np.min(np.diff(r.s))>0,r.name
        self.points=np.vstack([r.p for r in self.roads])
        self.tree=cKDTree(self.points)
        self.widths=np.concatenate([r.width for r in self.roads])
        if zone=='rim':self.finish()

    def walk(self,key,start,at,reverse=False,end=None,observations=None,title=None):
        pts=np.array(observations,dtype=float) if observations else np.array(self.fits[key].coords)[::-1 if reverse else 1]
        road=self.by[start]
        first=utm(self.zone,road.pos(at)[[0,2]])
        if end:
            line=sh.LineString(self.by[end].p)
            stop=line.project(sh.Point(xy(self.zone,pts[-1])))
            pts[-1]=utm(self.zone,self.by[end].pos(stop)[[0,2]])
        s,q=resample(np.vstack((first,pts)))
        keep=smooth(0,4,s)*smooth(s[-1],s[-1]-4,s)
        q+=(filt(q,3.65)-q)*keep[:,None]
        r=Ribbon(self,key,s,q,1.39,2,sigma=0,heights=ground(self.zone,q))
        r.path_contact=1
        r.through=False
        r.title=title or ROADS[key]
        self.by[key]=r
        attach(r,road,at=at)
        if end:attach(r,self.by[end],True,stop)

    def finish(self):
        # The clock leaves Desert View Drive for Grandview Point and then
        # enters the outer aisle of the turnout. There is no second mesh.
        s,coords,_=sample(survey()['approach'],.5)
        p=xy(self.zone,coords)
        elevation=np.empty_like(s)
        width=np.empty_like(s)
        gap=np.full_like(s,np.inf)
        for name in ['drive','grandview','grandviewTurn']:
            road=self.by[name]
            d,i=cKDTree(road.p).query(p)
            use=d<gap
            gap[use]=d[use]
            di=np.sum((p[use]-road.p[i[use]])*road.forward[i[use]],axis=1)
            at=np.clip(road.axis[i[use]]+di,0,road.axis[-1])
            elevation[use]=np.interp(at,road.axis,road.y)
            width[use]=road.half
        assert np.max(gap-width)<-.25,(gap-width).max()
        r=Ribbon(self,'approach',s,coords,3.57,1,sigma=0,heights=elevation+self.origin[2])
        assert self.roads.pop() is r
        r.y=filt(elevation,.85)
        r.width[:]=width
        r.title=ROADS['approach']
        self.by['approach']=r
