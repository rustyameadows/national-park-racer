"""Paired portals and through section on Wawona Road.

HAER CA-105. The 28 ft arch spans a 24 ft roadway and raised shoulders.
Local X runs toward the valley, Z toward the south wall. See sources.md.
"""
import math
import random

import numpy as np
from craft import Model, X, Y, Z, norm, cross, rgb

SPAN = math.hypot(1285.1, 89.1)/70
# a = 0 road, .1 curb, .2 metal, .3 concrete vault, .5 rock, .85 lights
STONE = rgb('999186')
CONCRETE = rgb('c5bfb1')
STEEL = rgb('605b53')
LIGHT = rgb('fff1c7')


def box(m, center, dims, tone, alpha, slope=0):
    x, y, z = dims
    u, v, w = (X+Y*slope)*x*.5, Y*y*.5, Z*z*.5
    for a,b,c in [(u,v,w),(v,w,u),(w,u,v)]:
        m.plate(center+a,b,c,tone,alpha)
        m.plate(center-a,c,b,tone*.93,alpha)


def result(m, graded=True):
    p,f,n,c,uv=m.output()
    if graded:
        p[:,1]+=p[:,0]*-.05+p[:,2]*.00694
        n[:,0]+=n[:,1]*.05
        n[:,2]-=n[:,1]*.00694
    return p,f,n,c,uv


def lamp(m):
    pos=-.29*Z+5.56*Y
    box(m,pos,(1.16,.21,.525),STEEL,.2)
    box(m,pos-Y*.13,(1.,.066,.427),LIGHT,.85)
    for i in [-.42,0,.42]:
        box(m,pos-Y*.177+X*i,(.022,.033,.442),STEEL,.2)
    for i in [-.19,.19]:
        box(m,pos+Z*i,(1.22,.256,.021),rgb('857669'),.21)


def span(rough, seed, vent=False):
    m=Model()
    rng=random.Random(seed)
    half=SPAN/2
    # Extend the deck slightly across each join so subpixel jitter cannot
    # reveal a strip of far sky or the valley under the mountain.
    m.plate(.007*Y,Z*4.59,X*(half+.015),rgb('95908b'),0)
    for v,width in [(-4.10,.915),(3.851,.33)]:
        box(m,Z*v+Y*.076,(SPAN+.001,.166,width),CONCRETE*.87,.1)
        for j in range(6):
            box(m,Z*(v-math.copysign(width*.5,v))+X*((j-2.5)*SPAN/6)+Y*.033,(.248,.073,.02),rgb('312f2c'),.119)
    slot=2.22 if rough else 2.75
    steps=42 if rough else 28
    rows=23 if rough else 2
    data=[]
    for j in range(rows+1):
        pts=[]
        x=(j/rows-.5)*SPAN
        if vent and rows==2:
            x=[-half,-slot,slot][j]
        for k in range(-3,steps+4):
            a=math.pi*min(1,max(0,k/steps))
            extra=0
            at=-.29
            if rough and j not in (0,rows):
                extra=rng.uniform(-.034,.164)+.14*math.sin(k*.49+j*.319)+.074*math.sin(k*.88-j*.081)
            low=1.52-.58*max(0,-k,k-steps)
            pos=X*x+Z*at+Y*low+(Y*math.sin(a)-Z*math.cos(a))*(4.27+extra)
            if rough and j not in (0,rows):
                pos+=X*rng.uniform(-.21,.21)
                if k>0 and k<steps:pos+=Y*rng.uniform(-.114,.114)
            if vent and k<5:
                pos-=Z*(2.66*max(0,1-abs(x)/(slot*1.85))**.35*min(1,(5-k)*.39))
            pts.append(pos)
        data.append(pts)
    if vent and rows==2:
        data.append([p+X*SPAN for p in data[0]])
    for j,(l,r) in enumerate(zip(data,data[1:])):
        for k in range(len(l)-1):
            a,b,c,d=l[k],r[k],r[k+1],l[k+1]
            base=STONE*rng.uniform(.81,1.086) if rough else CONCRETE
            k0=len(m.p)
            for p in (a,b,c,d):
                normal=norm(cross(b-a,d-a))
                target=norm(-Z*(p[2]+.29)-Y*max(0.,p[1]-1.52))
                if np.dot(normal,target)<0:normal*=-1
                if rough:
                    target=norm(normal*.57+target*.43)
                m.point(p,target,base,.5 if rough else .3,(p[0],k))
            m.strip(k0,k0+1,k0+2,k0+3)
    if vent:
        m.plate(.004*Y-Z*5.24,Z*2.67,X*4.0,CONCRETE,.1)
        box(m,Z*-5.38+Y*1.61,(3.41,3.44,.276),rgb('342f31'),.2)
        for side in (-1,1):
            box(m,Z*-5.18+Y*1.56+X*1.62*side,(.265,3.13,.19),STEEL,.2)
        for j in range(21):
            box(m,Z*-5.17+Y*(.31+.134*j),(3.1,.052,.09),rgb('878379'),.21)
        for j in (-1,0,1):
            box(m,Z*-5.04+X*1.38*j+Y*1.62,(.061,2.93,.072),STEEL,.21)
    # Central conduit with staggered supports below the craggy vault.
    box(m,5.671*Y-.29*Z,(SPAN+.002,.084,.157),STEEL,.2)
    for x in (-7.,-4.5,-2.,.5,3.,5.5,8.):
        box(m,5.924*Y-.29*Z+x*X,(.08,.552,.298),STEEL,.2)
    lamp(m)
    return result(m)


def shelf(m, west, x, y, z, width, height, thickness, lean, seed):
    """A joint-bounded tablet bridging the front collar and the hillside."""
    rng=random.Random(seed*417+203)
    sign=1 if west else -1
    edges=[(-.49,-.29),(-.34,-.50),(.31,-.47),(.5,-.294),(.46,.316),(.225,.47),(-.28,.51),(-.473,.339)]
    sections=[]
    tone=rgb('948779')*rng.uniform(.823,1.108)
    for i,(dx,w,h) in enumerate([(.0,.73,.74),(.24,1.,1.),(.72,.94,.962),(1.48,.63,.81)]):
        part=[]
        for du,dv in edges:
            offz=width*du*w
            shift=rng.uniform(-.068,.068)
            chips=random.Random(seed*101+i*727+len(part)*53)
            lean_x=(dv*.174 if west and seed%3 else dv*.094)
            pos=X*sign*(x+(dx+shift+lean_x)*thickness+.111*offz)
            zeta=z+offz+dv*height*lean+width*chips.uniform(-.052,.052)
            eta=y+dv*h*height+.124*offz+height*chips.uniform(-.058,.058)
            if west and eta<8.37 and abs(z)>3:
                zeta=math.copysign(max(abs(zeta),7.1-.281*max(0,eta-1.)),z)
            if west and eta>10 and seed<11 and z> -7.:
                pos+=X*min(2.48,(eta-10)*.23)
            pos+=Z*zeta+Y*eta
            part.append(pos)
        sections.append(part)
    for i in range(3):
        p,q=sections[i:i+2]
        for j in range(len(p)):
            a,b,c,d=p[j-1],p[j],q[j],q[j-1]
            n=norm(cross(c-a,b-d))*sign
            if np.dot(n,a-X*x*sign-Y*y-Z*z)<0:n*=-1
            m.quad([a,b,c,d],n,tone*rng.uniform(.97,1.06),.5)
    face=sections[0]
    for j in range(1,len(face)-1):
        a,b,c=face[0],face[j],face[j+1]
        n=norm(cross(b-a,c-a))
        if sign*n[0]>0:n=-n
        first=len(m.p)
        for p in (a,b,c):m.point(p,n,tone,.5,(p[1],p[2]))
        m.f.append([first,first+1,first+2])


def surround(m,west):
    # Portal ordinals in the HAER photo index. Large vertical sheets on
    # the west and a much less regular stepped lip toward the valley.
    left=[
        (-4.6,3.7,-11.2,6.63,11.8,6.7,.22),
        (-1.4,7.92,-8.4,4.62,10.33,6.81,.235),
        (-2.9,13.8,-10.1,7.9,12.6,9.73,.18),
        (1.36,15.54,-5.9,5.66,11.43,8.5,.24),
        (1.18,17.3,.22,7.4,14.2,8.3,.12),
        (-.34,14.21,5.43,5.7,9.23,9.4,.18),
        (-2.47,8.78,8.61,6.18,8.43,6.8,.19),
        (-5.72,4.23,10.81,6.73,14.2,8.92,.12),
        (-2.98,14.9,10.6,6.4,11.7,7.3,.23),
        (-3.1,6.71,13.89,6.4,12.4,8.9,.225),
        (-4.3,1.1,-9.11,5.03,4.2,4.6,.21)
    ]
    right=[
        (-1.1,2.3,-6.75,4.18,5.63,5.31,-.072),
        (-2.4,2.15,-11.56,6.63,8.43,6.91,-.154),
        (-2.15,6.2,-8.93,8.13,3.1,6.7,-.04),
        (-1.41,6.95,-4.86,3.13,4.6,4.87,-.17),
        (-1.64,8.97,-6.3,10.4,4.55,7.26,-.21),
        (-1.14,7.46,-.76,6.7,2.6,8.3,-.21),
        (-1.82,9.8,1.86,9.3,4.4,7.59,-.31),
        (-1.84,6.42,5.3,5.32,3.47,6.6,.1),
        (-1.93,3.41,6.31,4.37,4.1,5.21,.22),
        (-2.26,1.1,8.11,7.4,5.,6.76,.14),
        (-2.78,3.8,10.58,6.91,10.25,8.09,.12),
        (-3.21,9.55,9.31,7.5,5.47,8.62,.08),
        (-1.57,13.48,1.4,11.83,5.3,8.5,.17),
        (-1.26,13.17,-6.66,9.43,5.4,7.61,-.31)
    ]
    for idx,row in enumerate(left if west else right):
        shelf(m,west,*row,idx)


def west_details(m):
    # The horizontal joint at the top of the breastwall supports a pocket
    # of soil under two differently sized trees. HAER CA-105-1 and CT-1.
    box(m, X*.94+Y*8.391, (2.81,.119,11.26),CONCRETE*.775,.32)
    rng=random.Random(5467)
    for j in range(52):
        s=rng.uniform(.086,.502)
        at=X*rng.uniform(.11,1.12)+Y*8.44+Z*rng.uniform(-4.85,3.55)
        m.oval(at,(s,.47*s,s*1.43),rgb('624836')*rng.uniform(.77,1.33),.52,None,7,4,.32)
    for u,v in [(.65,-2.61),(.63,-.08)]:
        root=X*u+Z*v+Y*8.5
        for i in range(7):
            side=Z*(-1 if i%2 else 1)
            offset=side*rng.uniform(.28,.62)+X*rng.uniform(-.48,.67)
            m.tube([root+Y*.29,root+offset-Y*.028,root+offset*1.67-Y*.14],
                   [.079,.059,.018],rgb('524032'),.2,6)
    # Flush cuts, broken corners and the step in the hanging granite
    # immediately above the right shoulder.
    flakes=[
        (-1.75,4.77,7.43,2.76,9.05,5.86,.211),
        (-.87,9.43,5.02,3.29,4.97,3.26,.192),
        (-.25,11.29,2.78,3.81,4.17,3.26,-.385),
        (.36,14.86,3.97,4.51,4.01,2.89,-.38),
        (.34,15.73,.26,4.42,6.94,3.16,.17),
        (-.28,9.1,-4.72,3.22,4.63,5.73,-.84),
        (-.75,7.47,-6.81,2.69,6.67,6.31,-.74),
        (-.81,6.75,-8.09,2.68,7.25,7.48,-.54),
        (-1.51,13.9,-7.23,4.54,7.16,6.11,-.51),
        (1.08,20.34,-6.37,10.01,9.79,10.4,-.12),
        (2.68,22.94,-2.31,9.17,8.04,10.6,-.44),
        (2.41,21.13,6.32,7.48,11.83,10.6,.51),
        (-.82,17.51,-10.74,7.86,11.34,8.4,-.49),
        (-5.14,4.63,-12.52,4.28,11.87,6.6,-.21),
        (-5.67,1.6,-10.23,4.1,3.84,5.65,-.28),
        (-4.59,2.14,-9.09,1.81,4.87,4.86,-.31),
        (-1.33,2.3,-7.23,1.73,6.24,3.92,-.197),
        (-2.65,16.03,8.73,5.27,8.68,9.42,.41),
        (-3.1,1.31,7.47,2.86,5.42,5.49,.124)]
    for i,params in enumerate(flakes):
        shelf(m,True,*params,45+i)
    # Roadside features in the record photograph. Objects beyond the
    # white edge stripe sit clear of both the drive line and the curb.
    p=-1.06*X-6.97*Z
    box(m,p+Y*.57,(.081,1.57,.08),STEEL,.2)
    box(m,p+Y*1.31,(.319,.971,.589),rgb('6f7773'),.2)
    box(m,p+Y*1.31-X*.165,(.021,.806,.491),rgb('2c2d27'),.2)
    box(m,p+Y*1.82-X*.14,(.602,.048,.624),rgb('b9b9b2'),.2)
    box(m,p+Y*1.21-X*.192,(.072,.35,.147),rgb('bfbfb9'),.21)
    for h in [1.01,1.39]:
        box(m,p+Y*h-X*.243+Z*.072,(.094,.081,.082),rgb('393b38'),.19)
    # Letter strokes are modelled on the small white board to the right.
    p=-4.31*X+5.13*Z
    box(m,p+Y*.82,(.063,2.06,.07),rgb('575650'),.2)
    box(m,p+Y*1.81,(.047,1.06,1.037),rgb('dedbd0'),.2)
    box(m,p+Y*1.81-X*.026,(.009,.998,.984),rgb('292924'),.2)
    box(m,p+Y*1.81-X*.033,(.009,.972,.958),rgb('f4f3e5'),.2)
    letters={'T':(7,2,2,2,2),'U':(5,5,5,5,7),'R':(7,5,7,6,5),'N':(5,7,7,7,5),
             'O':(7,5,5,5,7),'L':(4,4,4,4,7),'I':(7,2,2,2,7),'G':(7,4,5,5,7),
             'H':(5,5,7,5,5),'S':(7,4,7,1,7)}
    for j,line in enumerate(['TURN','ON','LIGHTS']):
        for k,ch in enumerate(line):
            for a,row in enumerate(letters[ch]):
                for b in range(3):
                    if row&(4>>b):
                        pos=p-X*.041+Z*(4*k+b+1-2*len(line))*.038+Y*(2.21-.301*j-.049*a)
                        m.plate(pos,Y*.025,Z*.0193,rgb('22252a'),.2)


def portal(west):
    m=Model()
    rng=random.Random(310+int(west))
    # Four nested arch rings. Cast-in-place breastwall on the west,
    # broken granite courses on the east. Innermost ring joins the bore.
    sign=1 if west else -1
    rings=[]
    for j in range(8):
        edge=[]
        for k in range(-4,37):
            a=math.pi*min(1,max(0,k/32))
            slope=math.sin(a)
            level=1.52-.54*max(0,-k,k-32)
            w=Y*slope-Z*math.cos(a)
            radius=[4.27,4.29,4.56,6.47,9.27,12.18,16.,21.53][j]
            x=[.052,-.32,-.49,-.39,.48,1.45,2.44,12.52][j]
            if not west and j>0:
                x+=rng.uniform(-.42,.49)
                radius+=rng.uniform(-.087,.33)
            p=w*radius+Y*level+X*(x*sign)-Z*.29
            if west and j==3:
                p[1]=min(8.41,level+9.45*slope)
                edge_z=7.21-.233*max(0.,p[1]-1.3)
                p[2]=min(edge_z,max(-edge_z,-8.92*math.cos(a)))
                p[0]=-.481+.031*p[1]
            if j>=4:
                p[1]+=rng.uniform(-.34,.42)+.232*math.sin(a*7)
                p[0]+=sign*(.754*math.sin(a*13+.16*j)+1.12*math.cos(a*4)-2.6*(1.-slope)+rng.uniform(-.37,.62))
                if west and j>4 and abs(p[2])<5.8:p[0]=max(1.87,p[0])
                if j==4 and west:
                    p[1]=max(p[1],level+8.3*slope)
                    p[0]=max(p[0],.34)
                if j==7:p[1]-=6.*slope
                if k<=-4 or k>=36:p[1]-=4.68
            edge.append(p)
        rings.append(edge)
    for j in range(len(rings)-1):
        for k in range(len(rings[0])-1):
            a,b=rings[j][k:k+2]
            d,c=rings[j+1][k:k+2]
            n=norm(cross(b-a,d-a))
            if n[0]*sign>0:n=-n
            base=west and j<3
            color=CONCRETE*.795 if base else STONE*rng.uniform(.841,1.092)
            m.quad([a,b,c,d],n,color,.3 if base else .5)
    surround(m,west)
    if west:west_details(m)
    # Short visible threshold and raised walkway at both entrances.
    m.plate(.013*Y-.45*sign*X,Z*3.93,X*.51,rgb('95908b'),0)
    for v,width in [(-4.10,.915),(3.851,.33)]:
        box(m,Z*v+Y*.076-X*sign*.5,(1.15,.166,width),CONCRETE,.1)
    return result(m)


def wall(seed):
    # Rounded cap, rubble core, and individual cut blocks in the exposed
    # face. The feet extend down past the rim where the rock drops away.
    m=Model()
    rng=random.Random(881+seed)
    box(m,-Y*.39,(1.,1.97,.542),rgb('776f60'),.5)
    for j in range(5):
        n=(4,3,5,3,3)[j]
        left=-.5
        for i in range(n):
            right=(i+1)/n-.5+(rng.uniform(-.038,.038) if i<n-1 else 0)
            x=(left+right)*.5
            y=-.134+.205*j
            pos=X*x+Y*(y-.1*x)
            width=rng.uniform(.677,.713) if j<4 else .754
            base=rgb(['877d6e','aba492','8a8880','9b8c76','736b65','b1a497'][(i+j*4+seed)%6])
            box(m,pos,(right-left-.008,rng.uniform(.188,.204),width),base,.5,-.1)
            # Narrow bevel highlights along the rim
            if j==4:
                for side in [-1,1]:
                    m.beam(pos+Y*.088+Z*.369*side-X*(x-left)+Y*.1*(x-left),
                           pos+Y*.088+Z*.369*side+X*(right-x)-Y*.1*(right-x),
                           .017,.017,base*1.058,.5)
            left=right
    return result(m,False)


def build(lib):
    lib.add('bridalveil',45,[cataract()])
    lib.add('boreConcrete',43,[span(False,0)])
    for i in range(4):
        lib.add('boreStone'+str(i),43,[span(True,422+i)])
    lib.add('boreVent',43,[span(True,645,True)])
    lib.add('boreFans',43,[span(False,444,True)])
    m=Model()
    lamp(m)
    lib.add('boreLamp',43,[result(m)])
    lib.add('boreWest',43,[portal(True)])
    lib.add('boreEast',43,[portal(False)])
    for i in range(3):
        lib.add('lookout'+str(i),44,[wall(i)])

def cataract():
    """The 189 m fall below the lip. A thin current peels away into three
    curtains over the cliff, then a low fan of foam at the foot."""
    m=Model()
    # Origin is (−4957, 254, 3042), above the valley datum.
    channel=X*.645+Z*.764
    transverse=Z*.645-X*.764
    for layer in range(3):
        rows=56
        columns=12
        for j in range(rows+1):
            t=j/rows
            # Water accelerates as it falls. A gust carries the lighter
            # veils toward the north more readily than the core.
            h=189*t*t
            course=-43*t-2.3*layer
            width=5.3+1.7*t+7.7*t*t+layer*(1.4+5*t)
            side=t*(layer-1)*2.32+1.75*math.sin(6*t+layer)*t
            for i in range(columns+1):
                u=i/columns*2-1
                slot=course+1.62*math.cos(4*u+layer*3.2+5*t)+3.9*t*math.sin(6*u-2.1*t)
                p=channel*slot-Y*h+transverse*(u*width+side)
                m.point(p,-channel,rgb('e4f6ff'),.11+.24*layer,(u,t))
                a=len(m.p)-1
                if i*j>0:m.strip(a-columns-2,a-columns-1,a,a-1)
    # Tapered rolls of rising spray. Cross the fall at different angles.
    for j in range(5):
        a=j*1.21
        center=-channel*(43+4*j)-Y*(189+2*j)
        for i in range(11):
            z=i/10
            for k in range(17):
                v=(k-8)/8
                p=center+Y*z*(18+5*j)+(X*math.cos(a)+Z*math.sin(a))*v*31-channel*z*(9+3*j)
                m.point(p,-channel,rgb('d5eeff'),.73+.047*j,(v,z))
                b=len(m.p)-1
                if i*k>0:m.strip(b-18,b-17,b,b-1)
    return result(m,False)
