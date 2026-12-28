"""Pavement, road furniture and race-only direction boards."""
import sys
import numpy as np
from country import ROOT,GRAVEL,SCENERY,TRAILS
from roads import band
from geometry import rgb
from places import Frame
from signs import arch
sys.path.append(str(ROOT/'web/gpu/parks/island_time'))
from furniture import on_course,turn_board,closure,pennants,park_sign

TONE=dict(bald='666661',one='726d6b',snake='6f6966',pch='79716e',heeser='817d73',beach='8c8273')
PAINT=dict(bald=41,one=41,pch=40,snake=41)
LIFT=dict(ukiah=.017,albion=.017,william=.029,ford=.029,kasten=.032,
          calpella=.042,daylot=.035,beach=.016,groveLot=.03,castle=.028,hurricane=.026,sand=.023)

def paving(g,p):
    for r in p.area.roads+p.area.backdrop:
        key=r.name
        walk=r.material==2
        width=r.half
        lift=LIFT.get(key,0. if r.through else .046 if walk else .012)
        kind=PAINT.get(key,3 if walk or key in GRAVEL else 2)
        shade={'red':'9b6841','men':'c59c60','sur':'d0ab77','leo':'c18b50'}[p.area.zone]
        if key in ('north','south','river','tide','southEnd'):shade='e7bf83'
        elif key in ('station','keepers','link','switch'):shade='b7a48b'
        if kind>=40:
            half=width if key!='pch' else 4.85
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
        if key in ('heeser','village','beach','groveLot','camp','daylot'):
            for side in [-1,1]:
                x=side*(width-.2)
                band(g,r,0,span,[x-.044,x+.044],[lift+.013]*2,'e1d1af',16,step,limit=325)

def flag_finish(g,r,end):
    # Keep the lightstation skyline visible past the painted finish.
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
    if r.loop:
        end=r.axis[-1]
    elif t.code=='PSUR':flag_finish(g,r,end)
    else:arch(g,r,end,True,t.title)
    area=t.areas[0]
    omit=[]
    def block(key,s,sign=1):
        road=area.by[key]
        f=Frame(g,road.pos(s),road.bearing(s))
        on_course(f,road.name+'-barrier',223,closure,road.half,sign)
    if t.code=='MEND':
        block('spur',12,-1);block('village',12,1)
        block('village',area.by['village'].length-11,-1)
        for k in ['kasten','william','ford']:
            block(k,area.by[k].length-10,1)
        omit.extend([1665,2220])
    if t.code=='LEOC':
        block('pch',2156,-1);block('pch',2476,-1);block('camp',12,-1)
        block('daylot',11,1);block('daylot',area.by['daylot'].length-14,1)
        # The closure on PCH is above, never in the underpass itself.
        for key,station,side in [('snake',area.by['snake'].length,-1),('pch',2455.93,-1)]:
            road=area.by[key]
            for back in [20,49,83]:
                f=Frame(g,road.pos(station-back,road.half+.91),road.bearing(station-back)+.13)
                on_course(f,'beach-turn-left',291,turn_board,side)
        omit.extend([sections[7][0],sections[8][0],sections[8][0]+410])
    def clear(s):
        if any(abs(s-v)<32 for v in omit):return False
        if t.code=='LEOC' and 6750<s<7580:return False
        return not any(a-16<s<b+18 for a,b,_ in r.spans)
    # Density is lower on the long open coast. Keep the arch views clear.
    for s in np.arange(start+98,end-72,310. if t.code=='PSUR' else 249.):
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
 ('bald',147,1,'REDWOOD','NATIONAL PARK'),
 ('bald',551,1,'REDWOOD CREEK','TURN RIGHT'),
 ('bald',4063,1,'LADY BIRD JOHNSON','GROVE'),
 ('bald',6790,-1,'BALD HILLS','GROVE AHEAD'),
 ('creek',544,1,'REDWOOD CREEK','TRAILHEAD'),
 ('heeser',220,1,'MENDOCINO HEADLANDS','STATE PARK'),
 ('heeser',1286,-1,'HEESER DRIVE','BLUFF TRAIL'),
 ('heeser',2152,1,'LANSING STREET','MENDOCINO'),
 ('village',329,1,'MAIN STREET','MENDOCINO'),
 ('one',2765,1,'BIG SUR','COAST HIGHWAY'),
 ('one',3128,1,'ROCKY CREEK','BRIDGE'),
 ('one',4028,1,'BIXBY CREEK','BRIDGE'),
 ('one',5664,1,'HURRICANE POINT','TURNOUT'),
 ('one',9520,1,'LITTLE SUR','RIVER'),
 ('one',12702,1,'POINT SUR','STATE HISTORIC PARK'),
 ('one',13292,-1,'POINT SUR','GUIDED TOURS'),
 ('snake',4228,1,'MULHOLLAND HIGHWAY','SEQUIT CANYON'),
 ('snake',10856,1,'PACIFIC COAST','HIGHWAY'),
 ('pch',2297,1,'LEO CARRILLO','STATE PARK'),
 ('beach',124,1,'NORTH BEACH','BEAR LEFT'),
 ('beach',592,1,'SEQUIT POINT','NORTH BEACH'),
 ('camp',166,1,'CAMPGROUND','SYCAMORE LOOP')]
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
        if r.name not in ('one','snake','bald'):continue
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
