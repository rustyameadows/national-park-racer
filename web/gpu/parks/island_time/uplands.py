"""Honomū, the approach and planted clearings above the Hāmākua coast.

The street network is fitted to the county vectors. The high street has
an arcade on either side, followed by pitched metal roofs along the loop.
These are authored fronts, not a business directory or parcel survey.
"""
import numpy as np

from geometry import place,grid
from forest import tint
from places import Frame,pad,cabin,windows,gable,UP,PI
from signs import label,plaque

WALL=['ebd4a6','7db8aa','f3ede0','d79c71','c59ebd','b8bf79','dcddd6','82b9bc','d7d8c0']
ROOF=['55675a','a9422b','778589','667678','5a8486','7c4341','dabe8f','356561','5b5b55']
TRIM=['764933','30645b','2a5969','7e3226','77435a','4f6734','397888','28505a','64504a']


def storefront(f,w,d,n,words,high):
    wall,trim,roof=WALL[n],TRIM[n],ROOF[n]
    h=6.57 if high else 4.3
    g=f.g
    g.pads.append((f.o[0],f.o[2],w*.62+2))
    f.box(0,-1.16,0,w,2.89,d,'777064',5)
    f.box(0,h*.5,0,w,h-.21,d,wall)
    gable(f,w,d,h-.15,1.12,roof,wall,.232)
    # The porch reads as one shaded walk from the road. Its false front
    # has the shop colour carried down the casing, shutters and fascia.
    face=d*.5
    v=np.arange(-w*.5+.31,w*.5,.58)
    f.box(v,h*.45,face+.023,.057,h*.90,.049,wall,end=226)
    x=np.arange(-w*.5+.33,w*.5-.2,.59)
    z=np.arange(-d*.5+.32,d*.5-.1,.62)
    for sign in (-1,1):
        f.edge(x,-1,sign*(face-.21),.41,h+1)
        f.edge(sign*(w*.5-.16),-1,z,.41,h+1)
        f.box(sign*(w*.5-.135),h*.5,face+.056,.27,h,.21,trim)
        f.box(sign*(w*.5+.04),2.2,z,.089,4,.066,wall,end=182)
        windows(f,np.array([-1.,1.])*w*.253,1.68,-face,.184*w,1.34)
        side=Frame(g,f.p(sign*w*.5,0,0),f.yaw-sign*PI*.5)
        windows(side,np.array([-1.,1.])*d*.257,1.82,.08,1.64,1.44)
    # Shaded door behind a shallow awning and three steps.
    f.box(0,1.53,face+.076,1.52,2.6,.134,trim)
    f.box(0,1.52,face+.156,1.25,2.38,.083,'704123')
    f.box(0,1.91,face+.207,.98,1.21,.067,'41534c',11,end=274)
    f.box(.435,1.38,face+.291,.124,.124,.135,'edc36e',9,end=94)
    for s in (-1,1):
        a=.278*s*w
        f.box(a,1.755,face+.094,.355*w,2.061,.149,trim)
        f.box(a,1.79,face+.183,.355*w-.257,1.73,.071,'587779',11)
        f.box(a,1.77,face+.248,.087,1.78,.062,wall,end=175)
        f.box(a,2.257,face+.261,.35*w,.067,.055,wall,end=177)
        f.box(a,.784,face+.267,.36*w,.082,.411,wall,end=237)
    front=face+2.16
    f.box(0,-.711,face+1.04,w,2.,2.19,'9d8870',5)
    f.box(0,.28,face+1.04,w+.094,.124,2.22,'bdb49c',5)
    f.box(0,.024,front+.21,w+.036,.284,.43,'b6aba0',5,end=231)
    f.box(0,3.17,face+1.05,w+.33,.166,2.58,roof,20)
    u=np.array([-.46,-.145,.145,.46])*w
    f.box(u,1.613,front,.157,3.16,.171,trim)
    f.edge(u,-1,front,.177,4.2)
    f.box(u,.64,front,.233,.64,.25,wall,end=174)
    f.box(u,2.94,front,.278,.31,.286,wall,end=192)
    f.box(0,3.1,front+.097,w+.32,.238,.208,trim)
    if high:
        windows(f,np.linspace(-.34,.34,4)*w,4.76,face+.071,1.49,1.96)
        f.box(0,5.94,face+.082,w+.17,.24,.21,trim)
    f.box(0,h+.04,face,w+.11,1.52,.413,wall)
    f.box(0,h+.764,face,w+.22,.144,.66,trim)
    f.box(0,h-.586,face+.142,w+.15,.112,.27,trim)
    f.box(0,h+.045,face+.25,w*.863,.929,.128,trim)
    label(f,words,0,h+.07,face+.333,.47,w*.74,'fff1bf',end=173)


def settlement(g,p):
    # Keep the actual gates into the block. The high street runs across
    # the end of the approach, and the road from Kalani meets it twice.
    town,road,lane=[p.area.by[k] for k in ('town','approach','kalani')]
    def at(r,s,side,offset=0):
        x,y,z=r.pos(s,side)
        return pad(g,p,x,z,r.bearing(s)+np.sign(side)*PI/2+offset)

    # Distance along Old Māmalahoa and signed setback. A few roof colours
    # repeat, but each run of adjacent false fronts has a different rhythm.
    # The first roof group on the ocean side sits behind the T. The
    # arcade comes out to the street north of station 200. Across from
    # it the shallower, lower roofs generally sit behind a front strip.
    stores=[(136,-17,13,3,'MARKET'),(152,-15,13,1,'FRESH FRUIT'),
            (178,34,19,2,'HONOMŪ'),(207,12,13,4,'BOOKS'),(222,12,14,0,'BAKERY'),
            (242,12,12,7,'COFFEE'),(264,12,15,6,'FLOWERS'),(282,12,14,5,'GROCERY'),
            (208,-18,15,2,'FRESH BREAD'),(226,-19,17,0,'GENERAL STORE'),
            (245,-15,16,1,'ICE CREAM'),(281,-18,15,8,'POSTCARDS')]
    for s,side,w,c,text in stores:
        f=at(town,s,side)
        # A shopfront sits on the arcade grade. Using its hillside centre
        # can leave visitors several steps below the door on the lower side.
        f.o[1]=town.pos(s)[1]+.023 if abs(side)<15 else f.o[1]
        storefront(f,w,10.3,c,text,s in (178,207,264))
        if abs(side)>=15:
            apron=abs(side)-town.half-1.29
            q=f.p(np.array([[-1.39,1.39]]),0,np.linspace(7.28,apron,20)[:,None])
            q[:,:,1]=p.field(q[:,:,0],q[:,:,2])+.094
            q[:2,:,1]=f.o[1]+.031
            q[-2:,:,1]=town.pos(s)[1]+.102
            g.static(grid(q,'b4ab96',5),end=275)
        # Low concrete steps lead down to the sloping sidewalk.
        stair=Frame(g,f.p(0,0,7.31),f.yaw)
        stair.box(0,.091,.294,2.37,.23,.4,'c7b9a3',5,end=164)
        stair.box(0,.131,.48,2.38,.105,.12,'e3d6b9',5,end=156)
        for sign in [-1,1]:
            stair.post((sign*1.27,.11,.37),(sign*1.27,1,.37),.079,TRIM[c],end=126)
            stair.post((sign*1.27,1.17,-.36),(sign*1.27,1,.4),.097,TRIM[c],end=128)
    for station,side in [(105,-9.24),(305,12.1)]:
        x,y,z=town.pos(station,side)
        f=pad(g,p,x,z,town.bearing(station)+(0 if station<150 else PI))
        plaque(f,'HONOMŪ','HĀMĀKUA COAST',1.57,4.)
    # Broad metal roofs, sparse at the outer ends and tighter as the old
    # road approaches the block. No chimney stacks in this landscape.
    for key,s,side,c in [
        (town,43,-24,6),(town,49,21,3),(town,84,16,1),(town,311,-21,2),(town,333,21,8),
        (town,360,-17,6),(town,401,17,4),(town,240,36,7),(town,277,41,2),
        (town,244,-42,8),(town,281,-35,3),(town,321,-42,0),(town,351,19,2),
        (road,42,-23,1),(road,66,17,8),(road,83,-21,3),(road,135,-17,6),
        (road,140,17,0),(road,45,18,1),(road,18,29,8),(road,61,54,4),
        (road,45,-43,3),(road,112,-22,2),(road,132,-38,1),(road,213,21,2),(road,513,-33,6),(road,545,41,1),(road,845,27,2),
        (road,1530,-42,5),(road,1547,17,1),(road,2392,44,5),(road,2461,-22,8),
        (road,3820,24,2),(road,4009,36,3),
        (lane,34,18,2),(lane,52,-16,1),(lane,67,17,8),(lane,87,-16,5),
        (lane,96,21,7),(lane,153,17,3),(lane,211,15,6),(lane,232,-18,1),
        (lane,259,13,7),(lane,285,-14,5),(lane,61,-37,6),(lane,141,-19,3),
        (lane,203,-19,3),(lane,226,17,0),(lane,259,-19,0),(lane,285,17,3),
        (lane,123,31,8),(lane,182,16,6),(lane,279,-47,1)]:
        f=at(key,s,side,.02*(c-4))
        cabin(f,w=11.+c*.37,d=7.87,stories=1+(c==4),country=False,chimney=False,
              porch=1.73,roof=ROOF[c],wall=WALL[c])
    for side,start,end in [(1,121,151),(-1,274,294),(-1,107,121)]:
        # Reflectors leave two open breaks at the junction.
        posts=town.pos(np.arange(start,end,17),(town.half+1.25)*side)
        posts[:,1]=p.field(posts[:,0],posts[:,2])
        g.beam(posts-.65*UP,posts+.46*UP,.155,'55534b',kind=5,end=197)
        g.beam(posts+.375*UP,posts+.457*UP,.164,'f6e8ca',kind=16,end=171)
        g.solid(posts,.178,.51)


def hedges(g,p):
    """Open verges, fence breaks, rows of crops and small orchards."""
    r=p.area.by['approach']
    rng=np.random.default_rng(644)
    for start,end,side in [(238,480,-1),(416,491,1),(572,829,-1),(878,1037,1),
                            (1384,1493,-1),(1567,1719,1),(2066,2170,-1),(2188,2341,1),
                            (2439,2577,-1),(2764,3129,1),(3471,3616,-1),(3740,3811,-1),
                            (3838,3985,1),(4221,4290,-1),(4611,4830,-1)]:
        d=np.linspace(start,end,round((end-start)/3.7)+1)
        x,y,z=r.pos(d,side*(r.half+3.14)).T
        base=np.c_[x,p.field(x,z),z]
        g.beam(base-.39*UP,base+1.23*UP,.131,'887059',end=276)
        for h in [.71,1.072]:
            g.beam(base[1:]+h*UP,base[:-1]+h*UP,.087,'968067',end=246)
        q=np.linspace(start,end,round((end-start)/.74)+1)
        x,_,z=r.pos(q,side*(r.half+3.14)).T
        g.solid(np.c_[x,p.field(x,z),z],.169,1.17)
    for d,side,rows,width,angle in [(755,-1,7,33,.08),(1031,1,13,24,.2),(1282,-1,7,29,-.083),
            (1995,-1,9,41,-.095),(2264,1,20,20,.025),(3556,-1,9,27,.135),(3660,-1,6,19,-.07)]:
        frame=Frame(g,r.pos(d,side*22.),r.bearing(d)+angle)
        a,b=np.mgrid[:rows,:width]
        at=frame.p(side*a*4.51,0,(b-width*.5)*3.38).reshape(-1,3)
        at+=rng.normal(size=at.shape)*[.123,0,.12]
        x,_,z=at.T
        at[:,1]=p.field(x,z)
        scale=rng.uniform(1.74,2.8,len(x))
        g.group('hillside',place(at-.14*UP,np.c_[scale*1.265,scale,scale],
                  rng.uniform(.06,6.28,len(at)),tint(['506e26','5f8825','49812c','417441'],
                  rng.random(len(at)),rng.uniform(.84,1.07,len(at)))))


def install(g,p):
    settlement(g,p)
    hedges(g,p)
