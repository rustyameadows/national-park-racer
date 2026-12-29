"""The seven vehicle crossings and three walking bridges in High Sierra.

Overall sizes, span counts and families are from the California NBI extract.
Position the longest span in the centre, divide the rest equally. Slab and
beam sections, parapets, footway widths and intermediate piers are game fits.
Use the 2024 aerial seats for trails instead of the highway inventory.
"""
import numpy as np
from geometry import grid
from roads import band
from country import BRIDGES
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



def girder(g,p,key,r,l,u):
    rec=BRIDGES[key]
    steel=rec['material']=='S-T'
    frame=rec['spanType']=='F-T'
    half=rec['pavement_m']/2
    w=rec['width_m']/2
    bearing=(l+u)*.5
    steps=np.linspace(l,u,2+int((u-l)/1.93))
    slab=.375 if steel else .49
    base(g,r,l,u,w,slab,'b4ab99',5)
    # Only the two walks get an extra slab. The middle of the crossing
    # is the regular road mesh with continuous banking and paint.
    railColour='615340' if key=='tuolumne' else '66634f'
    for d in (-1.,1.):
        x=d*(w-.19)
        reach(g,r,steps,d*(half+.09),.089,.21,.19,'dfd6bc')
        band(g,r,l,u,sorted([d*(half-.025),d*w]),[.128,.128],'c7bca5',5,1.4)
        reach(g,r,steps,x,.252,.354,.415,'b6a88e')
        reach(g,r,steps,x,.997,.224,.207,railColour,kind=8,end=1480)
        reach(g,r,steps,x,.665,.154,.114,'a79a80',kind=8,end=660)
        g.beam(r.pos(steps,x,.292),r.pos(steps,x,1.075),.148,railColour,.171,8,end=810)
        reach(g,r,steps,x,-.193,.344,.359,'cfc3a9')
        inner=d*(half+.195)
        # Collision lives on the curb, clearing the kart width even
        # where an outer rail lies beyond the support road.
        s=np.linspace(l,u,round((u-l)/.51)+1)
        g.solid(r.pos(s,inner,.08),.218,.948)
        for start,sign in ((l,-1),(u,1)):
            lead=start+sign*np.linspace(0.,4.8,5)
            shoulder=x+d*np.arange(5)*.26
            reach(g,r,lead,shoulder,.89,.176,.23,'cab99d',kind=8,end=740)
            g.beam(r.pos(lead,shoulder,-.48),r.pos(lead,shoulder,.94),.244,'897557',kind=8,end=537)
    for at in [l,u]:
        level=min(-1.67,below(p,r,at,0)-1.)
        g.box(r.pos(at,0,level*.5-.176),[w*2,-level-.14,1.17],'928979',r.bearing(at),5)
        for sign in [-1,1]:
            g.box(r.pos(at,sign*(w-.252),.406),[.563,1.45,1.18],'c6bda7',r.bearing(at),5)
    if frame:
        for sign in (-1,1):
            edge=1 if sign>0 else -1
            at=u if sign>0 else l
            for x in [-w+.33,w-.33]:
                g.beam(r.pos(at,x,-2.15),r.pos(at-edge*1.5,x,-.53),.648,'958d77',.537,5,end=740)
        return
    girth=.034*rec['longest_m'] if steel else .472
    bottom=-slab-girth
    for x in np.linspace(-w+.62,w-.62,5 if steel else 6):
        reach(g,r,steps,x,-slab-girth*.5,.092 if steel else .4,girth+.08,
              '665747' if steel else '918876',end=1507,kind=8 if steel else 5)
        if steel:
            reach(g,r,steps,x,bottom,.345,.112,'7b6956',kind=8,end=1061)
            for h in np.linspace(l,u,1+int(np.ceil((u-l)/4.23))):
                g.box(r.pos(h,x,bottom+girth*.5),[.32,girth,.069],'857760',r.bearing(h),8,end=318)
    if rec['count']==3:
        for station in bearing+np.array([-1,1])*rec['longest_m']*.5:
            theta=r.bearing(station)
            cap=bottom-.24
            for x in [-w*.516,w*.516]:
                floor=min(cap-.46,below(p,r,station,x)-1.62)
                g.box(r.pos(station,x,(floor+cap)*.5),[.98,cap-floor,1.12],'98917d',theta,5)
                g.solid(r.pos(station,x,floor),.681,cap-floor)
            g.box(r.pos(station,0,cap),[w*2-.58,.592,1.25],'b6ab95',theta,5)

def walkway(g,p,r,l,u):
    # Warm timber cap rail. Keep decking centred on the height used
    # by the walking solver. Abutments sit on the near and far banks.
    half=np.interp((l+u)/2,r.axis,r.width)
    w=half+.105
    theta=r.bearing((l+u)/2)
    base(g,r,l,u,w,.342,'574030',8)
    n=int((u-l)/.247)
    step=(u-l)/n
    s=np.linspace(l+.5*step,u-.5*step,n)
    rands=np.random.default_rng(32)
    cols=np.array([.672,.526,.373])*rands.uniform(.88,1.12,(n,1))
    g.box(r.pos(s,0,.023),[w*2,.126,step*.984],cols,theta,8,end=632)
    t=np.linspace(l,u,1+int(np.ceil((u-l)/2.15)))
    for side in [-1,1]:
        a=side*(half+.018)
        for height,width,color in [(1.167,.158,'b78859'),(.745,.124,'886141'),(.423,.107,'845639')]:
            reach(g,r,t,a,height,width,width,color,end=572,kind=8)
        g.beam(r.pos(t,a,-.425),r.pos(t,a,1.2),.14,'744c30',kind=8,end=704)
        reach(g,r,t,a,-.297,.245,.442,'66422f',end=900,kind=8)
        g.beam(r.pos(t[:-1],a,-.155),r.pos(t[1:],a,.747),.071,'915f37',kind=8,end=284)
        q=np.linspace(l,u,int((u-l)/.335)+1)
        g.solid(r.pos(q,a),.18,1.211)
    for s in (l,u):
        floor=min(-1.,below(p,r,s,0)-1.34)
        g.box(r.pos(s,0,floor*.5-.16),[2*w+.14,-floor-.134,.86],'9a8d78',theta,5)

def crossings(g,p):
    for key,(road,l,u) in p.area.spans.items():girder(g,p,key,road,l,u)
    for road,l,u in p.area.walks.values():walkway(g,p,road,l,u)
