"""Mokuʻola. The game span imagines a rebuild of the historic footbridge.

The old steelwork, landing and palm edge are from the Hilo field study.
Keep the great grey span distinct from the red crossing at Waihonu Pond.
The shore structure is a landmark. It carries no route, goal or water entry.
"""
import numpy as np

from geometry import place
from places import Frame
from roads import band
from forest import tint


def crossing(g,r,p,a,b):
    """Slender bars above blue-grey beams. Shared mesh from both shores."""
    w=r.half
    band(g,r,a,b,[w,-w],[-.24,-.24],'5a615e',5,.68)
    for side in [-w,w]:
        # Closed steel edge girder, with a cap rail raised above the decking.
        girder=side*.866
        band(g,r,a,b,[girder-.145,girder-.145,girder+.145,girder+.145],
             [-.23,-.942,-.942,-.23],'748289',5,.91)
        band(g,r,a,b,[girder-.249,girder+.249],[-.939,-.939],'536166',5,.94)
        band(g,r,a,b,[side-.085,side-.085,side+.085,side+.085],
             [-.32,.116,.116,-.32],'acaea6',5,.73)
        # Set the very narrow uprights back to avoid flicker at the rail.
        for level,width in [(.153,.074),(.676,.043),(1.074,.076)]:
            band(g,r,a,b,[side-width,side-width,side+width,side+width],
                 [level-.046,level+.035,level+.035,level-.046],'ccd6d2',5,1.2,limit=438)
        s=np.linspace(a,b,47)
        g.beam(r.pos(s,side,-.17),r.pos(s,side,1.103),.102,'b3c6c7',kind=5,end=385)
        u=np.linspace(a,b,47*11+1)
        g.beam(r.pos(u,side,.14),r.pos(u,side,1.06),.036,'c4d1ce',kind=5,end=113)
        g.solid(r.pos(np.linspace(a,b,179),side),.241,1.13)
    for d in np.linspace(a+1.31,b-1.79,6):
        f=Frame(g,r.pos(d),r.bearing(d))
        f.box(0,-.942,0,3.82,.53,1.12,'7d7d73',5)
        for x in (-1.,1.):
            toe=f.p(x,0,0)
            floor=p.field(toe[:1],toe[2:])[0]
            depth=max(f.o[1]-.91,f.o[1]-floor-.77)
            f.box(x,-1.-depth/2,0,.87,depth,.88,'777874',5)
            f.box(x,-f.o[1]+.12,0,.927,.826,.948,'464a45',5)
        f.box(0,-f.o[1]-.04,0,3.,.767,.96,'4b524e',5)
    # Where the path turns sharply northwest the apron covers both blunt
    # ends. Maintain an open approach across the whole width from either side.
    f=Frame(g,r.pos(0),r.bearing(0))
    f.box(0,-.418,.23,7.79,.941,7.85,'b5afa4',5)
    f.box(0,-1.08,.23,7.52,.774,7.72,'777368',5)
    for x in [-2.77,-1.44,1.44,2.77]:
        f.box(x,.055,.23,.019,.008,7.84,'8c877c',5,end=58)
    for x,z,w,d in [(3.72,.23,.321,7.84),(0,3.97,7.81,.341)]:
        f.box(x,.14,z,w,.21,d,'9b9991',5)
    f.edge(3.73,0,np.arange(-3.44,3.84,.31),.195,.22)
    f.edge(np.arange(-3.66,3.71,.32),0,3.94,.191,.22)
    for sign in [-1,1]:
        q=f.p(sign*3.24,0,0)
        g.pads.append((q[0],q[2],4.69))
    # A low dark seawall, silver cap and the last narrow strip of grass.
    rng=np.random.default_rng(1191)
    for side in (-1.,1.):
        u=np.arange(4.08,5.71,.52)
        f.box(side*2.826,-.841,-4.85,1.78,2.,1.91,'56514b',5)
        f.box(side*2.826,.193,-4.85,1.816,.074,1.98,'98968a',5)
        f.edge(side*2.14,0,-u,.192,.26)
        v=rng.uniform([2.2,-1.47,-6.3],[5.61,-1.16,-3.96],(39,3))
        sz=rng.uniform(.34,1.38,len(v))
        g.group('rock',place(f.p(v[:,0]*side,v[:,1],v[:,2]),np.c_[sz,sz*.71,sz*1.12],
                     rng.random(len(v))*6.28,tint(['474548','5a5450','4b4c4d'],
                     rng.random(len(v)),rng.uniform(.78,1.16,len(v)))),end=358)


def shore(g,p):
    """Break up the exposed banks and reinstate tall shade among the palms.

    Look for the abutment and shelter groups in the 830825 height returns.
    The old photograph shows a pocket of sand below the lawn on the south.
    """
    rng=np.random.default_rng(1734)
    for x,z,height in [(273,-250,8.7),(207,-455,16.7),(218,-448,15.8),
                       (231,-458,11.1),(212,-468,11.6),(208,-421,20.4),
                       (201,-414,19.6),(197,-410,14.5),(174,-352,11.7),
                       (186,-346,13.1),(178,-326,12.4),(232,-366,10.8)]:
        at=np.array([x,p.field([x],[z])[0]-.091,z])
        h=height/17.21
        g.pads.append((x,z,3.25*h+1.7))
        g.group('treeShore',place(at,[h*.81,h,h*.81],rng.uniform(0,6.28),
                tint(['285338','356438','47722e'],rng.random(1),rng.uniform(.86,1.01,1))))
        g.solid(at,h*.412,4.53*h)
    # Retain the real bank above the approach. A low hedge and stone
    # courses rise with the old earthwork. Don't create a wall over water.
    for x,z,yaw,w in [(280.,-257.9,.53,5.6),(273.,-251.,.45,7.3),
                      (279.,-250.,.14,7.2),(273.,-246.,.86,5.62),
                      (226.,-342.,-.08,7.01),(204.,-331.,.57,5.71)]:
        frame=Frame(g,[x,0,z],yaw)
        u=np.linspace(-.5*w,.5*w,round(w/.59))
        pts=frame.p(u,0,rng.uniform(-.49,.57,len(u)))
        pts[:,1]=p.field(pts[:,0],pts[:,2])-.047
        size=rng.uniform(.55,.93,len(u))
        g.group('hedge',place(pts,np.c_[size,size,size*1.17],rng.random(len(u))*6.28,
                           tint(['465424','536328','597126','465f35'],rng.random(len(u)),
                                rng.uniform(.94,1.12,len(u)))),end=358)
    for side in (-1,1):
        f=Frame(g,[201+side*9.,0,-328.4],-.035*side)
        u=np.linspace(-5.2,5.2,45)
        pts=f.p(u,0,rng.uniform(-.92,.74,len(u)))
        pts[:,1]=p.field(pts[:,0],pts[:,2])-.156
        size=rng.uniform(.6,1.62,len(u))
        g.group('rock',place(pts,np.c_[size,size*.838,size*1.31],rng.random(len(u))*6.28,
                  tint(['57524f','575049','433d3e','5a514c'],rng.random(len(u)),
                       rng.uniform(.82,1.17,len(u)))),end=390)


def tower(g,p):
    """Stepped east-shore masonry at the end of the narrow rock spur."""
    f=Frame(g,[250.51,0,-455.47],-.102)
    rng=np.random.default_rng(2475)
    for x,z,w,d,top in [(0.,0.,3.82,5.93,3.56),(-.4,1.67,2.48,2.42,5.4)]:
        f.box(x,(top-1)/2,z,w,top+1,d,'585556',5)
        for s in (-1,1):
            f.edge(np.linspace(x-w/2,x+w/2,13),0,z+s*d*.5,.212,top)
            f.edge(x+s*w*.5,0,np.linspace(z-d/2,z+d/2,17),.212,top)
        f.box(x,top-.091,z,w+.29,.198,d+.29,'a49984',5)
        for j,h in enumerate(np.arange(.05 if top<4 else 3.62,top-.21,.267)):
            for side in (-1.,1.):
                for axis,span in enumerate([d,w]):
                    a=np.linspace(-span/2,span/2,round(span/.554)+j%2+1)
                    a[1:-1]+=rng.uniform(-.112,.112,len(a)-2)
                    for start,end in zip(a[:-1],a[1:]):
                        length=end-start-.016
                        shade=rng.choice(['534e4c','484346','5c5552','494647','484a48'])
                        mid=(start+end)*.5
                        face=rng.uniform(.057,.158)
                        if axis:f.box(x+mid,h,z+side*d*.5,length,.243,face,shade,5,end=128)
                        else:f.box(x+side*w*.5,h,z+mid,face,.247,length,shade,5,end=128)
    g.pads.append((250.47,-455.47,4.72))
    # The end of the spur lies below a metre on the reference terrain.
    # Keep the horizontal cap close to the sampled 1.4 m strip alongside.
    g.box([241.4,.288,-455.94],[14.6,2.234,1.64],'676664',.065,5,end=480)
    for side in (-1,1):
        x=np.arange(235.,248.88,.41)
        z=-455.94+.065*(x-241.4)+side*rng.uniform(.65,1.44,len(x))
        y=p.field(x,z)
        size=rng.uniform(.56,1.62,len(x))
        g.group('rock',place(np.c_[x,np.minimum(y+.13,.84),z],np.c_[size,size*.814,size],
                   rng.random(len(x))*6.28,'535254'),end=405)
