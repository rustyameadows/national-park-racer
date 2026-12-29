"""Pavement, road furniture and race-only direction boards."""
import sys
import numpy as np
from country import ROOT,GRAVEL,TRAILS
from roads import band
from geometry import rgb
from places import Frame
from signs import arch
sys.path.append(str(ROOT/'web/gpu/parks/island_time'))
from furniture import on_course,turn_board,closure,pennants,park_sign

TONE=dict(cascade='666965',strait='777978',beach='7c7568',landing='7e7e70',engle='767566',
          cook='817c6c',terry='868176',turnout='847e73',knobLot='837d73')
PAINT=dict(cascade=41,strait=41,engle=40,landing=40)
LIFT=dict(knobLot=.022,turnout=.034,beach=.021,northBeach=.031,west=.028,
          rosario=.022,bowman=.031,coupeville=.018,cook=.017,terry=.031,engle=.026)

def paving(g,p):
    for r in p.area.roads:
        key=r.name
        # The berm is a sand contact strip within the land surface.
        # Don't lay a bright, hard-edged boardwalk on the entire beach.
        if key=='shore':continue
        walk=r.material==2
        width=r.half
        lift=LIFT.get(key,0. if r.through else .046 if walk else .012)
        kind=PAINT.get(key,3 if walk or key in GRAVEL else 2)
        shade=dict(dia='907653',pas='94744e',pra='bc9a64')[p.area.zone]
        if key in ('shore','bluffSouth','tideline'):shade='c6b285'
        if kind>=40:
            half=width
            tone=[*rgb(TONE[key]),round(100*(half-3))/255]
        else:tone=shade if kind==3 else TONE.get(key,'79716a')
        step=.65 if walk or r.loop else 1.3 if r.through else .86
        span=r.axis[-1]
        def edge(s):return np.interp(s,r.axis,r.width)
        band(g,r,0,span,[lambda s:-edge(s),0,edge],[lift]*3,tone,kind,step,
             uv=[-width,0,width],limit=3800 if kind>=40 else 1700)
        # End the dirt skirts at each abutment. The deck and its wearing
        # surface are independent of both the valley floor and the cuts.
        for side in [-1,1]:
            w=.42 if walk else 1.02
            margin=[(lambda s,d=d:side*(edge(s)+d)) for d in [0,.36*w,.77*w,w]]
            a=0
            for l,u,tag in sorted(r.spans)+[(span,span,'end')]:
                band(g,r,a,l,margin,[lift,lift-.06,-.42,-1.32],shade,6,step,limit=1450)
                a=u
        if key in ('beach','camp','rosario','turnout','knobLot','terry'):
            for side in [-1,1]:
                x=side*(width-.2)
                band(g,r,0,span,[x-.044,x+.044],[lift+.013]*2,'e1d1af',16,step,limit=325)

def race(g,t):
    if not t.race:return
    r,start,end,sections=t.race
    arch(g,r,start,False,t.title)
    if r.loop:
        end=r.axis[-1]
    else:arch(g,r,end,True,t.title)
    area=t.areas[0]
    omit=[]
    def block(key,s,sign=1):
        road=area.by[key]
        f=Frame(g,road.pos(s),road.bearing(s))
        on_course(f,road.name+'-barrier',223,closure,road.half,sign)
    if t.code=='DIAB':
        block('launch',14);block('north',16);block('vista',15)
        omit.extend([5460,7931,5545])
    elif t.code=='DECP':
        block('rosario',18);block('northBeach',17)
        turn=area.junctions['beach'][0]
        block('strait',turn+15)
        main=area.by['strait']
        for ds in [17.,48.,85.,119.]:
            f=Frame(g,main.pos(turn-ds,-main.half-.985),main.bearing(turn-ds)-.15)
            on_course(f,'to-west-beach',385,turn_board,1)
        omit.extend([2845,turn-98,turn-47,turn,turn+60])
    else:
        for k in ['engle','cook','terry','coupeville']:block(k,14)
        omit.extend([2031,5483,6590])
    def clear(s):
        if any(abs(s-v)<32 for v in omit):return False
        if t.code=='DECP' and 3890<s<4450:return False
        return not any(a-16<s<b+18 for a,b,_ in r.spans)
    # Clear the brow of the bridges and the approach to each junction.
    for s in np.arange(start+98,end-72,285. if t.code=='DIAB' else 219.):
        if not clear(s):continue
        f=Frame(g,r.pos(s),r.bearing(s))
        on_course(f,'pennants-'+r.name,340,pennants,r.half+.8)
    yaw=np.unwrap(np.arctan2(r.forward[:,0],-r.forward[:,1]))
    prev=-300
    for s in np.arange(25 if r.loop else start+33,end-23,6.5):
        j=np.searchsorted(r.axis,s)
        delta=yaw[j+33]-yaw[j-33]
        if abs(delta)<.179 or s-prev<28 or not clear(s):continue
        turn=np.sign(delta)
        pos=r.pos(s,-turn*(r.half+.97))
        if area.gap(pos[None,[0,2]])[0]<.68:continue
        prev=s
        f=Frame(g,pos,r.bearing(s)-.21*turn)
        on_course(f,f'bend-{turn}',265,turn_board,turn)

SIGNS=[
 ('dam',139,1,'DIABLO DAM','SLOW'),
 ('cascade',1136,1,'NORTH CASCADES','HIGHWAY'),
 ('cascade',2890,1,'DIABLO LAKE','ROSS LAKE NRA'),
 ('cascade',5339,1,'COLONIAL CREEK','THUNDER KNOB'),
 ('cascade',5575,1,'THUNDER ARM','DIABLO LAKE'),
 ('cascade',7730,1,'DIABLO LAKE','OVERLOOK'),
 ('cascade',9720,1,'ROSS DAM','TRAILHEAD'),
 ('knobLot',69,1,'THUNDER KNOB','TRAIL'),
 ('strait',1280,1,'PASS LAKE','AHEAD'),
 ('strait',2703,1,'BOWMAN BAY','ROSARIO RD'),
 ('strait',3502,1,'DECEPTION PASS','STATE PARK'),
 ('strait',3800,1,'CANOE PASS','FIDALGO ISLAND'),
 ('strait',5130,1,'WEST BEACH','TURN RIGHT'),
 ('beach',555,1,'CRANBERRY LAKE','WEST BEACH'),
 ('landing',158,1,'EBEYS PRAIRIE','WHIDBEY ISLAND'),
 ('landing',1947,1,'HILL ROAD','RIGHT'),
 ('landing',2978,1,'EBEYS LANDING','BEACH'),
 ('landing',5366,1,'COOK ROAD','LEFT'),
 ('landing',6428,1,'COUPEVILLE','MAIN STREET'),
 ('engle',1026,1,'FORT CASEY','FERRY'),
 ('engle',2954,1,'PORT TOWNSEND','FERRY')]

def signs(g,p):
    area=p.area
    for key,s,side,title,note in SIGNS:
        if key not in area.by:continue
        r=area.by[key]
        pos=r.pos(s,(r.half+3.35)*side)
        if area.gap(pos[None,[0,2]])[0]<2.73:continue
        f=Frame(g,pos,r.bearing(s)+(0 if side>0 else np.pi)-.13*side)
        y=np.array([f.p(k,0,0) for k in (-1.31,1.31)])
        f.o[1]=float(p.field(y[:,0],y[:,2]).max())-.043
        park_sign(f,title,note)
    # Reflector posts on the outside of the harder bends.
    for r in area.roads:
        if r.name not in ('cascade','strait','beach','landing'):continue
        s=np.arange(18.,r.axis[-1]-16.,12.)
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
