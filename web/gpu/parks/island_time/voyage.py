"""Two circuits, two open stages and three returnable areas on Hawaiʻi Island."""
from pathlib import Path
import sys
import numpy as np

ROOT = Path(__file__).resolve().parents[4]
FIELD = ROOT/'geography/fieldwork/island-time'
sys.path[:0] = [str(FIELD),str(ROOT/'web/gpu/parks/blue_ridge'),str(ROOT/'web/gpu')]
from paths import FRAME, PLAY, read
from alignment import VISITS, OPTIONS, fitted, heights, direction
from survey import Ribbon, SCALE, smooth, filt, distances, interp, unit
from itinerary import Trip, timing

TITLES = {
    'AKAK':('ʻAkaka Falls','Hāmākua Coast','Rainforest'),
    'HILO':('Hilo Bay','Waiākea Peninsula','Hilo Bay'),
    'HAVO':('Hawaiʻi Volcanoes','Hawaiʻi Volcanoes National Park','Kīlauea'),
    'COCR':('Chain of Craters Road','Hawaiʻi Volcanoes National Park','Kīlauea'),
}
# Half-width in survey metres, then visual surface. A section with
# structure=1 has its own traversal level above a channel or a stretch of sea.
ROADS={
    'falls':('Rainforest loop',4.12,2),
    'approach':('ʻAkaka Falls Road',3.53,1),
    'town':('Old Māmalahoa Highway',3.51,1),
    'kalani':('Kalani Loop',2.86,4),
    'garden':('Liliʻuokalani Gardens',4.42,1),
    'peninsula':('Waiākea Peninsula',3.66,1),
    'pier':('Island landing',2.65,4),
    'islet':('Mokuʻola',1.97,2),
    'gardenPath':('Garden walk',2.08,2),
    'red':('Waihonu crossing',1.78,2),
    'rim':('Crater Rim Drive',4.50,1),
    'west':('Kīlauea Overlook',2.93,4),
    'steam':('Steam Vents',3.11,4),
    'vent':('Wahinekapu',1.66,2),
    'craterTrail':('Crater Rim Trail',1.91,2),
    'rimPath':('Kīlauea Overlook path',1.63,2),
    'rimApron':('Uēkahuna pullout',2.97,4),
    'ikiRoad':('Kīlauea Iki Overlook',2.87,4),
    'iki':('Kīlauea Iki Trail',1.76,2),
    'cone':('Puʻupuaʻi',2.84,4),
    'devastation':('Devastation access',2.87,4),
    'cinder':('Devastation Trail',1.76,2),
    'chain':('Chain of Craters Road',4.48,1),
    'pali':('Kealakomo',3.12,4),
    'puhimau':('Puhimau',2.80,4),
    'turnout':('Upper flows',2.95,4),
    'maunaulu':('Maunaulu',3.12,1),
    'return':('Maunaulu return',2.78,4),
}
DECKS={
    'falls':[(208,239,'stream'),(540,567,'stream')],
    'gardenPath':[(409,442,'stone')],
    'red':[(85,114,'stone'),(121,190,'vermilion')],
    'islet':[(4,108,'footbridge')],
}
SECTORS = {
    'AKAK':[(685,'Fern hollow'),(92,'Kahūnā'),(225,'Stream crossing'),(342,'ʻAkaka Falls'),(535,'Upper bridge')],
    'HILO':[(958,'Banyan Drive'),(133,'Lihiwai'),(312,'Hilo Bay'),(485,'Mokuʻola'),(715,'Garden return')],
    'HAVO':[(240,'Uēkahuna'),(720,'Kīlauea Overlook'),(2820,'Steam Vents'),(4330,'Summit junction'),
            (6320,'Kīlauea Iki'),(8070,'Cinder forest')],
    'COCR':[(15000,'High shelf'),(15705,'Kealakomo'),(19410,'Hōlei Pali'),(22985,'Low switchback'),
            (25680,'Coastal plain'),(27580,'Pacific')],
}
ROWS={
    'AKAK':[.044,.229,.384,.604,.857], 'HILO':[.043,.201,.362,.541,.718,.907],
    'HAVO':[.036,.141,.263,.386,.526,.637,.782,.915],
    'COCR':[.035,.107,.195,.292,.392,.489,.580,.666,.743,.836,.921],
}


def set_pose(r, p):
    r.p=p
    r.forward=direction(p,r.loop)
    r.right=r.forward[:,::-1]*[-1,1]
    r.s=distances(p)
    r.length=r.s[-1]


def anchor(r,other,end=False,station=None,move=True):
    """Fit the spur end to its actual neighbour, including the wheel gradient."""
    i=-1 if end else 0
    j=(np.argmin(np.linalg.norm(other.p-r.p[i],axis=1)) if station is None
       else np.argmin(abs(other.axis-station)))
    target=other.p[j]
    delta=target-r.p[i]
    # Rebuild the approach in distance order. Preserve enough intermediate
    # samples for the binary road reader (max 2.5 m between supports).
    if move:
        length=np.linalg.norm(delta)
        assert length<24.,(r.name,other.name,length)
        span=min(r.length*.46,max(14.,length*2.9))
        weight=smooth(span,0,np.abs(r.s-r.s[i]))
        set_pose(r,r.p+delta*weight[:,None])
    slope=np.gradient(other.y,other.s)[j]
    q=r.p-target
    height=other.y[j]+(q@other.forward[j])*slope+(q@other.right[j])*other.bank[j]
    dist=abs(r.s-r.s[i])
    reach=min(.46*r.length,max(24.,abs(height[i]-r.y[i])*10.))
    r.y+=(height-r.y)*smooth(reach,other.half+.75,dist)
    assert np.linalg.norm(r.p[i]-target)<.01 and abs(r.y[i]-other.y[j])<.001


def harden(r,src,key):
    """Damp source noise in distance space, retaining the survey for comparison."""
    loop=r.loop
    cap=.29 if key=='iki' else .185 if key in ('cinder','falls','vent','red') else .11
    span={'falls':5.,'islet':3.,'garden':6.,'red':2.1,'gardenPath':3.5,'iki':6,
          'cinder':4.,'rim':14.,'chain':13.,'approach':10.}.get(key,7.)
    # Least upper and greatest lower Lipschitz envelopes preserve both rises
    # and descents. Use actual arc length around the closing seam.
    if loop:
        y=np.tile(src[:-1],3)
        d=np.concatenate([r.s[:-1]+i*r.length for i in range(3)])
    else:
        y=src
        d=r.s
    def roof(a):
        return np.maximum(np.maximum.accumulate(a+d*cap)-d*cap,
                          np.maximum.accumulate((a-d*cap)[::-1])[::-1]+d*cap)
    h=.5*(roof(y)-roof(-y))
    if loop:h=h[len(src)-1:len(src)*2-1]
    arc=np.linspace(0,r.length,len(r.s))
    profile=filt(np.interp(arc,r.s,h),span/arc[1],loop)
    r.y=np.interp(r.s,arc,profile)-r.area.origin[2]
    if key in ('garden','rim','chain','approach'):
        v=r.forward
        k=(np.gradient(v,r.s,axis=0)*r.right).sum(axis=1)
        r.bank=filt(np.clip(-k*.97,-.044,.044),13,loop)
        if not loop:r.bank*=smooth(0,52,r.s)*smooth(0,52,r.length-r.s)


def connect(a,name,coords,half,material,level):
    points=np.asarray(coords)
    d=distances(points)
    stations=np.linspace(0,d[-1],1+round(2*d[-1]))
    p=interp(stations,d,points)
    en=np.c_[*a.geo(*p.T)]
    grade=np.interp(stations,d,level)+a.origin[2]
    r=Ribbon(a,name,stations,en,half,material,sigma=0,heights=grade)
    r.y=grade-a.origin[2]
    r.title=name
    return r


def ramp(r,margin):
    lo,hi=r.y[0],r.y[-1]
    # Straight middle between gently rounded tangencies on short connectors.
    w=np.minimum(smooth(0,margin,r.s),smooth(r.length,r.length-margin,r.s))
    d=np.r_[0,np.cumsum((w[1:]+w[:-1])*.5*np.diff(r.s))]
    r.y=lo+(hi-lo)*d/d[-1]


class Island:
    def __init__(self,code):
        self.code=code
        self.name=TITLES[code][2]
        self.origin=FRAME[code]
        self.roads=[]
        self.pins=[]
        keys=VISITS[code] if code in ('AKAK','HILO') else VISITS['HAVO']+VISITS['COCR']
        self.by={}
        for key in keys:
            title,w,mat=ROADS[key]
            s,p=fitted(key)
            altitude=heights(code,key,s,p)
            if code in ('HAVO','COCR'):
                import strata
                strata.trace(*p.T,altitude)
            path=Ribbon(self,key,s,p,w,mat,key in ('garden','falls','iki'),0,altitude)
            path.title=title
            path.road_contact=5
            path.path_contact=6 if key in ('falls','gardenPath','red') else 1
            path.through=key in ('rim','chain','falls','garden')
            if key=='iki':
                # With two widened treads the upper switchback crosses
                # the Crater Rim guardrail. Keep the road exactly on its
                # measured line and pull the inside bend back up to 7 m.
                rim=self.by['rim']
                normal=rim.right[np.argmin(abs(rim.axis-6979))]
                apex=path.s[np.argmin(abs(s-2844))]
                weight=np.exp(-((path.s-apex)/21)**2)
                set_pose(path,path.p+7*weight[:,None]*normal)
            harden(path,altitude,key)
            for start,end,kind in DECKS.get(key,[]):
                idx=(s>=start)&(s<=end)
                path.structure[idx]=1
                if kind!='stone':path.kind[idx]=3
                path.spans.append((start,end,kind))
            self.by[key]=path
        self.main=self.roads[0]
        b=self.by
        if code=='AKAK':
            # The final parking apron falls outside the county road record.
            r=b['approach']; dest=b['falls']
            # Preserve the real T at the foot of the climb and the two
            # separate ways around the short residential block uphill.
            anchor(r,b['town'])
            for end in (False,True):anchor(b['kalani'],r,end)
            pt=dest.pos(723)
            end=r.pos(r.axis[-1])
            spur=connect(self,'Park entrance',[end[[0,2]],pt[[0,2]]],2.9,4,[end[1],pt[1]])
            b['entry']=spur
            mask=smooth(r.axis[-1]-105,r.axis[-1],r.axis)
            r.y+=(pt[1]+1.4-r.y[-1])*mask
            spur.y=np.linspace(r.y[-1],pt[1],len(spur.s))
            anchor(spur,r,False,r.axis[-1])
            anchor(spur,dest,True,723)
            ramp(spur,5.)
            # Short sided timber balcony. Stand beyond the shelf to see
            # the pool. The racing line never leaves the main loop.
            pos=dest.pos(428)
            over=connect(self,'Falls lookout',[pos[[0,2]],dest.pos(428,15.)[[0,2]]],
                         2.55,3,[pos[1],pos[1]+.20])
            over.structure[over.axis>4.25]=1
            over.spans.append((4.25,15.,'belvedere'))
            b['over']=over
            # The smaller waterfall falls below the near rail from the
            # racing line. A short side deck clears the intervening bank
            # without changing that measured race or the lip elevation.
            pos=dest.pos(167)
            branch=connect(self,'Kahūnā lookout',[pos[[0,2]],dest.pos(167,19.)[[0,2]]],
                           2.37,3,[pos[1],pos[1]+.91])
            branch.structure[branch.axis>4.25]=1
            branch.spans.append((4.25,19.,'belvedere'))
            ramp(branch,5.5)
            b['kahuna']=branch
        elif code=='HILO':
            anchor(b['peninsula'],b['garden'],False,559)
            anchor(b['peninsula'],b['garden'],True,0)
            anchor(b['pier'],b['garden'])
            anchor(b['islet'],b['pier'])
            anchor(b['gardenPath'],b['garden'])
            anchor(b['gardenPath'],b['garden'],True)
            anchor(b['red'],b['gardenPath'])
            anchor(b['red'],b['gardenPath'],True)
        else:
            rim,chain=b['rim'],b['chain']
            anchor(chain,rim,False,rim.axis[-1])
            for key in ('steam','ikiRoad'):
                for end in (False,True):anchor(b[key],rim,end)
            anchor(b['west'],rim)
            anchor(b['vent'],b['steam'])
            # The road is on the back of the high ledge. Keep both paths
            # into the rim trail instead of moving the actual race inward.
            def footpath(a,key,left,right):
                start,end=left.pos(left.axis[-1]),right.pos(0)
                short=connect(a,key,[start[[0,2]],end[[0,2]]],1.71,2,[start[1],end[1]])
                b[key]=short
                anchor(short,left,False,left.axis[-1])
                anchor(short,right,True,0)
                ramp(short,4.)
            anchor(b['rimApron'],rim)
            anchor(b['craterTrail'],b['vent'],True,b['vent'].axis[-1])
            anchor(b['rimPath'],b['craterTrail'],True,586.72)
            footpath(self,'West access',b['west'],b['rimPath'])
            footpath(self,'Uēkahuna path',b['rimApron'],b['craterTrail'])
            anchor(b['cone'],rim,True)
            anchor(b['devastation'],rim,True)
            anchor(b['cinder'],b['devastation'])
            for key in ('pali','puhimau','turnout'):
                for end in (False,True):anchor(b[key],chain,end)
            anchor(b['maunaulu'],chain)
            for end in (False,True):anchor(b['return'],b['maunaulu'],end)
            # Walk onto the slatted timber platform above the grass at
            # Kealakomo. Keep the junction and the main race unaffected.
            start=b['pali'].pos(71)
            dir=np.radians(166)
            end=start[[0,2]]+24.*np.array([np.sin(dir),-np.cos(dir)])
            deck=connect(self,'Kealakomo deck',[start[[0,2]],end],2.81,3,[start[1],start[1]+.37])
            deck.structure[deck.axis>4.88]=1
            deck.spans.append((4.97,24.,'belvedere'))
            ramp(deck,5.2)
            b['platform']=deck
            left,right=b['ikiRoad'],b['iki']
            start=left.pos(52)
            end=right.pos(3541)
            tie=connect(self,'Rim path',[start[[0,2]],end[[0,2]]],1.68,2,[start[1],end[1]])
            b['walk']=tie
            anchor(tie,left,False,52)
            anchor(tie,right,True,3541)
            ramp(tie,3.5)
        for r in self.roads:
            assert np.all(np.isfinite(r.y)) and np.diff(r.s).min()>.01,r.name
            assert np.diff(r.s).max()<2.,r.name

    def geo(self,x,z):
        return self.origin[0]+x,self.origin[1]-z


# Separate selectable drives and arrivals. Headings are grid bearings in
# degrees when looking across a view, otherwise follow the approach tangent.
STOPS = {
  'AKAK':[
    ('ʻAkaka Falls','A window into the Kolekole gorge','falls',357,240),
    ('Kahūnā Falls','A slender cascade across the canopy','kahuna',17.4,337),
    ('Fern bridge','Tree ferns and running water under the boards','falls',193,None),
    ('The plunge pool','Look down through the opening in the cliff','over',13.35,254),
    ('Ginger bend','The last bridge below the bright ginger','falls',514,None),
    ('Honomū','The old uphill road from the edge of town','approach',62,None),
    ('Field bends','The last open fields above the coast','approach',3737,None),
    ('Park entrance','Find the short lane to the gorge','approach',5202,None),
  ],
  'HILO':[
    ('Waihonu Pond','Take the low path to the red bridge','red',75,49),
    ('The seawall','The bay to the left and gardens to the right','garden',208,None),
    ('Liliʻuokalani Gardens','Follow the garden path under the branches','gardenPath',24,None),
    ('Stone lanterns','Turn towards the water from the east bank','gardenPath',345,278),
    ('Island landing','Leave the road for the long span','pier',111.35,339),
    ('Mokuʻola','Look back to the shore from Coconut Island','islet',146,144),
    ('Banyan Drive','A low ceiling of branches beyond the turn','garden',610,None),
    ('Waiākea Peninsula','Follow the coast past the waterfront buildings','peninsula',236,None),
    ('Ice Pond turn','Curve inland towards the long return','peninsula',730,None),
  ],
  'HAVO':[
    ('Kīlauea Iki Overlook','Across the cooling floor towards Puʻupuaʻi','ikiRoad',59,246),
    ('Uēkahuna','Across the western wall from Crater Rim Trail','craterTrail',283,187),
    ('Kīlauea Overlook','Step down through the nested rims','craterTrail',608,146),
    ('Steam Vents','A pocket of pale steam in the tall grass','steam',114,None),
    ('Wahinekapu','The lip of the caldera beyond the vapour','vent',145,204),
    ('Crater floor','Follow the pale trace across fractured lava','iki',780,None),
    ('Forest switchbacks','An uphill line back to the tree ferns','iki',2120,None),
    ('Puʻupuaʻi','The cinder cone above the old lava lake','cone',25,286),
    ('Devastation Trail','Follow the cinders north from the junction','cinder',59,None),
    ('Road to the sea','Leave the rim for Chain of Craters Road','chain',40,None),
  ],
  'COCR':[
    ('Kealakomo','Look down the slope towards the Pacific','platform',6,166),
    ('Puhimau Crater','Grass and trees around a deep pit','puhimau',37,8),
    ('Upper flows','A dark seam through the forest','turnout',65,145),
    ('Maunaulu','A quiet return through the old flows','maunaulu',439,None),
    ('High shelf','The last patch of open grass before the drop','chain',15039,None),
    ('Hōlei Pali','The road folds back below the escarpment','chain',19295,None),
    ('Low switchback','Follow the second turn out onto the plain','chain',22815,None),
    ('Looking inland','A wall of dark rock beyond the low grass','chain',26300,323),
    ('Pacific shore','Follow the road above the surf','chain',28180,None),
    ('End of the road','A low bluff, breaking waves and open water','chain',30039,115),
  ],
}
DRIVES={
  'AKAK':[
    ('Two falls','One circuit through the rainforest','falls',0,0),
    ('Honomū climb','From the field edge up to the park','approach',20,5212),
    ('Back to town','Follow the turns downhill towards the Pacific','approach',5140,40),
  ],
  'HILO':[
    ('Around the gardens','Stay by the bay, then turn under the banyans','garden',0,0),
    ('Peninsula drive','Follow Banyan Drive to the outer shore','peninsula',8,1864),
    ('Garden walk','Cross the lawn and find the pond','gardenPath',8,442),
    ('Out to Mokuʻola','Follow the rebuilt span to the island','islet',1,171),
  ],
  'HAVO':[
    ('Crater Rim Drive','Follow the high road to the coast junction','rim',36,9255),
    ('Kīlauea Iki loop','Climb the switchbacks and cross the crater','iki',0,0),
    ('Cinder walk','Follow Devastation Trail towards the cone','cinder',10,733),
    ('Summit to sea','Stay on the road all the way to the cliffs','through',0,0),
    ('Crater Rim Trail','Walk the high ledge from Uēkahuna to Wahinekapu','craterTrail',12,2795),
  ],
  'COCR':[
    ('Through the craters','Leave the summit and watch the forest open','chain',32,15070),
    ('Pali descent','Both long returns and the low coastal run','chain',15080,30064),
    ('Lava and surf','Trace the coastal road above the water','chain',26100,30060),
    ('Back to the rim','Climb from the Pacific to Uēkahuna','through',1,0),
  ],
}
# Desk, then five candidate pairs. Each refers to an actual visit and a
# section of wheel support. No missing property is placed in water or lava.
WINDOWS={
 'AKAK':('Rainforest','approach',5151,1),
 'HILO':('Hilo Bay','garden',914,-1),
 'HAVO':('Kīlauea','devastation',62,1),
 'COCR':('Kīlauea','devastation',62,1),
}
ITEMS={
 'AKAK':[(1,'falls',144,2.38,1),(2,'falls',240,-2.5,1),(4,'falls',519,2.2,-1),
         (5,'approach',126,-2.1,1),(6,'approach',3830,2.1,1)],
 'HILO':[(1,'garden',257,2.79,1),(2,'gardenPath',142,-.86,1),(5,'islet',135,.8,1),
         (7,'peninsula',178,1.64,1),(8,'peninsula',847,-1.81,-1)],
 'HAVO':[(0,'ikiRoad',71,1.28,1),(2,'craterTrail',564,1.27,1),(3,'steam',89,-1.35,1),
         (5,'iki',925,.81,-1),(8,'cinder',421,-.73,1)],
 'COCR':[(1,'puhimau',52,1.27,1),(2,'turnout',105,-1.28,1),(3,'maunaulu',652,1.45,1),
         (6,'chain',22998,2.7,1),(9,'chain',29910,-2.37,-1)],
}


def through(area,reverse):
    # Ease only the *guided* turn on the common 3-way junction. The road
    # surfaces and the two timing strips retain their independent endpoints.
    a,b=area.by['rim'],area.by['chain']
    first=a.between(50,a.axis[-1])[:,:2]
    last=b.between(0,30060)[:,:2]
    joined=np.vstack((first,last[1:])).astype(float)
    j=len(first)-1
    joined[j-48:j+48]=filt(joined[j-48:j+48],6)
    if reverse:joined=joined[::-1].copy()
    d=distances(joined)
    # Guide.sample indexes a uniform distance grid. Re-space the
    # filtered junction so the car never jumps between samples.
    joined=interp(np.linspace(0,d[-1],len(d)),d,joined)
    d=distances(joined)
    k=unit(np.gradient(joined,axis=0))
    turn=np.linalg.norm(k[14:]-k[:-14],axis=1)/5.88
    speed=np.clip(np.sqrt(3.2/np.maximum(.001,np.pad(turn,7,mode='edge'))),3.,12.)
    speed=np.minimum(speed,3.+.5*(d[-1]-d))
    return np.c_[joined,d,speed].astype('<f4')


class Journey(Trip):
    def __init__(self,code,area):
        self.code=code
        self.title,self.park=TITLES[code][:2]
        self.origin=FRAME[code]
        self.stops,self.guides,self.landmarks=[],[],[]
        self.areas=[area]
        r,_,_,end,__,___,start=OPTIONS[code][0]
        self.race=area.by[r],start,end or area.by[r].axis[-1],SECTORS[code]
        for title,sub,key,station,look in STOPS[code]:
            road=area.by[key]
            yaw=road.bearing(station) if look is None else np.radians(look)
            self.pin(title,sub,road.pos(station),yaw)
        for title,sub,key,lo,hi in DRIVES[code]:
            if key=='through':
                samples=through(area,bool(lo))
            else:
                road=area.by[key]
                samples=road.between(lo,hi or road.axis[-1])
            assert np.diff(samples[:,2]).min()>0
            self.guide(title,sub,samples)
        for region in (['HAVO','COCR'] if code in ('HAVO','COCR') else [code]):
            for label,entry in read('profiles/sightlines.json')[region].items():
                e,n,h=entry['target']
                self.landmarks.append([label,round(e-self.origin[0],2),round(self.origin[1]-n,2),round(h)])

    def trace(self):
        return timing(self,ROWS[self.code])
