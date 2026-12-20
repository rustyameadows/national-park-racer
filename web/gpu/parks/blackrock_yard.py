"""Black Rock Horse Camp entrance, two gate ends and split rails.

The gate hangs open. The small board in the middle is too far away to
read in the gallery, so only the size, border and white strokes survive.
"""
from math import cos, sin, pi
from craft import Model, X, Y, Z, O, rgb, norm
from wawona import box
from quarters import BOARD, STEEL, TRIM, TIN, triangle
from campgrounds import screw
from blackrock_signs import stencil, timber, WHITE

OXIDE=rgb('aa3624')
IRON=rgb('413432')
CAMP=rgb('592821')
BEAM=rgb('6b4d3d')


def rounded(m,p,w,h,near):
    edge=[]
    r=h*.231
    k=5 if near else 2
    for j,(a,b) in enumerate([(1,1),(-1,1),(-1,-1),(1,-1)]):
        for i in range(k+1):
            t=(j+i/k)*pi*.5
            q=p+X*a*(.5*w-r)+Y*b*(.5*h-r)
            d=X*cos(t)+Y*sin(t)
            edge.append((q+r*d,q+(r-.014)*d))
    for j,(u,v) in enumerate(edge):
        a,b=edge[j-1]
        triangle(m,[b,v,p],Z,CAMP)
        m.quad([a,u,v,b],Z,WHITE,STEEL)
        m.quad([a-Z*.031,u-Z*.031,u,a],norm((u+a)*.5-p),TIN*.643,TRIM)
        triangle(m,[u-Z*.031,a-Z*.031,p-Z*.031],-Z,CAMP)


def post(near,plate=True):
    m=Model()
    h=1.148 if plate else 1.117
    # Faded bands on the outside of the old tubular gate. The end
    # chain curls back under its own weight instead of spanning the drive.
    m.tube([-.269*Y,Y*h],.041,IRON,STEEL,12 if near else 7,True)
    for i in range(5):
        v=.426+i*.105
        m.tube([Y*v,Y*(v+.104)],.042,OXIDE if i%2==0 else WHITE,STEEL,12 if near else 7)
    if plate:
        p=Y*1.083+Z*.072
        rounded(m,p,.904,.242,near)
        stencil(m,p+Z*.002,.813,.182,'horse',CAMP)
        if near:
            for t in [-1,1]:screw(m,p+Y*t*.091+Z*.002,r=.005)
    if near:
        side=1 if plate else -1
        m.tube([.901*Y,.948*Y],.058,IRON,STEEL,9)
        for k in range(8):
            c=(.917-k*.039)*Y+(.064+.009*sin(.91*k))*X*side+.046*Z
            v=X if k%2==0 else Z
            # Leave a small join on the back of each oval link.
            m.tube([c+.015*v*cos(i*.61)+.027*Y*sin(i*.61) for i in range(11)],.0044,IRON*.75,TRIM,5)
    return m.output()


def notice(near):
    m=Model()
    p=Y*1.197+Z*.081
    timber(m,O,.107,.1,1.456,BEAM,near)
    rounded(m,p,1.014,.579,near)
    stencil(m,p+.006*Z,.952,.531,'yard',CAMP)
    if near:
        for t in [-1,1]:screw(m,p+Y*t*.221+Z*.003,r=.008)
    return m.output()


def stick(near,variation):
    m=Model()
    top=1.028+variation*.087
    lean=X*(variation*.088-.028)
    m.beam(-.375*Y-.334*lean,top*Y+lean,.141,.132,BEAM,BOARD,guide=X,chamfer=.097)
    if near:
        # Long checking in timber and a split on the pale weathered end.
        for t in [-1,1]:
            for i in range(3):
                y=.296+.212*i
                p=lean*(y/top)+Y*y+X*((i-1)*.038)
                m.plate(p+t*Z*.0665,X*.002*t,(Y+lean/top)*(.23-.03*i),IRON*.873,BOARD)
            for y in (.377,.834):screw(m,lean*(y/top)+Y*y+Z*.067*t,Z*t,.012)
        m.plate(Y*top+lean+.003*Y,-X*.049,Z*.055,rgb('bba899'),BOARD)
    return m.output()


def poles(near):
    m=Model()
    for k,y in enumerate((.359,.84)):
        # The +X axis gets stretched between the surveyed posts.
        p=Y*y-Z*.083
        a,b=p-.511*X-Y*.013,p+.511*X+Y*.01
        if near:
            m.tube([a,p-X*.286+Y*.008,p+X*.18-Y*.01,b],[.056,.051,.049,.044],
                   rgb('927963'),BOARD,7,True)
            m.tube([a+Y*.047,p+Y*.037,b+.038*Y],.008,rgb('bfab92'),BOARD,5)
        else:
            box(m,p,(1.008,.098,.096),rgb('967e6a'),BOARD)
    return m.output()


def build(lib):
    for key,fn in [('Gate',post),('End',lambda n:post(n,False)),('Notice',notice),
                   ('Post0',lambda n:stick(n,0)),('Post1',lambda n:stick(n,1)),('Poles',poles)]:
        lib.add('yard'+key,56,[fn(n) for n in (True,False)])
