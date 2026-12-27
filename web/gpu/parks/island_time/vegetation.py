"""Wet forest, planted gardens, cloud forest, cinder and the open pāhoehoe coast.

The cover and true colour lookup chooses the habitat, not an individual
specimen. All instancing is repeatable in both views and both park entries.
"""
import numpy as np

from voyage import STOPS, read, smooth
from earth import DROPS, cascade
from forest import Nursery, tint
from geometry import place
from basalt import crater_mask, floes, hills

FOREST=['215634','417235','66943b','3c7034','80a73d','4b8a4c','245e40']
GARDEN=['4f893b','6b9736','537f32','83a233','3a693b','29613e']
RAINFOREST=['326e26','508f36','829c26','4e9535','39732b','6fa646','508a52']
OHIA=['3d6133','617442','667d33','487238','5e7d4c','405b34','457148']
SEDGE=['a69b55','b78843','c39d56','a68847','9f944d','969347','c2ac69']
BASALT=['525154','39393e','474348','524344','57555a','434045','676467']
WET=['5a5446','606651','57523b','465232','494a35','383d33']


class Habitat(Nursery):
    def __init__(self,g,p,biome):
        super().__init__(g,p)
        self.bio=biome
        self.code=p.code
        self.rain=p.code=='AKAK'
        self.bay=p.code=='HILO'
        self.volcano=p.code=='HAVO'
        self.looks=[]
        e,n,h=self.area.origin
        shots=read('profiles/sightlines.json')
        for code in (['HAVO','COCR'] if self.volcano else [p.code]):
            for name,view in shots[code].items():
                a,b,y=view['position']
                self.looks.append((a-e,n-b,y-h,view['subject_deg'],view['range_m'],name))
            for name,_,key,d,angle in STOPS[code]:
                if angle is None:continue
                x,y,z=self.area.by[key].pos(d)
                self.looks.append((x,z,y,angle,235 if self.rain else 68 if self.bay else 142,name))

    def sight(self,pts,reach=1.):
        """Keep the openings into the two ravines and the lower sightline
        above Waihonu Pond. Do not carve an artificial corridor into a
        distant hillside on the opposite side of a crater.
        """
        x,z=pts.T
        valid=np.ones(len(x),bool)
        ground=self.p.field(x,z)
        for a,b,y,angle,d,name in self.looks:
            if name=='Banyan Drive':continue
            limit=min(d+3,295 if self.rain else 125)
            i=np.where((abs(a-x)<limit+15)&(abs(b-z)<limit+15)&(ground>y-24*reach-.12*d))[0]
            if not len(i):continue
            t=np.deg2rad(angle)
            u=(x[i]-a)*np.sin(t)-(z[i]-b)*np.cos(t)
            v=(x[i]-a)*np.cos(t)+(z[i]-b)*np.sin(t)
            spread=(.14 if self.rain else .27)*np.maximum(u,0)
            valid[i]&=(u<-2)|(u>limit)|(abs(v)>reach*6.1+np.minimum(spread,27*reach))
        if self.rain:
            for k in range(2):
                u,v=cascade(x,z,k)
                valid&=(u>62)|(u<-99)|(abs(v)>(11*reach+17*smooth(-1,8,u)))
                # A low anchor behind the waterfall belongs to the hidden
                # 2 m support. A tall crown can poke out of the fine wall.
                wet=(abs(v)<(28 if k==0 else 18))&(u>-14)&(u<34)
                valid&=~wet|(ground>DROPS[k][4]-self.area.origin[2]+9)
        return valid

    def sprinkle(self,key,pts,scales,palette,base=0.,spread=.24,radius=0.,height=3.,end=0):
        n=len(pts)
        if not n:return
        x,z=pts.T
        ground=self.p.field(x,z)
        centers=np.c_[x,ground+base,z]
        sz=np.broadcast_to(scales,(n,))
        size=np.c_[sz,sz*self.random(1-spread,1+spread,n),sz]
        colors=tint(palette,self.random(0,1,n),self.random(.78,1.13,n))
        angle=self.random(0,6.28,n)
        variant=self.random(0,1,n)
        if self.rain and key=='treeRain':
            distance,node=self.p.rivers.center.query(pts)
            keep=(distance>5.28*sz+2.31)|(abs(ground-self.p.rivers.altitude[node])>29.)
            centers,size,angle,colors,variant,sz=(v[keep] for v in
                                   (centers,size,angle,colors,variant,sz))
        if self.volcano and key in ('treeLehua','treeRain','hillside'):
            # Puhimau is a break in the taller wet forest. Keep the
            # skyline low when seen from the far side of the pit.
            from pit import CENTER, grade
            d=np.hypot(x-CENTER[0],z-CENTER[1])
            # At Kealakomo the green signal on old lava is largely
            # low-growing cover and open scrub. The upper forest yields
            # to short windward stems on the dry shelf and pali.
            exposed=smooth(868.,648.,ground+self.area.origin[2])
            scale=(.42+.58*smooth(216,423,d))*(1.-.805*exposed)
            size*=scale[:,None]
            colors*=1.-(1.-scale[:,None])*[.29,.59,.27]
            keep=(d>201)|((grade(self.p,pts)<.84)&(ground>459))
            from rimwoods import retain
            keep&=retain(pts,variant)
            keep&=variant>=exposed*.48
            centers,size,angle,colors,variant,sz=(v[keep] for v in
                                   (centers,size,angle,colors,variant,sz*scale))
        self.g.group(key,place(centers,size,angle,colors,variant),end=end)
        if radius:
            self.g.solid(centers,radius*sz,height*size[:,1],base=-.81)

    def trees(self):
        pts,gap,k=self.samples(7.6 if self.bay else 7.2,274 if self.rain else 209)
        x,z=pts.T
        green,density=self.bio.at(pts)
        dry=self.p.kind[self.p.index(x,z)]<80
        keep=dry&(gap>2.12)&self.reserve(pts,2.4)&self.sight(pts)
        scale=self.random(.76,1.22,len(x))
        draw=self.random(0,1,len(x))
        if self.bay:
            from crownsight import bay
            bay(self,pts,gap,keep,draw,density,green)
            return
        slope=np.abs(self.p.field(x+2,z+1)-self.p.field(x-2,z-1))
        if self.rain:
            grove=smooth(382,246,np.hypot(x+550,z-169))
            from crownsight import approach
            amount=np.maximum(.87*density**1.6,.91*grove)
            approach(self,pts,amount,scale)
            keep&=(draw<amount)&(slope<6.)
            # A trunk down the bank can put its crown right across a rail,
            # even when its footprint clears the path by several metres.
            keep&=(self.structure[k]!=1)|(gap>6.8*scale)
            self.sprinkle('treeRain',pts[keep],scale[keep],FOREST,-.17,radius=.45,height=5.)
        else:
            amount=(.92*density+.181*green)*smooth(.43,.69,green)
            keep&=~crater_mask(pts,self.p.field(x,z))
            keep&=(draw<amount)&(slope<6.)
            tall=keep&(density>.67)&(self.random(0,1,len(x))<.25)
            small=keep&~tall
            scale*=.63+density*.46
            self.sprinkle('treeRain',pts[tall],scale[tall],FOREST,-.14,radius=.45,height=5.)
            self.sprinkle('treeLehua',pts[small],scale[small],OHIA,-.11,radius=.34,height=4.)
        # Distant groups have a single shared silhouette. Leave young lava
        # and cleared fields bare even beyond the detailed trunk tier.
        pts,gap,_=self.samples(16.2,745)
        x,z=pts.T
        green,density=self.bio.at(pts)
        keep=(gap>(168 if self.volcano else 212))&(self.random(0,1,len(x))<density*1.06)
        keep&=(self.p.kind[self.p.index(x,z)]<80)&self.sight(pts)
        if self.volcano:
            keep&=(green>.55)&~crater_mask(pts,self.p.field(x,z))
        self.sprinkle('hillside',pts[keep],self.random(11 if self.volcano else 15,23,sum(keep)),
                      OHIA if self.volcano else FOREST,-1.3)

    def groundcover(self):
        pitch=2.56 if not self.bay else 3.45
        pts,gap,k=self.samples(pitch,27.5)
        x,z=pts.T
        green,density=self.bio.at(pts)
        valid=(gap>.84)&(self.p.kind[self.p.index(x,z)]<80)&self.reserve(pts,.41)
        seed=self.random(0,1,len(x))
        lobe=.49+.23*np.sin(x*.031+z*.19)+.18*np.sin(x*.37-z*.017)+.16*np.cos(.27*z)
        if not self.bay:
            amount=density*smooth(.34,.59,green)*(.46+.57*lobe)
            if self.rain:
                amount=np.maximum(amount,.98*smooth(382,249,np.hypot(x+550,z-169)))
            else:amount*=.72
            bush=valid&(seed<amount)
            bush[bush]&=self.sight(pts[bush],.34)
            fern=bush&(self.random(0,1,len(x))<.32)&(gap>1.95)
            self.sprinkle('treeFern',pts[fern],self.random(.49,1.48,sum(fern)),RAINFOREST,-.073,
                          radius=.152,height=2.7)
            if self.rain:
                bud=bush&~fern&(self.random(0,1,len(x))<.188+.41*smooth(123,21,abs(k*.5-514)))
                self.sprinkle('ginger',pts[bud],self.random(.58,1.24,sum(bud)),RAINFOREST,-.02)
                bush&=~bud
            ti=bush&~fern
            self.sprinkle('ti',pts[ti],self.random(.57,1.4,sum(ti)),RAINFOREST)
            valid&=~bush
        if self.bay:
            # Small clumps near the lava blocks instead of uncut grass
            # filling a maintained garden.
            shore=self.p.field(x,z)<1.25
            ti=valid&(density>.74)&(seed<.085)
            self.sprinkle('ti',pts[ti],self.random(.58,1.23,sum(ti)),GARDEN)
            valid&=shore
        # Group several tussocks on each soil pocket. A grass seam along a
        # dark flow is distinct from the more uniformly open high pasture.
        if self.volcano:
            prob=(.146+.92*green-.41*density)*(.344+1.1*lobe)
            prob+=.28*smooth(4.1,1.4,gap)
            prob*=np.where(crater_mask(pts,self.p.field(x,z)),.009,1)
        elif self.bay:prob=.28
        else:prob=(.38+green*.27)*(.31+lobe)
        mask=valid&(self.random(0,1,len(x))<prob)
        anchor=pts[mask]
        pts=np.vstack((anchor,anchor+self.rng.normal(0,.49,anchor.shape),anchor+self.rng.normal(0,.67,anchor.shape)))
        d,i=self.lanes.query(pts)
        pts=pts[(d>self.width[i]+.52)&(self.p.kind[self.p.index(*pts.T)]<80)]
        if self.rain:
            # No grass through the arcade pavement or either step.
            y,j=self.lanes.query(pts)
            x,z=pts.T
            street=(x>3500)&(z<-1180)
            pts=pts[~street|(y>self.width[j]+2.97)]
        self.sprinkle('tuft',pts,self.random(.64,1.78,len(pts)),SEDGE if self.volcano else GARDEN,-.047)

    def stones(self):
        pts,gap,i=self.samples(3.25,58)
        x,z=pts.T
        y=self.p.field(x,z)
        grade=np.hypot(self.p.field(x+2,z)-y,self.p.field(x,z-2)-y)
        green,density=self.bio.at(pts)
        valid=(self.p.kind[self.p.index(x,z)]<80)&(gap>1.1)&self.reserve(pts,.54)
        if self.volcano:
            amount=(.003+.36*smooth(.53,.14,green)**1.45+.065*grade)
            # Smaller subangular slabs on smooth flows, deeper shatter
            # at the break of slope. Avoid a plain of identical boulders.
            amount*=.49+.38*np.sin(x*.043-z*.091)+.37*np.sin(z*.167)
        elif self.bay:amount=.009+.69*smooth(1.27,.14,y)
        else:amount=.01+.23*grade+.035*density
        ok=valid&(self.random(0,1,len(x))<amount)
        x,z,y=x[ok],z[ok],y[ok]
        n=len(x)
        size=np.minimum(self.random(.34,1.25,n)**2*(1.49+np.minimum(grade[ok],1.26)),gap[ok]*1.03)
        yaw=self.random(-.55,.55,n) if self.volcano else self.random(0,6.28,n)
        high=size*self.random(.19 if self.volcano else .41,.84,n)
        c=np.c_[x,y-.047*size,z]
        rocks=place(c,np.c_[size*1.22,high,size],yaw,
                     tint(BASALT if not self.rain else WET,self.random(0,1,n),self.random(.77,1.14,n)),
                     self.random(0,1,n))
        stable=np.ones(n,bool)
        if self.volcano:
            from pit import grade as slope
            stable=slope(self.p,np.c_[x,z])<.83
        self.g.group('rock',rocks[stable],end=256)
        hit=(high>.92)&stable
        self.g.solid(c[hit],size[hit]*.475,high[hit]*.44)


def plant(g,p,biome):
    garden=Habitat(g,p,biome)
    garden.trees()
    garden.groundcover()
    garden.stones()
    if garden.bay:
        from bayview import city
        city(g,p,garden)
    if garden.volcano:
        from caldera import pioneers
        pioneers(g,p,garden)
        from pit import landscape
        landscape(g,p,garden)
        from caldera import high_grass
        high_grass(g,p,garden)
        hills(g,p,garden)
        floes(g,p,garden)
        from rimwoods import restore
        restore(g,p,garden)
    if garden.rain:
        from ravine import plant_walls
        plant_walls(g,p,garden)
        p.rivers.woods(g,p,garden)
    print('planting',p.code,{k[0]:sum(map(len,v)) for k,v in g.groups.items()
                             if not k[0].startswith('box')},flush=True)
