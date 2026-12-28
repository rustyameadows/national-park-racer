"""Pavement, road furniture and race-only direction boards."""
import sys
import numpy as np
from country import ROOT,GRAVEL,TRAILS,unit,smooth
from roads import band
from geometry import rgb,grid
from places import Frame
from signs import arch
sys.path.append(str(ROOT/'web/gpu/parks/island_time'))
from furniture import on_course,turn_board,closure,pennants,park_sign

TONE=dict(park='78716b',point='82766a',highway='686566',orchard='686566')
LIFT=dict(court=.012,stoop=.042,farm=.028,park=.021,point=.014,turnout=.019,portal=.016,camp=.037,spur=.051,fold=.018,
          upper=.036,calf=.025,post=.015,postLot=.034,sunsetLot=.022,window=.049,
          inspireLot=.024,lookout=.051,link=.064,register=.073)

def edge(g,p,r,a,b,side,tint,step,lift):
    """Close both edges against the real triangles, even at a stacked turn."""
    n=max(1,round((b-a)/step))
    s=np.linspace(a,b,n+1)
    half=np.interp(s,r.axis,r.width)
    reach=1.08 if r.material!=2 else .48
    d=np.array([0.,.47,1.])
    size=half[:,None]+d*reach
    points=r.pos(np.broadcast_to(s[:,None],size.shape).ravel(),side*size.ravel()).reshape(n+1,3,3)
    base=p.field(points[:,:,0],points[:,:,2])-points[:,:,1]
    # Do not pass a long sloping face through the lower step of a trail.
    drop=np.minimum(-.63,np.minimum.reduce(base,axis=1)-.43)
    if r.name=='burr':
        # Continue the same underlap as the street at the byway.
        lift=lift-.043*smooth(17.,7.,s)
    points[:,0,1]+=lift
    points[:,1,1]+=lift-.073+.047*np.minimum(-.1,drop)
    points[:,2,1]+=drop
    normal=unit(np.cross(np.gradient(points,axis=1),np.gradient(points,axis=0)))*side
    uv=np.stack([side*size,np.broadcast_to(s[:,None],size.shape)],axis=-1)
    for k in range(0,n,80):
        part=slice(k,k+81)
        g.static(grid(points[part],tint,6,uv[part],normal[part]),end=1780)

def paving(g,p):
    # The Scenic Byways collection shows a narrow unstriped surface
    # inside Long Canyon. Keep both edge lines and yellow for Highway 12.
    for r in p.area.roads:
        k=r.name
        walk=k in TRAILS
        lift=LIFT.get(k,.044 if walk else .0 if r.through else .009)
        dirt='df9e68' if p.area.zone=='bry' else 'd79558' if k in ('fold','hq','notom','post','surprise') else 'c69463'
        if k in ('falls','escalante','pool','camp'):dirt='cda56e'
        if k=='singing':dirt='d18046'
        if k=='fold':dirt='de9c61'
        w=r.half
        spacing=.63 if walk else .82 if r.loop or k in ('calf','upper','turnout','camp','fold') else 1.46
        kind=41 if k in TONE else 3 if walk or k in GRAVEL else 2
        color=[*rgb(TONE[k]),round(100*(w-3))/255] if kind==41 else dirt if kind==3 else '625d5a' if k=='burr' else '857b70'
        def width(s):return np.interp(s,r.axis,r.width)
        boundaries=sorted({0.,r.axis[-1],*(v for a,b,_ in r.spans for v in [a,b])})
        for a,b in zip(boundaries,boundaries[1:]):
            tag=next((v for l,h,v in r.spans if l<=(a+b)*.5<=h),None)
            # The footbridge is built plank by plank at the same level.
            if tag=='walk':continue
            # Keep the painted through lane on top of Burr Trail at the fork.
            deck=(lambda s:-.037*smooth(17.,7.,s)) if k=='burr' else lift
            band(g,r,a,b,[lambda s:-width(s),0,width],[deck]*3,color,kind,spacing,
                 uv=[-w,0,w],limit=3600 if r.through else 1830)
            if tag:continue
            for side in (-1,1):
                edge(g,p,r,a,b,side,'c58a5b' if k=='fold' else 'b8885f' if not walk else dirt,spacing,lift)

def flag_finish(g,r,end):
    # Keep the east gate and folded ridges visible past the painted finish.
    for sign in [-1,1]:
        f=Frame(g,r.pos(end,sign*4.065),r.bearing(end))
        f.box(0,.78,0,.24,3.18,.26,'8c4d34',mode=1)
        f.box(0,2.38,0,.28,.16,.28,'f4be46',15,mode=1)
        f.box(0,.174,0,.54,.8,.57,'563627',mode=1)
        for i in range(4):
            for j in range(7):
                f.box(sign*.153*i,1.26+j*.142,.17,.156,.146,.082,
                      'ffe4a3' if (i+j)%2 else '192f35',9,mode=1)
        g.pads.append((*f.o[[0,2]],2.15))
    x=np.linspace(-3.48,3.48,25)
    for j in range(24):
        for i in range(2):
            band(g,r,end+(i-1)*.33,end+i*.33,x[j:j+2],[.067]*2,
                 'f9e9ba' if (i+j)%2 else '1b3334',16,mode=1,limit=239)

def race(g,t):
    if not t.race:return
    r,start,end,sections=t.race
    arch(g,r,start,False,t.title)
    if t.code in ('LCYN','BURR'):flag_finish(g,r,end)
    else:arch(g,r,end,True,t.title)
    area=t.areas[0]
    # Branch entrances and the clear edge over the Fold are left readable.
    omit=[]
    for key,(join,_) in area.junctions.items():
        if key not in ('portal','calf','turnout','upper'):continue
        if r.name!=dict(portal='highway',calf='highway',turnout='burr',upper='fold')[key]:continue
        road=area.by[key]
        f=Frame(g,road.pos(12),road.bearing(12))
        on_course(f,road.name+'-barrier',223,closure,road.half,1)
        omit.append(join)
    def clear(s):
        if any(abs(s-v)<32 for v in omit):return False
        if t.code=='BURR' and (5310<s<5470 or 5795<s<5891 or 6490<s<6588):return False
        return not any(a-16<s<b+18 for a,b,_ in r.spans)
    for s in np.arange(start+93,end-72,311. if t.code!='BURR' else 237.):
        if not clear(s):continue
        f=Frame(g,r.pos(s),r.bearing(s))
        on_course(f,'pennants-'+r.name,340,pennants,r.half+.8)
    yaw=np.unwrap(np.arctan2(r.forward[:,0],-r.forward[:,1]))
    prev=-300
    for s in np.arange(25 if r.loop else start+33,end-23,6.5):
        j=np.searchsorted(r.axis,s)
        delta=yaw[j+33]-yaw[j-33]
        if abs(delta)<.206 or s-prev<30 or not clear(s):continue
        turn=np.sign(delta)
        pos=r.pos(s,-turn*(r.half+.97))
        if area.gap(pos[None,[0,2]])[0]<.68:continue
        prev=s
        f=Frame(g,pos,r.bearing(s)-.21*turn)
        on_course(f,f'bend-{turn}',265,turn_board,turn)

SIGNS=[
 ('park',165,1,'BRYCE CANYON','NATIONAL PARK'),('park',454,1,'FAIRYLAND','POINT'),
 ('park',2480,1,'SUNRISE POINT','LODGE LOOP'),('park',3620,1,'SUNSET POINT','NAVAJO LOOP'),
 ('point',96,1,'INSPIRATION','POINT'),('point',2871,1,'BRYCE POINT','RIM TRAIL'),
 ('court',15,1,'BRYCE CANYON','LODGE'),('lodge',442,1,'SUNRISE POINT','QUEENS GARDEN'),('sunset',133,1,'SUNSET POINT','LOST & FOUND'),
 ('highway',1434,1,'GRAND STAIRCASE','ESCALANTE'),
 ('highway',6054,1,'ESCALANTE RIVER','TRAILHEAD'),('highway',7997,1,'CALF CREEK','LOWER FALLS'),
 ('highway',12924,1,'THE HOGBACK','SCENIC BYWAY 12'),('highway',17438,1,'UPPER FALLS','CALF CREEK'),
 ('orchard',38,1,'SCENIC BYWAY 12','BOULDER'),('highway',26099,1,'BOULDER','BURR TRAIL'),('highway',18351,-1,'ESCALANTE','SCENIC BYWAY 12'),
 ('calf',262,1,'CALF CREEK','LOST & FOUND'),
 ('burr',208,1,'BURR TRAIL','CAPITOL REEF'),('burr',10008,1,'DEER CREEK','CROSSING'),
 ('burr',16551,1,'LONG CANYON','THE GULCH'),('burr',18326,1,'SINGING CANYON','TURNOUT'),
 ('burr',29477,1,'WOLVERINE LOOP','SLICKROCK CAMP'),('burr',30646,-1,'BOULDER','LONG CANYON'),
 ('wolverine',65,1,'WOLVERINE','LOST & FOUND'),('burr',31285,1,'WOLVERINE WASH','CROSSING'),
 ('fold',90,1,'CAPITOL REEF','NATIONAL PARK'),('fold',3384,1,'UPPER MULEY','STRIKE VALLEY'),
 ('fold',4936,1,'SWITCHBACKS','STEEP GRADE'),('fold',8266,1,'NOTOM ROAD','THE POST'),
 ('fold',7516,-1,'BURR TRAIL','SWITCHBACKS'),('fold',11158,1,'SURPRISE CANYON','TRAILHEAD'),
 ('fold',12001,1,'HEADQUARTERS','CANYON'),('post',706,1,'THE POST','TRAILHEAD')]

def signs(g,p):
    area=p.area
    for key,s,side,title,note in SIGNS:
        if key not in area.by:continue
        r=area.by[key]
        pos=r.pos(s,(r.half+3.35)*side)
        if area.gap(pos[None,[0,2]])[0]<2.8:continue
        f=Frame(g,pos,r.bearing(s)+(0 if side>0 else np.pi)-.13*side)
        y=np.array([f.p(k,0,0) for k in (-1.31,1.31)])
        f.o[1]=float(p.field(y[:,0],y[:,2]).max())-.043
        if abs(f.o[1]-r.pos(s)[1])>1.46:continue
        park_sign(f,title,note)
    # Reflector posts on the outside of the harder bends.
    for r in area.roads:
        if r.name not in ('highway','burr','park','point'):continue
        s=np.arange(18.,r.axis[-1]-16.,29. if r.name=='burr' else 12.)
        yaw=np.unwrap(np.arctan2(r.forward[:,0],-r.forward[:,1]))
        change=np.interp(s+16,r.axis,yaw)-np.interp(s-16,r.axis,yaw)
        q=abs(change)>.118
        for a,b,_ in r.spans:q&=(s<a-5)|(s>b+5)
        if not q.any():continue
        side=-np.sign(change[q])*(r.half+1.02)
        at=r.pos(s[q],side)
        keep=area.gap(at[:,[0,2]])>.87
        base=at[keep]
        theta=np.interp(s[q][keep],r.axis,yaw)
        g.box(base+[0,.14,0],[.133,1.68,.122],'715139',theta,end=305)
        g.box(base+[0,.85,0],[.146,.17,.133],'f9e7b4',theta,9,end=311)
        g.box(base+[0,.937,0],[.15,.064,.141],'ffae2c',theta,15,end=315)
