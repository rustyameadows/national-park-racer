"""Pavement, road furniture and race-only direction boards."""
import sys
import numpy as np
from country import ROOT,GRAVEL,RIDES,ARCH
from roads import band
from geometry import rgb
from places import Frame
from signs import arch
sys.path.append(str(ROOT/'web/gpu/parks/island_time'))
from furniture import on_course,turn_board,closure,pennants,park_sign

TONE=dict(giants='716f69',ascent='75736b',bypass='857b71',moro='817b74',turn='817b74',
          canyon='7a7a73',lodge='858476',north='837c74',tioga='7c7d78',lake='82807a')
PAINT=dict(giants=41,ascent=41,canyon=41,north=40,lodge=40,tioga=41,lake=41)
LIFT=dict(museumLoop=.031,stone=.026,ascent=.011,turn=.027,north=.011,lodge=.022,
          sentinel=.033,river=.035,swaleLoop=.034,lake=.007,lodgeRoad=.014,campLoop=.031)

def paving(g,p):
    for r in p.area.roads:
        key=r.name
        walk=r.material==2
        width=r.half
        lift=LIFT.get(key,0. if r.through else .034 if walk else .012)
        kind=PAINT.get(key,3 if walk or key in GRAVEL else 2)
        shade=dict(seq='a57d52',kin='b39971',tio='b5a184')[p.area.zone]
        if key in ('summit','dome','gaylor','talus'):shade='baac95'
        if kind>=40:
            tone=[*rgb(TONE[key]),round(100*(width-3))/255]
        else:tone=shade if kind==3 else TONE.get(key,'888175')
        step=.56 if walk or r.loop else 1.2 if r.through else .84
        span=r.axis[-1]
        def edge(s):return np.interp(s,r.axis,r.width)
        # Lose the highway paint at the museum. Neither branch around
        # Tunnel Log has a centre stripe. A shoulder follows every taper.
        end=4375.85 if key=='giants' else span
        # Stop the path before the rough leading edge of the river slab.
        # The last metres are still a supported walking surface.
        if key=='muir':span=end=span-4.9
        band(g,r,0,end,[lambda s:-edge(s),0,edge],[lift]*3,tone,kind,step,
             uv=[-width,0,width],limit=4550 if kind>=40 else 2100)
        if end<span:
            band(g,r,end,span,[lambda s:-edge(s),0,edge],[lift]*3,'827970',2,step,limit=2600)
        for side in (-1,1):
            w=.42 if walk else 1.02
            margin=[(lambda s,d=d:side*(edge(s)+d)) for d in [0,.36*w,.77*w,w]]
            a=0
            for l,u,tag in sorted(r.spans)+[(span,span,'end')]:
                band(g,r,a,l,margin,[lift,lift-.06,-.42,-1.32],shade,6,step,limit=1520)
                a=u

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
    def turn_in(road,s,sign):
        for lead in [18.,39.,78.,129.]:
            x=s-lead
            d=np.interp(x,r.axis,r.width)+1.14
            f=Frame(g,r.pos(x,-d*sign),r.bearing(x)-.16*sign)
            on_course(f,'toward-'+road,365,turn_board,sign)
    if t.code=='SEQU':
        block('ascent',area.by['ascent'].length-20,-1)
        block('bypass',19);block('moro',19)
        omit.extend([875,1720,3900,4380,6296,6402,6860,6900,6935,6971,7010])
    elif t.code=='KICA':
        # The timing axis makes a westbound turn at Cedar Grove and
        # returns to the through road on the far side of the river.
        for key in ('stone','moraine','swale','sentinel','river'):block(key,15)
        west,cedar=area.junctions['lodge']
        low,_=area.junctions['north']
        block('canyon',west-25,-1);block('north',cedar+18,1)
        block('canyon',low+17,1)
        for road,station,sign in [('lodge',west,1),('north',cedar,-1),('canyon',low,1)]:
            point=area.by['north' if road=='north' else 'canyon'].pos(station)
            j=np.argmin(np.linalg.norm(r.p-point[[0,2]],axis=1))
            s=r.axis[j]
            omit.extend([s-76,s-35,s+9])
            turn_in(road,s,sign)
        for bridge,(key,l,u) in area.spans.items():
            point=key.pos((l+u)*.5)
            d=np.linalg.norm(r.p-point[[0,2]],axis=1)
            if d.min()<3.:
                s=r.axis[np.argmin(d)]
                omit.extend([s-26,s,s+26])
    else:
        for k in ['meadows','campRoad','lodgeRoad']:block(k,19)
        omit.extend([3816,5228,5328,5502,6180])
    def clear(s):
        if any(abs(s-v)<32 for v in omit):return False
        return not any(a-16<s<b+18 for a,b,_ in r.spans)
    # Clear the brow of the bridges and the approach to each junction.
    for s in np.arange(start+98,end-72,277. if t.code=='SEQU' else 328.):
        if not clear(s):continue
        f=Frame(g,r.pos(s),r.bearing(s))
        on_course(f,'pennants-'+r.name,340,pennants,np.interp(s,r.axis,r.width)+.8)
    yaw=np.unwrap(np.arctan2(r.forward[:,0],-r.forward[:,1]))
    prev=-300
    for s in np.arange(25 if r.loop else start+33,end-23,6.5):
        j=np.searchsorted(r.axis,s)
        delta=yaw[j+33]-yaw[j-33]
        if abs(delta)<.179 or s-prev<28 or not clear(s):continue
        turn=np.sign(delta)
        pos=r.pos(s,-turn*(r.width[j]+.97))
        if area.gap(pos[None,[0,2]])[0]<.68:continue
        prev=s
        f=Frame(g,pos,r.bearing(s)-.21*turn)
        on_course(f,f'bend-{turn}',265,turn_board,turn)

SIGNS=[
 ('giants',562,1,'GENERAL SHERMAN','TREE TRAIL'),
 ('giants',3586,1,'GIANT FOREST','MUSEUM'),
 ('giants',4540,1,'CRESCENT MEADOW','MORO ROCK'),
 ('giants',6020,1,'MORO ROCK','RIGHT TURN'),
 ('giants',6735,1,'TUNNEL LOG','8 FT CLEARANCE'),
 ('giants',7190,-1,'TUNNEL LOG','8 FT CLEARANCE'),
 ('giants',8246,1,'CRESCENT MEADOW','TRAIL'),
 ('ascent',7420,1,'AMPHITHEATER','POINT'),
 ('ascent',16135,1,'GIANT FOREST','MUSEUM'),
 ('canyon',10631,1,'ROADS END','MUIR ROCK'),
 ('canyon',10442,-1,'ZUMWALT MEADOW','TRAIL'),
 ('canyon',7871,-1,'ROARING RIVER','FALLS'),
 ('canyon',4217,-1,'MORAINE','CAMPGROUND'),
 ('canyon',3061,-1,'CEDAR GROVE','LODGE'),
 ('canyon',984,1,'SOUTH FORK','KINGS RIVER'),
 ('lodge',501,1,'NORTH SIDE','ROAD'),
 ('north',305,-1,'SCENIC BYWAY','JUNCTION'),
 ('tioga',1342,1,'TUOLUMNE','MEADOWS'),
 ('tioga',3517,1,'SODA SPRINGS','PARSONS LODGE'),
 ('tioga',4985,1,'TUOLUMNE','RIVER'),
 ('tioga',5837,1,'LEMBERT DOME','DOG LAKE'),
 ('tioga',12900,1,'DANA MEADOWS','TIOGA ROAD'),
 ('tioga',16218,1,'TIOGA PASS','YOSEMITE'),
 ('lake',377,1,'INYO','NATIONAL FOREST'),
 ('lake',1471,1,'TIOGA LAKE','CAMPGROUND')]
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
        if r.name not in RIDES:continue
        s=np.arange(18.,r.axis[-1]-16.,12.)
        yaw=np.unwrap(np.arctan2(r.forward[:,0],-r.forward[:,1]))
        change=np.interp(s+16,r.axis,yaw)-np.interp(s-16,r.axis,yaw)
        q=abs(change)>.118
        for a,b,_ in r.spans:q&=(s<a-5)|(s>b+5)
        if r.name=='giants':q&=(s<4325.)
        if not q.any():continue
        side=-np.sign(change[q])*(r.half+1.02)
        at=r.pos(s[q],side)
        keep=area.gap(at[:,[0,2]])>.87
        base=at[keep]
        theta=np.interp(s[q][keep],r.axis,yaw)
        g.box(base+[0,.14,0],[.133,1.68,.122],'715139',theta,end=305)
        g.box(base+[0,.85,0],[.146,.17,.133],'f9e7b4',theta,9,end=311)
        g.box(base+[0,.937,0],[.15,.064,.141],'ffae2c',theta,15,end=315)
