"""Roads, junctions, rim rails, race-only directions and a clear horizon at the finish."""
import sys
import numpy as np

from country import ROOT, RIM_FORK
from roads import band, railing
from geometry import rgb
from places import Frame
from signs import arch
sys.path.append(str(ROOT/'web/gpu/parks/island_time'))
from furniture import on_course, turn_board, closure, pennants, park_sign

def paving(g,p):
    for r in p.area.roads:
        w=r.half
        span=r.axis[-1]
        lift=0 if r.through else .028 if r.loop else .045 if r.material==2 else .014
        step=.55 if r.material==2 else .72 if r.loop else 1.13 if not r.through else 1.52
        if r.through:
            kind=43 if r.name=='drive' else 41
            tone=[*rgb({'drive':'6a6466','entrance':'71686a','loop':'6f6662'}[r.name]),round(100*(w-3))/255]
        elif r.material==1:kind,tone=2,'736b67'
        else:kind,tone=3,('b9a486' if p.area.zone!='loop' else '827261')
        band(g,r,0,span,[-w,0,w],[lift]*3,tone,kind,step,limit=2490)
        for side in [-1,1]:
            shade='806b57' if r.name!='bonito' else '665452'
            band(g,r,0,span,side*np.array([w,w+.37,w+.83,w+1.06]),
                 [lift,-.042,-.34,-1.43],shade,6,step,limit=1060)
    # Put the barrier on the outside of each walk. Keep the junction to
    # the parking loop clear and leave the open stops at the end.
    for name,side,lo,rest in [('rimWalk',1,36,8),('bonito',1,33,14),('pointWalk',-1,21,5),
                               ('moranWalk',-1,16,4),('lipanWalk',-1,13,5),('towerWalk',-1,287,13)]:
        if name in p.area.by:
            r=p.area.by[name]
            railing(g,r,lo,r.axis[-1]-rest,side*(r.half+.39),False)

def flag_finish(g,r,end):
    # A painted line and low side markers. An overhead arch here would
    # hide the Vishnu Temple skyline for most of the last 50 metres.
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
    if t.code=='GRCA':flag_finish(g,r,end)
    else:arch(g,r,end,True,t.title)
    omit=[]
    if t.code=='WUPA':
        road=t.areas[0].by['visitor']
        f=Frame(g,road.pos(11),road.bearing(11))
        on_course(f,'visitor-block',410,closure,road.half,1)
        omit.append(33781.96)
    if t.code=='GRCA':
        road=t.areas[0].by['drive']
        f=Frame(g,road.pos(RIM_FORK+11),road.bearing(RIM_FORK+11))
        on_course(f,'grandview-block',395,closure,road.half,-1)
        omit.extend([sections[5][0]+92.,end-103])
        for offset in [-22,-44,-69,-111]:
            s=RIM_FORK+offset
            f=Frame(g,road.pos(s,road.half+.7),road.bearing(s)-.12)
            on_course(f,'grandview-left',305,turn_board,-1)
    for s in np.arange(start+90,end-(144 if t.code=='GRCA' else 56),238.):
        if min([abs(s-o) for o in omit]+[100])<21:continue
        f=Frame(g,r.pos(s),r.bearing(s))
        on_course(f,'falls-'+r.name,340,pennants,r.half+.86)
    yaw=np.unwrap(np.arctan2(r.forward[:,0],-r.forward[:,1]))
    prev=-300
    for s in np.arange(start+30,end-42,7.):
        j=np.searchsorted(r.axis,s)
        delta=yaw[j+34]-yaw[j-34]
        if abs(delta)<.142 or s-prev<27 or any(abs(s-o)<23 for o in omit):continue
        prev=s
        turn=np.sign(delta)
        f=Frame(g,r.pos(s,-turn*(r.half+.85)),r.bearing(s)-.21*turn)
        on_course(f,f'bend-{turn}',265,turn_board,turn)

SIGNS=[
 ('entrance',64,1,'WALNUT CANYON','NATIONAL MONUMENT'),
 ('entrance',3106,1,'VISITOR CENTER','RIM TRAIL'),
 ('entrance',4654,1,'PARKING','WALK TO THE RIM'),
 ('loop',365,1,'SUNSET CRATER VOLCANO','NATIONAL MONUMENT'),
 ('loop',5521,1,'LAVA FLOW','TURN RIGHT'),
 ('loop',8686,1,'CINDER HILLS','OVERLOOK'),
 ('loop',13726,-1,'SUNSET CRATER','SCENIC DRIVE'),
 ('loop',22164,1,'WUPATKI','SCENIC DRIVE'),
 ('loop',31710,1,'WUPATKI','NATIONAL MONUMENT'),
 ('loop',33704,1,'VISITOR CENTER','PUBLIC ENTRANCE'),
 ('loop',40558,1,'DONEY MOUNTAIN','SCENIC ROAD'),
 ('loop',54570,-1,'WUPATKI','NATIONAL MONUMENT'),
 ('drive',118,1,'GRAND CANYON','DESERT VIEW DRIVE'),
 ('drive',6165,1,'DUCK ON A ROCK','PULLOUT'),
 ('drive',7221-89,1,'SOUTH RIM','GRAND CANYON'),
 ('drive',13829,1,'GRANDVIEW POINT','TURN LEFT'),
 ('grandview',643,1,'GRANDVIEW POINT','OVERLOOK'),
 ('drive',23409,1,'MORAN POINT','TURN LEFT'),
 ('drive',31167,1,'NAVAJO POINT','PULLOUT'),
 ('drive',31596,1,'LIPAN POINT','TURN LEFT'),
 ('drive',34180,1,'DESERT VIEW','VISITOR PARKING')]

def signs(g,p):
    area=p.area
    for key,s,side,title,note in SIGNS:
        if key not in area.by:continue
        r=area.by[key]
        pos=r.pos(s,(r.half+3.35)*side)
        f=Frame(g,pos,r.bearing(s)+(0 if side>0 else np.pi)-.13*side)
        y=np.array([f.p(k,0,0) for k in (-1.31,1.31)])
        f.o[1]=float(p.field(y[:,0],y[:,2]).max())-.043
        park_sign(f,title,note)
    # Reflector posts on the outside of the harder bends.
    for r in area.roads:
        if not r.through and r.name not in ('grandview','lipan'):continue
        s=np.arange(18.,r.axis[-1]-16.,12.)
        yaw=np.unwrap(np.arctan2(r.forward[:,0],-r.forward[:,1]))
        change=np.interp(s+16,r.axis,yaw)-np.interp(s-16,r.axis,yaw)
        q=abs(change)>.109
        if not q.any():continue
        side=-np.sign(change[q])*(r.half+1.02)
        at=r.pos(s[q],side)
        keep=area.gap(at[:,[0,2]])>.87
        base=at[keep]
        theta=np.interp(s[q][keep],r.axis,yaw)
        g.box(base+[0,.14,0],[.133,1.68,.122],'715139',theta,end=305)
        g.box(base+[0,.85,0],[.146,.17,.133],'f9e7b4',theta,9,end=311)
        g.box(base+[0,.937,0],[.15,.064,.141],'ffae2c',theta,15,end=315)
