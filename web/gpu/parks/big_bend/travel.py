"""Paving, banked ledges, a creek crossing, the through tunnel and local race cues."""
import sys
import numpy as np
from scipy.spatial import cKDTree

from bend import ROOT, MAIN, GRAVEL, LINKS, MAVERICK, BRIDGE, TUNNEL, smooth, interp
from roads import band, tunnel
from geometry import rgb
from places import Frame
from signs import arch
sys.path.append(str(ROOT/'web/gpu/parks/island_time'))
from furniture import on_course, turn_board, closure, pennants, park_sign

def bridge(g,r,p):
    # Deck follows the quadratic from the 2019 class-17 returns.
    a,b=BRIDGE
    w=r.half
    band(g,r,a,b,[w,-w],[-.365,-.365],'776957',5)
    for k in [-1,1]:
        face=k*(w+.098)
        band(g,r,a,b,[k*w,k*(w+.43),k*(w+.43),2.85*k],[.002,.026,-.4,-.54],'ccb394',5,.64)
        band(g,r,a,b,[face-.14,face+.14],[.825,.825],'ddc7ab',5)
        for rim in [-.14,.14]:
            band(g,r,a,b,[face+rim,face+rim],[.566,.825],'baa082',5)
        at=np.linspace(a,b,18)
        g.beam(r.pos(at,face,-.15),r.pos(at,face,.733),.226,'b29674',.22,kind=5)
        g.solid(r.pos(np.linspace(a,b,81),face),.229,.84)
        for offset in [1.02,2.76]:
            wall=k*offset
            band(g,r,a,b,[wall-.238,wall-.238,wall+.238,wall+.238],
                 [-.33,-1.4,-1.4,-.33],'947f67',5)
        for station in [a,b]:
            g.box(r.pos(station,face,.66),[.45,.85,.41],'bf9c74',r.bearing(station),5)
            g.box(r.pos(station,face,1.14),[.248,.26,.123],'ffbf46',r.bearing(station),15)
    for s in (a+12,b-12):
        f=Frame(g,r.pos(s),r.bearing(s))
        f.box(0,-1.534,0,6.65,.53,.74,'95836c',5)
        for x in (-2.36,2.36):
            f.box(x,-4.76,0,.681,6.52,.73,'9d856c',5)
            g.solid(np.atleast_2d(f.p(x,-6.3,0)),.47,4.8)
    for station in [a,b]:
        g.box(r.pos(station,0,-2.67),[2*w+.42,4.62,1.43],'a98764',r.bearing(station),5)

def paving(g,p):
    area=p.area
    for r in area.roads:
        borders={0.,r.axis[-1]}
        if r.name=='old':borders.add(MAVERICK)
        for a,b,_ in r.spans:borders.update([a,b])
        # Cut the pavement, shoulder and shade at the same station.
        spans=sorted(borders)
        for a,b in zip(spans,spans[1:]):
            mid=(a+b)*.5
            t=np.searchsorted(r.axis,mid)
            level=.0 if getattr(r,'through',False) else .022
            material=r.kind[t]
            deck=r.structure[t]==1
            w=r.width[t]
            spacing=.58 if material==2 else .81 if r.loop or r.name in ('chisos','hot','sotol','santa','burro') else 1.63
            if r.name=='old':
                def half(sign,margin=0.):
                    return lambda s:sign*(np.interp(s,r.axis,r.width)+margin)
            else:
                def half(sign,margin=0.):return sign*(w+margin)
            if material==1 and r.through:
                paint=41 if r.name in ('chisos','ross','santa','boquillas') else 43
                color='736d69' if r.name=='santa' else '65636a' if r.name=='chisos' else '706d6d'
                tone=[*rgb(color),round(100*(w-3))/255]
            elif material==1:
                paint,tone=2,'7f7873'
            elif material==2:
                paint,tone=3,'c5a981' if r.name not in ('lostMine','window','tuff') else 'ad906d'
            else:
                paint,tone=3,'c79764'
            band(g,r,a,b,[half(-1),0.,half(1)],[level]*3,tone,paint,spacing,limit=2150)
            if deck:continue
            for k in [-1,1]:
                tone='9d8065' if material==1 else 'b08960'
                drop=-1.82 if material==2 else -.93
                band(g,r,a,b,[half(k),half(k,.38),half(k,.77),half(k,1.07)],
                     [level,-.043,-.263,drop],tone,6,spacing,limit=1050)
    tunnel(g,area.by['village'],*TUNNEL)
    bridge(g,area.by['santa'],p)

BRANCHES={'BOQU':['villageView','boquillasView'],'CHIS':['lostMine'],
          'ROSS':['sotol','burro'],'ELEN':['farm','landing','santaView','old']}

def race(g,trip):
    r,start,end,_=trip.race
    arch(g,r,start,False,trip.title)
    arch(g,r,end,True,trip.title)
    lane=cKDTree(r.p)
    omit=[]
    for key in BRANCHES[trip.code]:
        road=trip.areas[0].by[key]
        w=road.half-.23
        for a in np.arange(r.half+1.82,32.,.5):
            f=Frame(g,road.pos(a),road.bearing(a))
            gap,q=lane.query(f.p(np.linspace(-w,w,11),0,0)[:,[0,2]])
            if min(gap)>r.half+1.24:break
        else:raise ValueError('tight junction '+key)
        sign=np.sign(f.ex[[0,2]]@r.forward[q[5]])
        on_course(f,f'close-{w}-{sign}',320,closure,w,sign)
        omit.append(r.axis[q[5]])
    def ok(s):
        return not any(abs(s-other)<15 for other in omit)
    for s in np.arange(start+105,end-50,271.):
        j=np.searchsorted(r.axis,s)
        if np.any(r.structure[j-36:j+36]) or not ok(s):continue
        f=Frame(g,r.pos(s),r.bearing(s))
        on_course(f,'flags-'+r.name,322,pennants,r.half+.68)
    yaw=np.unwrap(np.arctan2(r.forward[:,0],-r.forward[:,1]))
    previous=-100.
    for s in np.arange(start+24,end-19,8.):
        j=np.searchsorted(r.axis,s)
        if r.structure[j] or not ok(s):continue
        delta=yaw[j+27]-yaw[j-27]
        if abs(delta)<.185 or (abs(delta)<.69 and s-previous<22):continue
        previous=s
        turn=np.sign(delta)
        f=Frame(g,r.pos(s,-turn*(r.half+.61)),r.bearing(s)-.24*turn)
        on_course(f,f'arrow-{turn}',280,turn_board,turn)

PLATES=[
 ('boquillas',116,1,'BOQUILLAS CANYON','TRAILHEAD  3.5 MI'),
 ('boquillas',3828,1,'VILLAGE VIEW','OVERLOOK'),
 ('boquillas',4310,1,'RIVER OVERLOOK','RIGHT TURN'),
 ('boquillas',5772,1,'BOQUILLAS','CANYON TRAIL'),
 ('village',68,1,'RIO GRANDE VILLAGE','EAST ROAD'),
 ('village',10214,1,'DUGOUT WELLS','NATURE TRAIL'),
 ('village',27011,1,'HOT SPRINGS','GRAVEL ROAD'),
 ('village',29762,1,'TUNNEL','LIGHTS ON'),
 ('village',30086,-1,'TUNNEL','LIGHTS ON'),
 ('village',31018,1,'BOQUILLAS CANYON','RIO GRANDE VILLAGE'),
 ('west',61,1,'PANTHER JUNCTION','WEST ENTRANCE ROAD'),
 ('west',5018,1,'CHISOS BASIN','MOUNTAIN ROAD'),
 ('west',20323,1,'ROSS MAXWELL','SCENIC DRIVE'),
 ('chisos',98,1,'CHISOS MOUNTAINS','BASIN ROAD'),
 ('chisos',7548,1,'PANTHER PASS','SHARP TURNS'),
 ('chisos',8214,1,'LOST MINE','TRAILHEAD'),
 ('chisos',9812,1,'CHISOS BASIN','CAMPGROUND'),
 ('ross',127,1,'ROSS MAXWELL','SCENIC DRIVE'),
 ('ross',5271,1,'OAK SPRINGS','DIRT ROAD'),
 ('ross',13323,1,'SOTOL VISTA','OVERLOOK'),
 ('ross',18513,1,'BURRO MESA','POUROFF'),
 ('ross',24777,1,'MULE EARS','OVERLOOK'),
 ('ross',31897,1,'TUFF CANYON','TRAILHEAD'),
 ('ross',36096,1,'CASTOLON','HISTORIC AREA'),
 ('santa',81,1,'SANTA ELENA','CANYON ROAD'),
 ('santa',1012,1,'COTTONWOOD','CAMPGROUND'),
 ('santa',10352,1,'RIVER ACCESS','GRAVEL SPUR'),
 ('santa',12119,1,'CANYON OVERLOOK','TURNOUT'),
 ('santa',12402,1,'OLD MAVERICK','GRAVEL ROAD'),
 ('santa',13312,1,'SANTA ELENA','CANYON TRAIL'),
 ('old',20198,1,'MAVERICK JUNCTION','WEST ENTRANCE ROAD'),
 ('old',20342,-1,'OLD MAVERICK','GRAVEL ROAD'),
 ('old',33199,1,'CHISOS BASIN','SCENIC DRIVE')]

def signs(g,p):
    for key,s,side,title,note in PLATES:
        r=p.area.by[key]
        pos=r.pos(s,(np.interp(s,r.axis,r.width)+3.17)*side)
        f=Frame(g,pos,r.bearing(s)+(.0 if side>0 else np.pi)-.16*side)
        y=np.array([f.p(k,0,0) for k in (-1.31,1.31)])
        f.o[1]=float(p.field(y[:,0],y[:,2]).max())-.04
        park_sign(f,title,note)
    # White-tipped posts keep the outside of exposed bends visible in
    # ambient light. Keep the open side at each lookout free of rails.
    for key,lo,hi in [('chisos',6230,9510),('ross',13843,16460),('santa',11250,12351),('boquillas',2120,3100)]:
        r=p.area.by[key]
        s=np.arange(lo,hi,12.5)
        theta=np.unwrap(np.arctan2(r.forward[:,0],-r.forward[:,1]))
        delta=np.interp(s+14,r.axis,theta)-np.interp(s-14,r.axis,theta)
        sel=(abs(delta)>.124)&(abs(s-8245)>29)&(abs(s-12175)>16)
        side=-np.sign(delta[sel])*(r.half+.83)
        at=r.pos(s[sel],side)
        keep=p.area.gap(at[:,[0,2]])>.72
        base=at[keep];yaw=np.interp(s[sel][keep],r.axis,theta)
        g.box(base+[0,.14,0],[.14,1.75,.134],'825337',yaw,end=305)
        g.box(base+[0,.875,0],[.157,.206,.15],'f2d2a7',yaw,9,end=310)
        g.box(base+[0,.955,0],[.16,.057,.16],'ffb338',yaw,15,end=317)
