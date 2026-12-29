"""Local trail architecture, small buildings and timber work.

UTM centres are established using the field sheets. Shape, trim and surfaces
are low-detail interpretations. See README for the references and exceptions.
"""
import numpy as np
from country import xy,unit,ARCH
from geometry import place,poses,sticks,rgb,grid,join,column,transform
from places import Frame,pad,cabin,bench,gable,windows,UP
from signs import label

def site(g,p,e,n,facing,radius,level=.06):
    x,z=xy(p.area.zone,[e,n])
    g.pads.append((x,z,radius))
    return pad(g,p,x,z,np.radians(facing),level)

def sill(f,w,d,h,wall):
    f.box(0,-1.31,0,w+.16,2.85,d+.15,'80725f',5)
    f.box(0,h*.5,0,w,h,d,wall)
    for sign in (-1,1):
        f.edge(np.arange(.28-w*.5,w*.5,.57),0,sign*(d*.5-.29),.36,h)
        f.edge(sign*(w*.5-.31),0,np.arange(.24-d*.5,d*.5,.58),.36,h)

def name_board(f,title,note='',w=3.4,h=1.45):
    x=np.array([-.375,.375])*w
    f.box(x,.28,0,.15,2*h-.42,.145,'694526',end=340)
    f.box(0,h-.02,0,w,.71,.133,'573725',end=344)
    f.box(0,h,.067,w-.082,.611,.051,'754933',end=278)
    f.box(0,h+.348,0,w+.09,.07,.19,'9d7648',end=254)
    label(f,title,0,h+(.095 if note else -.01),.102,.229,w-.31,'ffefc3')
    if note:label(f,note,0,h-.152,.102,.135,w-.27,'ffc768')
    f.edge(x,0,0,.121,h+.25)
    f.g.pads.append((f.o[0],f.o[2],w*.7))

def giant_forest(g,p):
    # Low green roof, shed dormer, dark timbers, panes in a long line.
    f=site(g,p,341366.7,4048050,135,19,.24)
    w,d,h=26.5,11.7,4.
    sill(f,w,d,h,'78452d')
    gable(f,w,d,h,2.83,'436d5b','693e2e',.94)
    x=np.arange(-12.95,13.,.272)
    for sign in (-1,1):
        f.box(x,2.02,sign*5.872,.036,3.95,.072,'4e3629',end=112)
        for y in [.47,1.61,3.09,3.87]:
            f.box(0,y,sign*5.933,w+.18,.128,.127,'54382b',end=343)
        f.box(np.linspace(-13,13,9),2,sign*6,.166,4.38,.191,'51362a',end=390)
    for x in np.arange(-11.4,6,3.17):
        windows(f,x,2.33,5.99,2.43,1.27)
    f.box(-2.9,5.77,2.5,7.65,1.67,.34,'815638')
    f.box(-2.9,6.5,1.54,8,.21,3.66,'355e51',20)
    for x in [-5.44,-2.9,-.36]:windows(f,x,5.96,2.74,2.17,.58)
    porch=Frame(g,f.p(8.33,0,4.9),f.yaw+np.pi*.5)
    gable(porch,6.85,7.25,4.12,2.26,'3d6850','593a2a',.48)
    f.box(8.33,1.39,5.985,2.6,2.74,.4,'372b26')
    for j in [-1,1]:
        windows(f,8.33+j*.62,1.83,6.226,.88,1.19)
        f.box(8.33+j*3.31,1.99,8.15,.275,4.56,.26,'594131')
        f.edge(8.33+j*3.31,0,8.15,.18,3.87)
        f.post((8.33+j*3.31,2.79,8.15),(8.33+j*2.25,4.03,8.15),.19,'925e35')
    f.box(8.33,3.58,8.19,6.93,.86,.191,'523527')
    label(f,'GIANT FOREST MUSEUM',8.33,3.57,8.313,.33,6.33,'ffe3a2')
    f.box(8.33,-.588,7.36,7,1.42,3.05,'9e9587',5)
    for i in range(4):
        f.box(8.33,-.021-.19*i,9.+i*.313,4.5,.254,.394,'c6b7a1',5)
    f.box(np.linspace(-8,2,5),4.04,6.39,.47,.33,.54,'e8ba65',15,end=219)
    for j in [-11.,-4.]:
        b=Frame(g,f.p(j,-.36,7.81),f.yaw)
        bench(b)

def granite_wall(f,z,x0,x1,h,seed,front=True):
    rng=np.random.default_rng(seed)
    y=.0
    while y<h-.01:
        hh=min(h-y,rng.uniform(.195,.347))
        x=x0
        while x<x1-.03:
            w=min(x1-x,rng.uniform(.35,.795))
            mid=x+w*.5
            over=front and (abs(mid)<.94 and y<2.59 or abs(abs(mid)-2.44)<.74 and .7<y<2.62)
            if not over:
                shade=rng.choice(['a99781','b9ad96','ad917c','b6a092','ac9f91','978777','c1b098'])
                f.box(mid,y+hh*.5,z,w-.009,hh-.009,rng.uniform(.13,.219),shade,5,end=162)
            x+=w
        y+=hh

def parsons(g,p):
    # The entrance faces south. The chimney is on the far gable.
    f=site(g,p,291793,4194964.6,-6.,12.9,.017)
    w,d=8.62,11.31
    sill(f,w,d,3.35,'776557')
    roof=Frame(g,f.o,f.yaw+np.pi*.5)
    gable(roof,d,w,3.39,1.37,'586258','947e67',1.23)
    for sign in [-1,1]:
        granite_wall(f,sign*d*.5,-4.31,4.31,3.39,41+sign,sign>0)
        side=Frame(g,f.p(sign*w*.5,0,0),f.yaw-sign*np.pi*.5)
        granite_wall(side,0,-d*.5,d*.5,3.36,54+sign,False)
        windows(f,sign*2.44,1.77,5.81,1.03,1.53)
        for x in [-3.11,0,3.11]:
            windows(Frame(g,f.o,side.yaw),x,1.88,w*.5+.166,1.41,1.36)
        f.box(sign*.853,.81,5.78,.265,1.72,.322,'c5b59b',5)
        f.post((sign*4.3,2.56,4.5),(sign*5.25,3.44,4.5),.225,'6d482f')
    f.box(0,.84,5.715,1.51,1.78,.189,'4d3932')
    t=np.linspace(0,np.pi,15)
    for u,v in zip(t,t[1:]):
        def at(angle):return [.897*np.cos(angle),1.64+.897*np.sin(angle),5.78]
        f.post(at(u),at(v),.35,'ccb99e',.36,kind=5)
        f.post((0,1.65,5.735),(.71*np.cos(u),1.65+.71*np.sin(u),5.735),.184,'4d3932',.181)
    f.box(0,-.127,6.1,2.3,.426,.85,'c5bba1',5)
    f.box(0,2.74,-5.88,2.06,5.82,1.52,'816d59',5)
    granite_wall(f,-6.658,-1.04,1.04,5.65,26,False)
    f.box(0,5.709,-5.88,2.29,.216,1.72,'978471',5)
    f.edge(0,0,-5.9,.85,5.8)

def springs(g,p):
    f=site(g,p,291878.,4195001.,180,7.)
    w,d=3.66,2.97
    # Short interlocking courses stop on each side of the north doorway.
    for i in range(11):
        c=['684028','835436','765032','815235','70492d'][i%5]
        y=i*.224-.08
        f.box(0,y,-d*.5,w+.54,.221,.27,c)
        f.box(np.array([-1,1])*w*.5,y+.097,0,.25,.231,d+.56,c)
        if i==10 or i<2:f.box(0,y,d*.5,w+.54,.22,.268,c)
        else:f.box(np.array([-1.154,1.154]),y,d*.5,1.8,.22,.268,c)
    for sign in [-1,1]:
        f.edge(sign*w*.5,0,np.linspace(-d*.5,d*.5,8),.246,2.51)
        f.edge(np.linspace(.61,1.7,4)*sign,0,d*.5,.25,2.41)
    f.edge(np.linspace(-1.61,1.61,8),0,-d*.5,.25,2.48)
    f.box(0,-.113,0,w,.31,d,'9a4e2a',5)
    # Open roof, exposed ends and an iron-stained mineral spring.
    a=np.arange(11)*.224-.08
    for sign in (-1,1):
        for x in (-w*.5,w*.5):
            f.box(x,a+.108,sign*(d*.5+.291),.175,.152,.034,'bc8850',end=64)
        f.box(sign*.57,1.21,d*.5+.135,.147,2.27,.163,'603720')
    for x,z,rad in [(.49,.29,.47),(-.61,-.44,.35),(-.43,.71,.21)]:
        pool=column([(-.19,.43),(-.061,1.),(-.033,.995),(-.026,.001)],17,42,ruffle=.09,seed=63)
        g.static(transform(pool,place(f.p(x,.146,z),[rad,1,rad],.4,'846734')),end=88)

def tioga(g,p):
    # Leave the full timed and free-driving lane open. The small toll
    # booth sits on the shoulder instead of the dashed centre line.
    f=site(g,p,301495.,4198315.,-90.,10.4)
    cabin(f,8.5,5.1,1,1.29,True,True,'4a5448','744727')
    booth=site(g,p,301503.,4198320.,-4.,5.8)
    sill(booth,2.26,3.23,2.76,'854d2b')
    gable(booth,2.26,3.23,2.76,1.27,'50574a','854d2b',.52)
    for sign in [-1,1]:
        windows(booth,0,1.91,sign*1.68,1.79,.973)
        windows(Frame(g,booth.o,booth.yaw+sign*np.pi*.5),0,1.85,1.22,2.46,1.04)
    name_board(site(g,p,301502.5,4198308.,-6,4.1),'TIOGA PASS','ELEVATION 9945 FT',3.28)

def cedar(g,p):
    f=site(g,p,351173,4072850,-110,25.,.94)
    cabin(f,38.7,12.3,2,1.82,False,True,'71503d','ac8054')
    name_board(Frame(g,f.p(1,-.98,10.96),f.yaw),'CEDAR GROVE','LODGE',4.)
    for x in [-10.1,-2.6,8.4]:
        q=f.p(x,0,12.77)
        bench(pad(g,p,q[0],q[2],f.yaw))

def trail_rail(g,p,r,lo,hi,side,stone=False):
    # Heights stay relative to the same surveyed walk as the foot camera.
    s=np.linspace(lo,hi,1+int(np.ceil((hi-lo)/(1.74 if stone else 2.13))))
    base=r.pos(s,side*(r.half+(.152 if stone else .29)))
    open_lane=p.area.gap(base[:,::2])>.062
    usable=open_lane[1:]&open_lane[:-1]
    width=.064 if stone else .145
    g.beam(base[open_lane]-[0,.66,0],base[open_lane]+[0,1.04,0],width,
           '6f756f' if stone else '846043',kind=8,end=218)
    g.solid(base[open_lane],width*.687,1.04)
    for y in [.51,1.028]:
        g.beam(base[1:][usable]+[0,y,0],base[:-1][usable]+[0,y,0],
               width,'848880' if stone else '956340',kind=8,end=293)
    if stone:
        g.beam(base[1:][usable]-[0,.21,0],base[:-1][usable]-[0,.21,0],.255,'96907f',.729,kind=5,end=272)

def summit(g,p):
    r=p.area.by['summit']
    rng=np.random.default_rng(263)
    for sign in [-1,1]:
        for a,b in [(11.,55.),(62.,99.),(120.,154.),(163.,209.),(210.,240.),(258.,281.),(286.,346.)]:
            trail_rail(g,p,r,a,b,sign,True)
    # Lay individual risers only on the climbs. Maintain a smooth walking
    # collision surface, including between the risers at the switchbacks.
    u=np.arange(2.,r.axis[-1]-.49,.453)
    q=r.pos(u)
    steep=np.abs(r.pos(u+.21)[:,1]-r.pos(u-.21)[:,1])>.065
    q=q[steep];u=u[steep]
    x=unit(r.pos(u,.58)-r.pos(u,-.58))
    z=np.cross(x,UP)
    g.group('box5',poses(q-[0,.088,0],x*1.96,UP*.373,z*.469,
                         rgb('b9ae92')*rng.uniform(.878,1.08,(len(u),1))),end=184)
    # Cover the exposed crown in pale, jointed granite. Suppress any
    # isolated fern on the high point.
    g.pads.append((-187.2,1895.1,27.))
    v=r.pos(np.arange(238.,347.,4.))
    g.pads.extend((x,z,7.) for x,y,z in v)
    for sign in (-1,1):
        u=np.sort(rng.uniform(240.,345.,22))
        q=r.pos(u,rng.uniform(2.76,5.58,len(u))*sign)
        at=q[:,::2]
        h=p.field(*at.T)
        q[:,1]=np.minimum(h-.314,q[:,1]-.91)
        use=p.area.gap(at)>1.61
        g.group('rock',place(q[use],rng.uniform([2.2,1.1,2.3],[3.7,2.4,4.1],(use.sum(),3)),
                          rng.uniform(-np.pi,np.pi,use.sum()),'b2a594'))
    r=p.area.by['bigTrees']
    for lo,hi in [(123.,180.),(387.,441.),(694.,789.)]:
        s=np.linspace(lo,hi,1+round((hi-lo)/.31))
        a=r.pos(s,r.half+.074);b=r.pos(s,-r.half-.074)
        for i,color in enumerate(['966946','a87b4c','9c704b']):
            keep=(np.arange(len(a))%3)==i
            g.beam(a[keep],b[keep],.298,color,.129,8,end=206)
        for sign in [-1,1]:
            t=r.pos(s,sign*(r.half+.075))
            g.beam(t[1:]+[0,.116,0],t[:-1]+[0,.116,0],.138,'84623e',.156,end=138)
            g.box(t[::8]-[0,.31,0],[.203,.76,.208],'64402c',end=197)

def tharp(g,p):
    # A 21 m downed stem, its opening enclosed by split timbers and
    # a shake roof. Siting follows the southeast end near the NPS walk.
    f=site(g,p,344040.,4047530.68,0.,9.6)
    a=f.p(-1.6,.927,1.23)
    b=f.p(7.8,1.498,-17.55)
    stem=column([(-.5,.001),(-.5,1.83),(-.402,1.79),(-.29,1.95),(.13,2.03),(.37,2.3),(.5,2.21),(.5,.002)],
                31,1,'ffffff',ruffle=.094,seed=581)
    g.static(transform(stem,sticks(a,b,1.,1.,'815136')),end=765)
    t=np.linspace(0,1,15)[:,None]
    q=a+(b-a)*t
    g.solid(q,1.764,2.1,-3.75)
    g.pads.extend((x,z,4.14) for x,y,z in q)
    f=Frame(g,a-[0,1.264,0],.07)
    sill(f,3.8,3.22,2.26,'674831')
    roof=Frame(g,f.o,f.yaw+np.pi*.5)
    gable(roof,4.59,3.95,2.263,.94,'6e5641','764933',.263)
    x=np.linspace(-1.818,1.818,23)
    f.box(x,1.06,1.641,.051,2.37,.084,'49352a',end=114)
    f.box(-.11,1.039,1.691,1.05,2.01,.143,'30261d')
    f.box(-.16,1.051,1.77,.824,1.97,.078,'61452d')
    for y in [.254,1.8]:f.box(-.16,y,1.84,.796,.099,.065,'936438')
    f.post((-.55,.254,1.831),(.23,1.8,1.831),.115,'966641')
    windows(f,1.07,1.49,1.69,.68,.65)
    f.box(-1.68,1.85,-1.31,.78,4.48,.76,'826950',5)

def landmarks(g,p):
    # The name board is off the loop to keep both approaches passable.
    r=p.area.by['returnGiant']
    centre=xy('seq',[343309.1,4049899.39])
    at=r.pos(82.)
    across=(r.pos(82.,1.)-at)[::2]
    sign=np.sign(across@(centre-at[::2]))
    q=r.pos(82.,sign*2.91)
    f=pad(g,p,q[0],q[2],r.bearing(82.)+sign*np.pi*.5)
    name_board(f,'GENERAL SHERMAN','GIANT SEQUOIA',3.164,1.35)
    r=p.area.by['giants']
    q=r.pos(ARCH-4.43,5.7)
    name_board(pad(g,p,q[0],q[2],r.bearing(ARCH)-.26),'TUNNEL LOG','FELL IN 1937',2.27,1.19)

def ledge(g,p):
    # A low projecting slab rather than the trail terminating in open water.
    f=Frame(g,[4963.,-204.13,-210.2],-.295)
    rng=np.random.default_rng(69)
    for i,(x,y,z,w,d) in enumerate([(0.,-.047,1.8,9.11,9.),(4.,-.222,-1.73,5.34,5.21),
                                    (-3.9,-.42,1.36,3.6,5.9),(6.4,-.84,1.4,3.6,3.14)]):
        rock=column([(-3.,.29),(-2.91,.47),(-.474,.5),(-.17,.499),(-.038,.46),
                     (0.,.38),(.015,.01)],15,18,ruffle=.076,phase=.044,seed=i+496)
        g.static(transform(rock,place(f.p(x,y,z),[w,1.,d],f.yaw,'ab9d86')),end=847)
    # The last part of the walking ribbon crosses the river. Run the
    # granite back over it to a tapered bank, using those exact heights.
    r=p.area.by['muir']
    axis=r.axis[-1]-np.arange(0.,12.01,.75)
    u=np.linspace(-1.,1.,19)
    half=np.interp(axis,r.axis,r.width)
    wave=np.sin(axis*1.39)
    w=np.maximum(half+.37,np.linspace(4.21,2.95,len(axis))+.244*wave)
    x=u*w[:,None]
    pos=r.pos(axis[:,None]+np.zeros_like(x),x)
    dz=np.clip((np.abs(x)-half[:,None]-.12)/(w-half-.12)[:,None],0.,1.)
    stone=.073+.026*wave[:,None]+.017*np.sin(x*3.14)
    pos[:,:,1]+=stone-1.93*dz**3
    pos[-3:,:,1]-=np.array([.034,.157,.39])[:,None]
    tint=rgb('ad9a80')*(1.0-.44*dz**1.74)[:,:,None]
    g.static(grid(pos[::-1],tint[::-1],18),end=630)
    g.pads.append((4963.,-210.2,8.48))
    for sign in [-1,1]:
        x=4963.+sign*rng.uniform(6.2,24.,32)
        z=-215.+rng.uniform(-4.2,5.1,32)
        q=np.c_[x,z]
        keep=p.area.gap(q)>2.
        y=np.maximum(p.field(x,z),-205.83)
        a=np.c_[x,y-.287,z][keep]
        g.group('rock',place(a,rng.uniform(.68,2.5,(len(a),3)),rng.uniform(0,4,len(a)),'847565'))

def roaring(g,p):
    # Surveyed break at 1,500 m, lower pool at 1,487.2. Shape the granite
    # on both sides of the lip without bridging the descending water mesh.
    q=p.basin.reaches['roaring']
    q=q[(q[:,1]>1006)&(q[:,1]<1069)][::-1]
    assert np.all(np.diff(q[:,1])>0)
    # Two continuous shoulders of granite, polished beside the water and
    # broken along oblique joints above it. Fold the crest down behind
    # each face to avoid a paper edge from the free camera.
    for side in (-1,1):
        rng=np.random.default_rng(371+side)
        # Height above pool, half-clearance, front, setback at the crown.
        face=([[-4.,5.86,1031.,0.],[.31,5.38,1031.32,.03],[2.18,4.04,1032.52,.17],
               [4.71,3.68,1034.25,.34],[6.83,3.23,1034.82,.39],[8.65,3.56,1035.23,.45],
               [11.13,3.21,1037.17,.72],[14.51,2.75,1040.,1.16],[16.2,4.55,1045.,2.42],
               [17.2,5.98,1050.,2.5],[12.22,6.,1057.,1.17],[-6.,8.,1059.,0.]]
              if side<0 else
              [[-4.,4.76,1030.44,0.],[.53,4.14,1032.56,.13],[1.82,4.61,1034.81,.28],
               [5.13,3.8,1036.21,.19],[7.41,3.61,1037.31,.32],[9.87,2.97,1038.22,.56],
               [12.25,2.69,1038.87,.74],[13.3,3.42,1040.1,1.24],[14.33,3.65,1043.,1.86],
               [16.24,5.7,1048.,2.87],[11.7,6.74,1054.,1.27],[-6.,9.,1058.,0.]])
        layers=[]
        tint=[]
        for j,(rise,clear,z,bend) in enumerate(face):
            s=np.array([0.,.43,1.73,3.11,4.36,4.53,4.91,7.6,11.2,16.1,19.4])
            along=[14.,6.1,2.54,.38,0.,.17,-.43,-1.09,-2.88,-4.45,-4.95]
            # One shallow diagonal crack rather than stacked blocks.
            shear=np.sin(.34*rise+side)+np.sin(s*.446-.17*rise)*.75
            x=1523.51+side*(clear+s*(.776+.11*bend)+.626*shear)
            back=z+np.array(along)+.85*shear+.166*s*side
            y=-242.82+rise+s*(.316+.17*side)+.42*shear
            if j in (0,len(face)-1):y[:]=-252.
            # Close the shelf on the inside and bury the upstream edge.
            y[:2]-=[2.54,.64]
            layers.append(np.c_[x,y,back]+rng.normal(0.,.105,(len(s),3)))
            dry=np.clip(.28*rise,0.,1.)
            c=rgb('595354')+dry*(rgb('99918a')-rgb('595354'))
            tint.append(c*rng.uniform(.94,1.044,(len(s),1)))
        vertices=np.stack(layers)[:,::side]
        colors=np.stack(tint)[:,::side]
        g.static(grid(vertices,colors,18),end=2130)
    # Small polished rocks embedded at the near bank. Do not plant
    # vegetation in the slot itself.
    g.pads.extend([(1524.,1033.,24.),(1522.,1010.,9.)])
    for x,z in [(1513.,1017.),(1517.,1014.),(1537.,1019.),(1538.,1026.),(1536.,1015.)]:
        y=min(-242.66,p.field(x,z))
        g.group('rock',place([x,y-.42,z],[4.44,2.08,5.68],.39*(z%7),'89837b'))
    # Broken lip on the west side of the viewing pool. Leave the main
    # channel and the walking path open. The pale shelf in kg0 rises above
    # the wet rock while its lower end disappears into the pool.
    for i,(x,z,w,h,d) in enumerate([(1516.7,1019.35,5.76,2.98,6.28),
                                    (1519.35,1017.83,3.91,1.31,3.74),
                                    (1518.68,1023.57,3.4,.87,3.16),
                                    (1534.03,1016.02,5.6,1.15,2.94)]):
        rock=column([(-1.5,.12),(-1.24,.367),(-.27,.43),(.18,.497),
                     (.32,.434),(.71,.472),(.92,.245),(1.,.01)],
                     15,18,phase=.241,ruffle=.125,seed=859+i)
        g.static(transform(rock,place([x,-242.94,z],[w,h,d],.88+i*.61,'95877c')),end=341)
    # Each little spray follows a ballistic arc at the foot of the chute.
    # Phase and travel time are shared by the shader's colour/depth passes.
    # Wind carries a fine mist over the pool. Vary the aspect, rotation
    # and tint of the little volumes. From a side angle a flat sprite
    # would turn edge on to the lens.
    n=1382
    sides=7
    count=sides*2+2
    splash=np.zeros((n,count,13),'f')
    theta=rng.uniform(0,2*np.pi,n)
    radius=rng.uniform(.13,4.16,n)
    x=1524.53+radius*np.cos(theta)
    z=1036.68+radius*np.sin(theta)
    w=rng.uniform(.008,.039,(n,1))*(1.-.096*radius[:,None])
    diameter=w*rng.uniform(1.,2.26,(n,1))
    phi=np.tile(np.arange(sides)*2*np.pi/sides,2)+np.repeat([0.,.36],sides)
    phi=np.r_[0.,phi,0.][None,:]+theta[:,None]
    row=np.r_[-1.,np.repeat([-.48,.32],sides),1.][None,:]
    r=np.sqrt(1.-row*row)
    sx,sz=np.sin(phi)*r,np.cos(phi)*r
    local=unit(np.stack([sx,np.broadcast_to(row,sx.shape)*w/diameter,sz],axis=-1))
    tilt=rng.uniform(-.74,.74,(n,1))
    splash[:,:,0]=x[:,None]+w*sx+row*tilt*diameter
    splash[:,:,1]=-242.86+diameter*row
    splash[:,:,2]=z[:,None]+w*sz
    splash[:,:,3:6]=local
    splash[:,:,6:9]=np.array([.886,.922,1.])*rng.uniform(.76,.997,(n,1,1))
    splash[:,:,9]=1.
    splash[:,:,10]=rng.random((n,1))
    splash[:,:,11]=rng.uniform(.29,1.056,(n,1))*(1.-radius[:,None]*.061)
    splash[:,:,12]=54
    tri=[]
    for j in range(sides):
        a,b=j+1,(j+1)%sides+1
        c,d=a+sides,b+sides
        tri.extend([0,b,a,a,b,c,c,b,d,c,d,count-1])
    faces=count*np.arange(n,dtype='u4')[:,None]+np.array(tri,'u4')
    g.static((splash.reshape(-1,13),faces.ravel()),end=111)

def install(g,p):
    if p.area.zone=='seq':
        giant_forest(g,p)
        summit(g,p)
        tharp(g,p)
        landmarks(g,p)
    elif p.area.zone=='kin':
        cedar(g,p)
        ledge(g,p)
        roaring(g,p)
    else:
        parsons(g,p)
        springs(g,p)
        tioga(g,p)
