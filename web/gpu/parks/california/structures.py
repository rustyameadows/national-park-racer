"""Bridge geometry. Abutments are fixed to the surveyed banked ribbons.

The NBI gives lengths and span types, not plans. Infer the bays and the
springings from the two canyon sections and the reference photographs.
"""
import numpy as np
from country import DECK_WIDTH
from geometry import grid

SAND='cfbfa8'
LIGHT='e3d7c0'
SHADOW='967f6b'


def reach(g,r,stations,x,y,w,h,color,*,end=0,kind=5):
    # A run of beams. Cover seams on the outside of a curved deck.
    v=r.pos(stations,x,y)
    pad=.004*(v[1:]-v[:-1])
    g.beam(v[:-1]-pad,v[1:]+pad,w,color,h,kind,end=end)


def below(p,r,s,x):
    v=r.pos(s,x)
    return p.field(v[...,0],v[...,2])-v[...,1]


def base(g,r,l,u,w,d,color,kind):
    # Skew each section down the deck camber. Keep the wearing surface as
    # the only top face. Rail curbs cover the outside two centimetres.
    s=np.linspace(l,u,2+int((u-l)/2))
    profile=[(-w,-.015),(-w,-d),(w,-d),(w,-.015)]
    for a,b in zip(profile,profile[1:]):
        g.static(grid(np.stack([r.pos(s,*b),r.pos(s,*a)],axis=1),color,kind))
    for at in [l,u]:
        h=.5*d
        g.box(r.pos(at,0,-h-.095),(w*2,d,.24),color,r.bearing(at),kind)


def parapet(g,r,l,u,x,tag):
    arch=tag in ('bixby','rocky')
    wood=tag=='timber'
    kind=8 if wood else 5
    s=np.linspace(l,u,1+int(np.ceil((u-l)/2.8)))
    reach(g,r,s,x,.111,.32,.26,'916242' if wood else 'bbab96',kind=kind)
    reach(g,r,s,x,1.01,.33 if arch else .21,.168,
          'dba55a' if wood else LIGHT,kind=kind)
    if arch:
        reach(g,r,s,x,.855,.26,.15,'c4b79f',end=880)
        for a,b in zip(s,s[1:]):
            q=np.linspace(a,b,6)[1:-1]
            g.beam(r.pos(q,x,.2),r.pos(q,x,.83),.15,SAND,.123,5,end=570)
        # Projecting piers with flat caps.
        g.beam(r.pos(s,x,-.21),r.pos(s,x,1.12),.394,'cebea7',kind=5,end=1050)
        g.beam(r.pos(s,x,1.105),r.pos(s,x,1.17),.446,LIGHT,kind=5,end=550)
    elif wood:
        # red10: solid wood sides with a metal splice over the roadway.
        reach(g,r,s,x,.386,.356,1.51,'bb7644',kind=8)
        reach(g,r,s,x,1.165,.398,.077,'d49a63',kind=8)
        reach(g,r,s,x,-.375,.387,.084,'77462e',kind=8)
        mid=(l+u)*.5
        g.beam(r.pos(mid,x,-.381),r.pos(mid,x,1.21),.39,'9f9e98',.187,5,end=455)
        for h in (-.24,.052,.807,1.05):
            g.beam(r.pos(mid,x-.212,h),r.pos(mid,x+.212,h),.05,'504b49',kind=5,end=144)
    else:
        reach(g,r,s,x,.43,.25,.52,'b9b0a5')
        g.beam(r.pos(s,x,.49),r.pos(s,x,.978),.25,'afa694',kind=5,end=530)
    k=np.linspace(l,u,2+int((u-l)/.57))
    g.solid(r.pos(k,x),.32,1.29 if wood else 1.07)


def bent(g,p,r,s,width,dx,depth,cap,limit=0):
    for x in [-width,width]:
        foot=min(-1.44,below(p,r,s,x)-1.75)
        ang=r.bearing(s)
        g.box(r.pos(s,x,(foot+cap)*.5),(dx,cap-foot,depth),SAND,ang,5,end=limit)
        g.box(r.pos(s,x,cap-.69),(dx+.28,1.41,depth+.5),LIGHT,ang,5,end=limit)
        g.solid(r.pos(s,x,foot),dx*.54,cap-foot)
    g.beam(r.pos(s,-width-.3,cap),r.pos(s,width+.3,cap),depth+.33,'c2b79f',.78,5,end=limit)
    h=below(p,r,s,0)
    if h<-11:
        g.beam(r.pos(s,-width,h*.54),r.pos(s,width,h*.54),depth*.8,SHADOW,.68,5,end=limit)


def coast_arch(g,p,r,l,u,w,tag):
    big=tag=='bixby'
    radius,rise,mid=(50.3,36.6,l+126.) if big else (36.4,21.8,l+45.)
    side=w-.87
    # Two tapered ribs, open between. Use a vertical offset for the
    # intrados so its silhouette never steps at the springing.
    def rib(t):return -1.86-rise*t*t
    def thick(t):return (1.52+1.22*t*t) if big else (1.22+.92*t*t)
    tn=np.linspace(-1.,1.,101)
    for sign in (-1,1):
        x=sign*side
        q=mid+radius*tn
        A=.685 if big else .55
        profile=[(-A,0.),(A,0.),(A,1.),(-A,1.),(-A,0.)]
        rows=[r.pos(q,x+dx,rib(tn)-z*thick(tn)) for dx,z in profile]
        for j,(a,b) in enumerate(zip(rows,rows[1:])):
            g.static(grid(np.stack([b,a],axis=1),SHADOW if j==2 else LIGHT,5))
        reach(g,r,q,x,-1.08,.88,1.3,SAND)
    for i,t in enumerate(np.linspace(-1,1,13 if big else 11)[1:-1]):
        s=mid+radius*t
        start=rib(t)-.16
        if abs(t)>.11:
            for x in [-side,side]:
                g.box(r.pos(s,x,(start-.98)*.5),(.74,-.98-start,.81),SAND,r.bearing(s),5)
                g.box(r.pos(s,x,-1.72),(.95,1.4,1.49),LIGHT,r.bearing(s),5)
        if i%2==0:
            g.beam(r.pos(s,-side,start-.34),r.pos(s,side,start-.34),.98,'bfaf95',1.,5)
    for sign in (-1,1):
        a=mid+radius*sign
        h=below(p,r,a,0)
        bottom=min(h-3.65,rib(1)-4.)
        # Gate piers and recessed panels facing the sea and valley.
        s=a+sign*2.1
        yaw=r.bearing(s)
        g.box(r.pos(s,0,bottom*.5-1.55),(6.1,-bottom-1.,5.09),'b4a18b',yaw,5)
        g.box(r.pos(s,0,bottom+1.5),(9.22,4.03,6.82),SHADOW,yaw,5)
        g.box(r.pos(s,0,-1.28),(7.12,2.11,5.14),LIGHT,yaw,5)
        for turn in [-1,1]:
            st=s+turn*2.48
            for edge in [-1,1]:
                x=edge*(w-.23)
                low=r.pos(st+.25*turn,edge*(w+.96),bottom)
                high=r.pos(st,x,-.35)
                g.beam(low,high,1.42,'d8cbb6',1.48,5)
                g.box(r.pos(st,x,-.55),(1.32,.86,1.63),SAND,yaw,5)
                g.box(r.pos(st,edge*(w-.06),.572),(.68,1.35,1.18),'d9c9b0',yaw,5)
                g.box(r.pos(st,edge*(w-.06),1.295),(.77,.13,1.31),LIGHT,yaw,5)
                g.solid(r.pos(st,edge*(w-.06),bottom),.53,-bottom+1.35)
        # The seaward face of the main piers is solid, with formwork
        # courses visible between the two legs (sur16). Open bays resume
        # past these two heavy verticals on each approach.
        for edge in [-1,1]:
            x=edge*(w-.81)
            g.box(r.pos(s,x,.5*bottom-.83),(.44,-bottom-1.6,5.08),'c2b59f',yaw,5)
            for z in np.arange(-4,bottom+1,-3.73):
                g.box(r.pos(s,x+edge*.23,z),(.065,.127,5.17),'9a8977',yaw,5,end=1800)
        for z in np.arange(-6,bottom+1,-6):
            g.box(r.pos(s,0,z),(6.37,.25,5.14),'958572',yaw,5,end=1200)
        stop=l if sign<0 else u
        for station in np.linspace(s,stop,1+max(1,round(abs(stop-s)/10.8)))[1:]:
            bent(g,p,r,station,side,.84,.94,-1.41)


def sequit(g,p,r,l,u,w):
    """Seat both PCH approaches above the sunken lane and stream."""
    for end,sign in [(l,-1.),(u,1.)]:
        # Slightly recessed headwall across the whole approach. Keep
        # the underpass throat clear even at the inside of the curve.
        across=end+sign*.64
        yaw=r.bearing(across)
        g.box(r.pos(across,0,-3.417),(w*2+.38,6.61,.81),'ac9881',yaw,5)
        s=np.linspace(.05,9.93,9)
        for side in [-1.,1.]:
            x=(w+1.062)*side
            stations=end+sign*s
            z=r.pos(stations,x)
            feet=p.field(z[:,0],z[:,2])
            drop=np.minimum(feet-z[:,1]-1.4,-.54)
            toes=r.pos(stations,x,drop)
            head=r.pos(stations,x,-.072)
            # Splayed ties round off the edge where earth meets the
            # concrete. Return the wing into the bank before it ends.
            end_x=side*(w+.1)
            inside=r.pos(stations,end_x,-.042)
            bottom=r.pos(stations,end_x,drop)
            for a,b,tint in [(head,toes,'a99984'),(inside,head,'b7ab97')]:
                g.static(grid(np.stack([a,b],axis=1),tint,5))
            for j in [0,-1]:
                g.static(grid(np.array([[toes[j],head[j]],[bottom[j],inside[j]]]),'a6927e',5))
            g.solid(toes,.31,.13-drop,base=-.23)
            reach(g,r,stations,side*(w-.052),.093,.368,.286,'b5aa96')
            reach(g,r,stations,x,-.143,.144,.247,'bfb6a8')
            for j in (.812,2.84,4.87,6.9,8.93):
                k=end+sign*j
                g.beam(r.pos(k,side*(w+.027),-.14),r.pos(k,side*(w+.027),.874),
                       .184,'88705a',.204,8,end=466)
            for y in (.562,.712):
                reach(g,r,stations,side*(w-.08),y,.172,.147,'b3b3a7',end=849)
            k=np.linspace(end+sign*.52,end+sign*9.56,18)
            g.solid(r.pos(k,side*w),.134,.81)


def crossings(g,p):
    for tag,(r,l,u) in p.area.spans.items():
        w=DECK_WIDTH[tag]
        arch=tag in ('bixby','rocky')
        wood=tag=='timber'
        depth=.48 if wood else .64 if tag=='sequit' else .81
        base(g,r,l,u,w,depth,'73462b' if wood else 'bbad98',8 if wood else 5)
        for side in [-1,1]:
            parapet(g,r,l,u,side*(w-.06),tag)
        if arch:
            coast_arch(g,p,r,l,u,w,tag)
            continue
        if wood:
            s=np.arange(l+.13,u,.26)
            # A higher board texture over the walk ribbon.
            g.beam(r.pos(s,-w,.016),r.pos(s,w,.016),.251,'c19868',.105,8,end=320)
            for x in [-1.1,1.1]:
                reach(g,r,np.linspace(l,u,7),x,-.58,.338,.44,'573523',kind=8)
            continue
        s=np.linspace(l,u,2+int((u-l)/3))
        for x in np.arange(-w+.72,w-.38,1.32):
            reach(g,r,s,x,-depth-.06,.496,.02 if tag=='sequit' else .49,'97897b',end=900)
        # Keep the underpass open for the ocean-bound lane and its camera.
        if tag=='sequit':
            sequit(g,p,r,l,u,w)
            bents=[l+20,u-1]
        else:bents=np.linspace(l+1,u-1,max(2,1+round((u-l)/22.5)))
        for at in bents:
            bent(g,p,r,at,w*.68,.91,1.22,-depth-.19,1800)
