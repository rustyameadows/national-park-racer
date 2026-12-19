"""Cholla Cactus Garden. A few illustrated growth habits for Cylindropuntia
bigelovii. Coarse and fine forms share one branching skeleton and fruit sites.
Distances are in metres. See sources.md for the location and photo references.
"""
import math
import random
from craft import Model,norm,X,Y,Z,rgb,face,tangent

# Main stem height, drift, and the old woody forks. A fork is described by
# its insertion height, bearing, lean, rise, number of living joints and width.
HABITS=[
    (1.58,-.138,[(.21,57,.28,.42,4,1),(.34,158,.34,.37,4,.89),(.29,286,.47,.68,7,1.13),
                   (.48,360,.29,.26,3,.91),(.61,127,.24,.32,4,.92),(.58,41,.13,.46,6,.89)]),
    (1.94,.104,[(.28,121,.17,.41,4,.81),(.31,282,.26,.46,7,1),(.44,188,.197,.31,3,.76),
                 (.49,65,.31,.47,4,.92),(.55,180,.14,.57,6,.8),(.32,45,.27,.21,0,.7)]),
    (1.04,.17,[(.08,71,.32,.29,5,1.16),(.13,203,.29,.25,4,1.09),(.16,320,.38,.35,6,1.17),
                (.26,130,.22,.32,7,.91),(.35,285,.21,.24,5,.99)]),
    (1.36,-.136,[(.13,34,.22,.32,3,.76),(.16,129,.18,.27,4,.97),(.24,258,.42,.53,8,1.16),
                  (.29,0,.32,.22,3,.77),(.35,56,.24,.47,6,.93),(.44,153,.15,.23,5,.78)]),
    (1.62,.24,[(.09,11,.31,.39,3,.8),(.21,178,.27,.44,0,.75),(.3,89,.29,.48,7,1.04),
                (.42,250,.36,.49,5,.94),(.54,176,.23,.25,4,.8),(.55,17,.35,.38,5,1.03)]),
    (1.19,-.065,[(.18,203,.16,.19,0,.94),(.29,23,.26,.16,3,.83),(.39,298,.26,.42,7,1.08),
                   (.58,129,.34,.41,5,.9)])
]
GOLD=['f6dc8e','ecca72','d9be6d','f8e6ad','f4d97e','ede39c']
NIGHT=['5d4329','473321','53452f','66462e']
HONEY=['a98949','a2995c','adb05f','869852','acb570','beaf63']
TWO_PI=2*math.pi

def cactus(index,lod):
    m=Model()
    r=random.Random(241+index*1157)
    s=random.Random(22432+index)
    u=r.uniform
    h,drift,forks=HABITS[index]
    twig=rgb(NIGHT[index%4])
    tips=[]
    base=X*drift*.37+Y*h*.25-Z*drift*.25
    half=X*drift*.83+Y*h*.53+Z*.047
    end=X*drift+Y*(h-.273)
    trunk=[-Y*.21,Y*.087+X*drift*.13,base,half,end]
    m.tube(trunk,[.074,.064,.059,.051,.037],twig,.12,[9,6,4][lod])
    for i,(f,b,span,rise,n,w) in enumerate(forks):
        height=h*f
        source=trunk[1]
        for v in trunk[2:]:
            if v[1]>=height or v is trunk[-1]:
                source=source+(v-source)*((height-source[1])/(v[1]-source[1]))
                break
            source=v
        a=math.radians(b)
        d=face(a)
        mid=source+Y*rise*.42+d*span*.85+face(a+1.57)*u(-.041,.046)
        j=source+Y*rise+d*span
        if lod==0:
            m.tube([source-Y*.041,mid,mid+(j-mid)*.38+d*.02,j],
                   [.044*w,.039*w,.041*w,.023*w],twig,.146,7,True)
            for k in (.17,.73):
                o=mid*(1.-k)+source*k
                p=o+face(a+s.uniform(-1.14,1.14))*.071-Y*.043
                m.tube([o,p],[.022,.014],twig*.79,.14,5,True)
        else:
            m.tube([source,mid,j],[.045*w,.039*w,.032*w],twig,.14,4 if lod==1 else 3)
        if n:tips.append((j,a,n,w))
        if lod==0:
            # Remnants of earlier seasons and broken spines on old arms.
            for a0 in range(9):
                t=s.uniform(.07,.81)
                root=source+(mid-source)*(t*2) if t<.5 else mid+(j-mid)*(t*2-1.)
                rad=face(a+a0*2.4)
                tip=root+rad*s.uniform(.046,.09)-Y*s.uniform(-.056,.09)
                m.tube([root,tip],[.019*s.uniform(.61,.94),.007],twig*s.uniform(.95,1.64),.169,4,True)
            if i%2==0:
                for j0 in range(5):
                    rad=face(a+j0*2.399)
                    o=rad*s.uniform(.11,.32)-Y*.022
                    up=o+rad*s.uniform(.007,.122)+Y*s.uniform(.084,.153)
                    m.tube([o,up,up+Y*.033],[.018,.045,.011],rgb(HONEY[index]),.57,6,True)
    tips.append((end,u(0,TWO_PI),6,1.14))
    for j,(origin,a,count,w) in enumerate(tips):
        longest=0
        for k in range(count):
            yaw=a+2.4*k+u(-.43,.41)
            shoot=face(yaw)
            tilt=u(.02,.48) if not k else u(.52,1.27)
            axis=norm(shoot*math.sin(tilt)+Y*math.cos(tilt))
            stem=origin+(Y*.051+face(a)*.018)*u(-.83,1.54)
            if k==0:stem=origin
            if k>4:stem=origin+Y*.096
            length=w*u(.182,.31)*(1.124 if k==0 else .937)
            rad=w*u(.044,.063)
            base=rgb(r.choice(HONEY))*u(.81,1.1)
            tipskin=rgb(r.choice(GOLD))
            longest=max(longest,length)
            if lod==2:continue
            hand,side=tangent(axis)
            if lod==1:
                m.tube([stem,stem+axis*length*.61,stem+axis*length],
                       [.027,rad*1.38,.035],base*.57+tipskin*.43,.605,4,True,(.46,1.03))
                continue
            # Bulged joints with spiral rows of areoles. The bright centre
            # needle, its two side spines and the joint catch separate light.
            n=8
            first=len(m.p)
            for row, (pos,width,sat) in enumerate([(-.041,.4,.81),(.214,.913,.97),(.555,1,1.),
                                                    (.814,.953,1.08),(.962,.583,1.13),(1.01,.01,1.21)]):
                for i in range(n):
                    ang=TWO_PI*i/n+row*.315
                    normal=math.cos(ang)*hand+math.sin(ang)*side
                    radius=width*rad*(1.+.063*math.cos(ang*4.))
                    t=stem+axis*(pos*length)+normal*radius
                    rise=[-.61,-.18,0,.23,.55,3.1][row]
                    col=sat*(base*.862+tipskin*.138)
                    m.point(t,norm(normal+axis*rise),col,.576,(i*.13,pos))
                    if row:
                        o=first+(row-1)*n
                        x=o+i;y=o+(i+1)%n
                        m.strip(x,y,y+n,x+n)
            for i in range(48):
                ang=2.39996*i
                v=math.cos(ang)*hand+math.sin(ang)*side
                cross=math.cos(ang)*side-math.sin(ang)*hand
                t=.15+.85*i/48
                leaf=stem+axis*t*length
                leaf+=v*rad*(.92 if t<.79 else .92-(t-.79)*1.97)
                tilt=.197+max(0.,t-.65)*3.42
                for q in (-1,0,1):
                    direction=norm(v+cross*q*.63+axis*(tilt+q*.28))
                    distance=s.uniform(.026,.048)*w
                    p=leaf+direction*distance
                    size=(.0037 if not q else .0026)*w
                    delta=(cross+axis*(q-.3))*size
                    tint=tipskin*(1.23 if q==0 else 1.073)
                    n0=norm(v+.39*axis+q*.17*cross)
                    idx=len(m.p)
                    m.point(leaf-delta,n0,tint*.83,.785,(0,0))
                    m.point(leaf+delta,n0,tint,.809,(1,0))
                    m.point(p,n0,tint*1.06,.858,(.5,1))
                    m.f.append([idx,idx+1,idx+2])
            if k==0 and j%4==1 and index%3==1:
                m.oval(stem+axis*(length-.026)+hand*.052,(.017,.032,.015),rgb('b9a33c'),.608,None,6,4)
        if lod==2:
            # One tilted crown at distance, including each outlying arm.
            u0=face(a)*.042
            width=.109*w+count*.007
            m.tube([origin-Y*.052,origin+Y*.13+u0,origin+Y*longest*.99],
                   [.032,width,.054],rgb('d4c379'),.64,5,True,(.463,1.064))
    return m.output()

def crossing(i):
    """One section of deck. +X along the bridge and +Z across."""
    from wawona import box
    m=Model()
    r=random.Random(8221+i*3)
    colors=['987760','a07f68','916c56','aa886f','98705f','b19780']
    edge=rgb('8d462b')
    for side in (-1,1):
        # Rails, steel beams, sleepers and the shadow under the joins.
        box(m,side*1.065*Z+Y*.041,(1.011,.112,.108),edge,.162)
        box(m,side*.815*Z-Y*.142,(1.01,.191,.105),rgb('79391e'),.159)
        box(m,side*.843*Z-Y*.39,(.096,.572,.117),rgb('6e6653'),.112)
        box(m,side*.814*Z-Y*.234,(1.01,.046,.152),rgb('663322'),.152)
    box(m,-Y*.223,(.087,.113,2.465),edge,.152)
    box(m,-Y*.059,(1.003,.014,2.102),rgb('4c3327'),.162)
    for j in range(10):
        at=X*(.1*j-.45)
        wood=rgb(r.choice(colors))*r.uniform(.923,1.071)
        box(m,at-Y*.026,(.096,.052,2.061),wood,.162)
        for side in (-1,1):
            p=at+Z*.83*side
            m.tube([p,p+Y*.003],[.013,.013],rgb('5e4838'),.192,6,True)
    return m.output()
