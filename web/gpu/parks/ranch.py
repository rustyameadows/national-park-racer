"""Ryan Ranch, surveyed remains in place of the original house.

The return walls and uneven openings are seen in the 2017 point cloud.
Paul Martinez's photograph shows the plaster curving down to the warm
stone plinth, and the sun-bleached tree still sitting in front of it.
All dimensions are in metres, orientation -11 degrees on the game grid.
"""
from math import sin,cos,pi
import random
from craft import Model, X,Y,Z,O, norm, rgb
from wawona import box
from quarters import BOARD

PLASTER=.491
CAST=.517

CLAY=rgb('b89577')
BASE=rgb('af6846')
LIME=rgb('c6a98a')
WOOD=rgb('775a46')


def wall(m,center,w,d,bottom,top,seed,near,transverse=False):
    # Horizontal cuts through a battered wall. Use broad outer planes with
    # a softened border, particularly at the exposed tops and window heads.
    axis,outer=(Z,-X) if transverse else (X,Z)
    rows=[(0,.053),(.029,.04),(.1,.034),(.17,.013),(.33,.009),(.48,-.006),(.53,-.015),(.663,-.018),
          (.82,-.026),(.916,-.046),(.965,-.073),(.993,-.118),(1,-.155)]
    if not near:rows=[rows[i] for i in (0,2,8,10,12)]
    seg=68 if near else 20
    def curve(a): return (1. if a>=0 else -1.)*abs(a)**.38
    r=random.Random(seed*549)
    shift=r.uniform(-.04,.042)
    skew=r.uniform(-.094,.087)
    for i,(f,b) in enumerate(rows):
        y=bottom+(top-bottom)*f
        for j in range(seg):
            t=j*2*pi/seg
            u,v=curve(cos(t)),curve(sin(t))
            if abs(u)<.0001:u=0
            if abs(v)<.0001:v=0
            w1=u*(w*.5+b)
            d1=v*(d*.5+b*.56)
            u1=w1+skew*(f-.48)+.021*sin(v*2.73+f*8.4+seed)
            v1=d1+shift*f+.025*cos(w1*2.91+f*3.88-seed*2.55)+.008*sin(w1*13.7+f*21.2)
            h=y+f**3*((.055+.027*sin(3.16*v))*cos(w1*3.19+seed)+shift*u-.093*abs(u)**7)+.01*sin(t*5.78+seed*3.83)
            p=center+axis*u1+outer*v1+Y*h
            tint=CLAY*(.78+.22*min(1.,f*4.)+.02*sin(2.91*t+seed)+.032*(seed%3))
            tangent=norm(axis*(u**5)+outer*(v**5)+Y*(max(f-.911,0)*15.1))
            m.point(p,tangent,tint,PLASTER,(w1,f))
        a=len(m.p)-seg
        if i:
            for j in range(seg):
                u=a+j;v=a+(j+1)%seg
                m.strip(u-seg,u,v,v-seg)
    peak=len(m.p)
    m.point(center+Y*(top+.008),Y,LIME*.92,PLASTER,(0,1))
    for j in range(seg):
        m.f.append([peak,a+(j+1)%seg,a+j])


def plinth(m,c,w,h,facing,near):
    # Hand-set red stone underneath a capping course. Uneven beds remain
    # visible on the west and on either side of the former entrance.
    if facing:
        axis,outer=(X,Z) if facing>0 else (-X,-Z)
    else:axis,outer=Z,-X
    def dims(span,tall,depth):return (span,tall,depth) if facing else (depth,tall,span)
    box(m,c+Y*(h-.67),dims(w,1.34,.566),BASE*.699,CAST)
    box(m,c+Y*(h-.033),dims(w+.07,.084,.67),CLAY*.884,CAST)
    if not near:return
    r=random.Random(round(w*173))
    for j in range(5):
        u=0
        while u<w-.024:
            width=min(w-u,r.uniform(.16,.491) if j else r.uniform(.39,.655))
            if w-u-width<.126:width=w-u
            rise=r.uniform(.084,.139)
            thick=r.uniform(.105,.155)
            p=c+axis*(u+width*.5-w*.5)+Y*(h-.142-.131*j+r.uniform(-.018,.018))+outer*.273
            tone=BASE*(r.uniform(.73,1.39)+.036*(4-j))
            perimeter=[(-.51,-.22),(-.29+r.uniform(-.19,.09),-.54),(.336,-.565),(.514,-.289),
                       (.49,.239),(.28+r.uniform(-.18,.19),.581),(-.31,.57),(-.518,.31)]
            a=len(m.p)
            for k,(depth,scale) in enumerate([(-thick*.46,1.),(thick*.31,1.),(thick*.5,.842)]):
                for s,t in perimeter:
                    pos=p+axis*(s*width*scale)+Y*((t+s*.11)*rise*scale)+outer*(depth+r.uniform(-.008,.008))
                    m.point(pos,norm(outer*(.306+k*.55)+axis*(s*.46)+Y*t),tone*(.733+k*.154),CAST,(s,t))
                if k:
                    for i in range(8):
                        l=a+i+8*k;b=a+(i+1)%8+8*k
                        m.strip(l-8,b-8,b,l)
            a+=16
            for i in range(1,7):m.f.append([a,a+i,a+i+1])
            u+=width


def remains(near):
    m=Model()
    front=[(-6.03,-4.91,3.01),(-3.69,-.24,3.024),(1.41,4.16,3.005),(6.88,7.552,2.956)]
    back=[(-6.24,-3.826,3.093),(-1.687,.532,.89),(.835,4.665,3.044),(5.58,7.42,3.021)]
    for j,(z,rows) in enumerate([(2.49,front),(-1.876,back)]):
        for i,(a,b,h) in enumerate(rows):
            # Each end is eroded independently. The two large breaks along
            # the uphill face and the door at right remain open.
            p=X*((a+b)*.5)+Z*z
            plinth(m,p,b-a+.039,.574,1-2*j,near)
            wall(m,p,b-a,.706,.478,h,i+j*5+1,near)
    # The west window is much narrower than the one on the long side.
    # At local z=.75 the point cloud falls to the sill one metre up.
    for i,(u,z,d,y) in enumerate([(-6.095,.696,5.848,3.063),(7.244,.351,4.651,3.052)]):
        p=X*u+Z*z
        plinth(m,p,d,.579,0,near)
        if i==1:
            wall(m,p,d,.701,.479,y,22+i,near,True)
        else:
            for k,(a,b,high) in enumerate([(-2.228,.408,2.958),(.416,1.033,1.035),(1.028,3.62,3.059)]):
                wall(m,X*u+Z*((a+b)*.5),b-a,.707,.478,high,24+k,near,True)
    # Continuous sill under a swept window recess. Lower edge of the
    # rendered window is exposed brick and plaster, with open sky above.
    for u,z,w,h in [(.602,2.49,1.645,.887),(5.13,-1.876,1.073,.793)]:
        p=X*u+Z*z
        plinth(m,p,w,.532,1 if z>0 else -1,near)
        wall(m,p,w,.675,.427,h,39,near)
    return m.output()


def snag(near):
    m=Model()
    def stem(rows,color=WOOD):
        m.tube([x*X+y*Y+z*Z for x,y,z,r in rows],[r for x,y,z,r in rows],color,BOARD,10 if near else 5,True)
    stem([(0,-.39,0,.141),(.04,.17,-.016,.133),(.24,.763,.038,.124),(.396,1.151,.047,.115),
          (.54,1.783,.086,.102),(.823,2.28,.016,.077),(.866,2.61,-.043,.056),
          (1.103,3.011,.068,.041),(1.055,3.234,.076,.031),(1.37,3.374,.05,.015),
          (1.63,3.604,.183,.007)])
    stem([(.609,1.91,.06,.064),(.467,2.445,-.014,.046),(.483,2.627,-.077,.016),
          (.342,2.828,.085,.008)],WOOD*.92)
    stem([(.864,2.56,-.045,.043),(.742,2.904,-.121,.035),(.824,3.084,-.242,.022),
          (.672,3.165,-.271,.007)],WOOD*1.27)
    if near:
        stem([(1.12,3.266,.08,.019),(1.236,3.47,.018,.015),(1.183,3.565,.078,.006)],WOOD*1.42)
        stem([(1.067,3.22,.08,.019),(.983,3.447,.064,.007)],WOOD*1.42)
        for i in range(8):
            a=i*2.39
            stem([(.041,.16,0,.054),(.19*cos(a),.042,.19*sin(a),.046),
                  (.38*cos(a),-.021,.42*sin(a),.033),(.52*cos(a),-.07,.73*sin(a),.012)])
    return m.output()


def build(lib):
    for key,func in [('horseRanch',remains),('horseSnag',snag)]:
        lib.add(key,56,[func(near) for near in [True,False]])
