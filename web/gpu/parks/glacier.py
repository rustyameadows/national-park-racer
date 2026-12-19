"""Glacier Point, Yosemite. See sources.md for survey and architectural records.

Building coordinates are east, up, south with a wood floor at 2203.54 m.
The 2019 laser scan constrains both eaves and the offset ridge. Wall openings,
stone joints, terrace radius and details are hand modelled from the NPS plates.
"""
import math
import random
from craft import Model, X, Y, Z, norm, cross, rgb
from wawona import box

ASHLAR = tuple(rgb(s) for s in ('a99a89','cdc2ab','bcad9d','aa9f90','d3c5ae','9d968b','cab79b'))
MORTAR = rgb('817969')
WOOD = rgb('633e2a')
TAR = rgb('442d25')
CAP = rgb('dbd1bd')
IRON = rgb('4a443c')


def stone(m,r,a,b,c,d,v,rock=None):
    """Dress the four corners by hand. Keep a dark joint on each return."""
    dye=r.choice(ASHLAR) if rock is None else rock
    v=norm(v)*r.uniform(.066,.11)
    e=norm(b-a)*r.uniform(.018,.048)
    h=norm(d-a)*r.uniform(.016,.04)
    corners=[a+e,b-e,b+h,c-h,c-e,d+e,d-h,a+h]
    face=[p+v*r.uniform(.855,1.044) for p in corners]
    center=sum(face)*.125
    for j,p in enumerate(face):
        q=face[(j+1)%8]
        k=corners[j]
        l=corners[(j+1)%8]
        m.quad([k,l,q,p],norm(cross(l-k,p-k)),dye*.76,.562)
        i=len(m.p)
        n=norm(cross(q-p,center-p))
        for point in [p,q,center]:
            m.point(point,n,dye,.573,(point[0]+point[2],point[1]))
        m.f.append([i,i+1,i+2])


def rubble(m,r,o,u,start,end,y0,y1,rows):
    normal=cross(u,Y)
    for j in range(rows):
        a=y0+(y1-y0)*j/rows
        b=y0+(y1-y0)*(j+1)/rows
        left=start
        while left<end-.01:
            right=min(end,left+r.uniform(.28,.712))
            if end-right<.178:
                right=end
            def p(x,y):
                return o+u*x+Y*y+normal*(max(0,2.22-y)*.042+r.uniform(-.012,.012))
            stone(m,r,p(left,a),p(right,a),p(right,b),p(left,b),normal)
            left=right


def arch(m,r,o,u,w,radius,spring,rise,top):
    n=cross(u,Y)
    d=.48
    for s in (-1,1):
        a,b=sorted((w*s,s*radius))
        q=o-n*d*.5+u*((a+b)*.5)
        dims=(b-a,top+.24,d) if u[0] else (d,top+.24,b-a)
        box(m,q+Y*(top-.24)*.5,dims,MORTAR,.564)
        rubble(m,r,o,u,a,b,-.24,top,10)
    # Elliptical segment with a pronounced central keystone.
    def v(j,offset):
        t=j/13*2-1
        return o+u*(t*(radius+offset*.11))+Y*(spring+rise*(1-t*t)+offset)
    for j in range(13):
        a,b=v(j,0),v(j+1,0)
        c,bottom=v(j+1,.283),v(j,.283)
        left,right=a+Y*(top-a[1]),b+Y*(top-b[1])
        m.quad([a,b,right,left],n,MORTAR,.58)
        m.quad([b-n*d,a-n*d,left-n*d,right-n*d],-n,ASHLAR[0],.56)
        m.quad([a-n*d,b-n*d,b,a],norm(cross(b-a,n)),ASHLAR[2],.58)
        if j==6:
            a,b,c,bottom=a-Y*.052,b-Y*.052,c+Y*.07,bottom+Y*.07
        stone(m,r,a,b,c,bottom,n,CAP if j==6 else None)
        if min(left[1]-bottom[1],right[1]-c[1])>.075:
            stone(m,r,bottom,c,right,left,n)


def hut():
    r=random.Random(1924)
    m=Model()
    # North and south gable ends. The little structure is set under the
    # high side of its roof. A very long overhang shades the western arch.
    center=X*.48
    box(m,center-Y*.274,(3.81,.496,3.51),MORTAR,.565)
    for j in range(17):
        box(m,center-Y*.03+X*(j-8)*.217,(.212,.064,3.43),WOOD*r.uniform(.83,1.15),.098)
    for s in (-1,1):
        arch(m,r,center+X*1.847*s,-Z*s,1.692,.983,1.658,.379,2.576)
    arch(m,r,center-Z*1.707,-X,1.81,1.055,1.652,.474,2.76)
    box(m,center+Z*1.467+Y*1.126,(3.672,3.243,.482),MORTAR,.572)
    rubble(m,r,center+Z*1.71,X,-1.857,1.857,-.45,2.744,12)
    for offset in (-.826,0,.826):
        box(m,center+X*offset+Y*1.187+Z*1.208,(.753,1.095,.057),WOOD,.121)
        box(m,center+X*offset+Y*1.187+Z*1.161,(.661,.981,.049),rgb('79593b'),.235)
    for s in (-1,1):
        gable=center+Z*s*1.615
        for j in range(7):
            half=min(1.935,(3.995-2.691-j*.194)/.486)
            p=gable+Y*(2.691+j*.194)
            m.tube([p-X*half,p+X*half],.118,WOOD*r.uniform(.81,1.094),.113,9,True)
    ridge=.531
    peak=4.277
    for u in (ridge-1.862,ridge,ridge+1.756):
        p=X*u+Y*(peak-abs(ridge-u)*.486-.303)
        m.tube([p-Z*2.214,p+Z*2.16],.158,TAR,.118,11,True)
    for s,span in [(-1,3.381),(1,2.349)]:
        q=X*ridge+Y*peak-Z*.08
        fall=X*s-Y*.486
        box(m,q+fall*span*.5-Y*.115,(span,.139,4.244),TAR,.099,-s*.486)
        for j in range(13):
            p=q+Z*((j-6)*.329)-Y*.221
            m.tube([p+fall*.04,p+fall*(span-.039)],.073,WOOD,.11,8,True)
        for side in (-1,1):
            p=q+Z*(side*2.109)-Y*.097
            m.beam(p,p+fall*span,.12,.179,WOOD,.121,guide=Z)
        box(m,q+fall*span-Y*.115,(.085,.201,4.347),TAR,.111)
        # Stepped cedar shake courses with staggered lengths.
        rows=round(span/.213)
        for i in range(rows):
            z=-2.115
            while z<2.097:
                end=min(2.116,z+r.uniform(.205,.384))
                reach=span/rows
                d=reach+r.uniform(.008,.043)
                p=q+fall*(reach*i+d*.5)+Z*((end+z)*.5)-Y*.027
                box(m,p,(d,.044,end-z-.007),rgb('815949')*r.uniform(.756,1.028),.121,-s*.38)
                z=end
    box(m,X*ridge+Y*(peak-.012)-Z*.075,(.167,.093,4.373),TAR,.124)
    # Flagstone terrace facing north.
    o=center-Z*1.629
    for j in range(16):
        def ray(k):
            a=math.pi*k/16
            return X*math.cos(a)-Z*math.sin(a)
        a,b=ray(j),ray(j+1)
        m.quad([o,o+a*2.31,o+b*2.31,o],Y,r.choice(ASHLAR),.557)
        m.quad([o+a*2.31,o+a*2.31-Y*2.34,o+b*2.31-Y*2.34,o+b*2.31],norm(a+b),MORTAR,.573)
        for k in range(4):
            y=Y*(k*.202+.082)
            m.beam(o+a*2.116+y,o+b*2.116+y,.197,.421,r.choice(ASHLAR),.575,guide=Y)
        m.beam(o+a*2.12+Y*.833,o+b*2.12+Y*.833,.105,.485,CAP,.589,guide=Y)
    return m.output()


def parapet(seed):
    m=Model()
    r=random.Random(seed)
    box(m,-Y*.912,(2.028,3.217,.426),MORTAR,.552)
    for side in (-1,1):
        rubble(m,r,Z*.194*side,X*side,-1.013,1.013,-1.029,.72,7)
    joint=r.uniform(-.42,.52)
    for a,b in ((-1.022,joint),(joint,1.022)):
        m.beam(X*a+Y*.767,X*b+Y*.767,.144,.735,CAP*r.uniform(.904,1.04),.558,guide=Y)
    box(m,Y*.879,(.192,.094,.194),IRON,.238)
    m.tube([Y*.842,Y*1.17],.068,IRON,.229,9,True)
    m.tube([-X*1.034+Y*1.139,X*1.034+Y*1.139],.067,IRON,.218,11,True)
    return m.output()


def vista():
    """Inset ridge silhouette on the sloping bronze interpretive plate."""
    m=Model()
    for i in (-1,1):
        p=X*i*.435
        m.beam(p-Y*.114,p+Y*1.026,.101,.113,IRON,.233,guide=X)
    o=Y*1.04
    v=norm(Y*.58-Z)
    n=cross(X,v)
    m.beam(o-X*.659,o+X*.659,.575,.061,IRON,.241,guide=v)
    center=o+n*.033
    m.plate(center,X*.621,v*.25,rgb('f9e2b6'),.704)
    ridge=[0,.01,.11,.063,.096,.04,.056,.084,.072,.213,.21,.185,.119,.082,.057,.027,.076,.083,.05,.069,.009]
    def trace(i,y):
        return center+X*(i*.058-.58)+v*(y-.05)+n*.002
    for j,y in enumerate(ridge[1:]):
        m.quad([trace(j,0),trace(j+1,0),trace(j+1,y),trace(j,ridge[j])],n,rgb('926442'),.709)
    for k in range(3):
        for j in range(3):
            m.plate(center+n*.002+X*((j-1)*.385)-v*(.109+.032*k),X*(.167 if k<2 else .099),v*.005,rgb('78553d'),.708)
    return m.output()


def build(lib):
    lib.add('pointHut',47,[hut()])
    lib.add('pointPlaque',47,[vista()])
    for i in range(3):
        lib.add('pointRail'+str(i),47,[parapet(356+i)])
