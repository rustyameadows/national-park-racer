"""Sol Duc Falls. Bridge, broken gorge, debris, ferns and four spill lips.

Local dimensions are metres along grid north, height and easting. The point
(0,0,0) sits in the middle of the bridge at a design level of 602.43 m. The
bridge, shelves and individual rocks are reconstructions from photographs.
"""
import math
from random import Random
import numpy as np
from craft import Model, X, Y, Z, rgb, norm, unit, cross, sin, cos, pi

def pt(x,y,z):
    return np.array([x,y,z],dtype=float)

def bridge():
    m=Model()
    r=Random(251)
    timber=rgb('967054')
    slab=rgb('ad8461')
    iron=rgb('483a32')
    def at(t,s,y):
        return pt(t,y,s)
    for s in [-.963,-.03,.91]:
        m.tube([at(-9.21,s,-.482),at(9.21,s,-.482)],.308,timber*.74,.19,14,True)
    for k in range(64):
        t=(k-31.5)*.268
        m.beam(at(t,-1.411,-.082),at(t,1.411,-.082),.167,.264,slab*r.uniform(.86,1.09),.17,Y,.053)
    def fence(a,b,n,width=.098):
        forward=norm(b-a)
        side=norm(cross(Y,forward))
        length=np.linalg.norm(b-a)
        for k in range(n+1):
            p=a+forward*(k*length/n)
            m.beam(p-Y*.52,p+Y*1.22,.183,.151,timber*r.uniform(.82,1.02),.26,side)
            for h in [.234,.672,1.041]:
                center=p+h*Y
                m.tube([center-.123*side,center+.123*side],.023,iron,.642,6,True)
        for h,w in [(.234,.077),(.659,.088),(1.067,width)]:
            m.beam(a+h*Y-.13*forward,b+h*Y+.13*forward,w,.083,slab*r.uniform(.9,1.05),.1,Y)
    for sign in [-1,1]:
        s=sign*1.298
        fence(at(-9.38,s,0),at(9.74,s,0),8,.135)
        m.beam(at(-8.573,s,.052),at(8.573,s,.052),.119,.154,slab*.85,.2,Y)
        for k in range(-3,4):
            p=at(2.5*k,s,-.41)
            m.beam(p-.14*Y,p+.223*Y,.198,.165,timber*.62,.1,X)
    for x in [-8.58,8.58]:
        for h in [-.25,-.58,-.91]:
            m.beam(at(x,-1.65,h),at(x,1.65,h),.34,.41,timber*.73,.21,Y)
    fence(pt(-9.38,0,1.298),pt(-5.61,-.37,7.8),3)
    fence(pt(-5.61,-.37,7.8),pt(-3.88,-.39,17.5),5)
    fence(pt(-3.88,-.39,17.5),pt(-4.31,-.39,23.06),3)
    fence(pt(-4.31,-.39,23.06),pt(-7.69,-.41,25.8),2)
    return m.output()

def stone(m,r,p,ax,ay,az,angle,colour,steps=9):
    u=pt(cos(angle),0,sin(angle));v=pt(-sin(angle),0,cos(angle))
    a=len(m.p)
    dx,dz=r.uniform(-.21,.21),r.uniform(-.19,.19)
    offsets=[r.uniform(-.11,.11) for _ in range(steps)]
    # Rough breaks lean almost parallel to the lower faces. The top
    # ledge has a distinct pitch, so moss picks out the bed boundaries.
    for j,(h,scale,dy) in enumerate([(-.99,.63,-.72),(-.68,1.,-.09),
                                      (.83,.91,.03),(.969,.84,.33),(1.,.64,.99)]):
        for i in range(steps):
            t=i*pi*2/steps
            x,z=cos(t),sin(t)
            x=math.copysign(abs(x)**.51,x)
            z=math.copysign(abs(z)**.52,z)
            clr=colour*(.76+.068*j+r.uniform(-.03,.03))
            n=norm((u*x/ax+v*z/az)*(1.-abs(dy))+.65*dy*Y)
            f=(1+offsets[i]*(1+.36*sin(t*3.+j)))*scale
            y=h+dx*x*.43+dz*z*.39+r.uniform(-.05,.045)
            at=p+(x*f+h*dx)*u*ax+(z*f+h*dz)*v*az+Y*y*ay
            m.point(at,n,clr,.62,[t*.5,j*.27])
            if j>0:
                q=a+j*steps+i;k=q-i+(i+1)%steps
                m.strip(q-steps,q,k,k-steps)
    for j in range(1,steps-1):
        t=a+4*steps
        m.f.append([t,t+j+1,t+j])

def shelves():
    r=Random(184)
    m=Model()
    colours=list(map(rgb,['444841','55564b','53554e','454b4b','555347']))
    for x,z,top,w,h,d,turn in [
        (-2.7,2.,-1.3,1.77,4.83,3.21,.24),
        (-3.24,6.41,-.49,2.63,5.3,3.71,-.22),
        (-2.94,12.04,-3.92,1.81,6.15,3.59,-.33),
        (-2.31,17.19,-6.18,1.43,4.49,3.1,.39),
        (-1.77,21.2,-5.79,2.22,4.29,3.09,.66),
        (1.9,24.7,-1.39,3.86,5.67,2.27,.32),
        (5.62,4.65,-1.01,2.,5.32,5.1,-.31),
        (8.1,9.1,-1.26,2.36,5.31,3.37,-.52),
        (9.73,11.79,-1.08,3.67,5.64,1.48,-.37),
        (8.78,15.71,-1.76,1.86,5.03,.73,-.23),
        (7.47,18.77,-1.62,1.76,5.31,.75,-.38),
        (6.98,21.35,-1.66,1.91,5.08,.68,-.24),
        (5.83,24.04,-1.73,1.83,4.34,1.28,.6),
        (6.52,25.7,-.86,3.77,5.77,1.66,.32),
        (-5.72,-3.9,-.57,1.46,6.67,2.15,-.49),
        (-10.1,-4.7,-2.14,3.19,4.14,1.42,-.08),
        (-15.,-2.5,-1.73,2.11,5.31,1.31,-.42),
        (5.48,-12.71,-1.61,2.46,6.22,3.91,.61),
        (2.7,-6.9,-1.17,1.85,6.45,3.55,-.38)]:
        stone(m,r,pt(x,top-h,z),w,h,d,turn,r.choice(colours),11)
        # Break the wall into dipping benches, keeping even the longest
        # splinters flush with their parent ledge at the four spillways.
        for step in range(5):
            frac=r.uniform(.37,.82)
            height=r.uniform(.36,1.27)
            lip=top-step*1.88+r.uniform(-.73,.09)
            origin=pt(x+r.uniform(-.75,.75)*w,lip-height,z+r.uniform(-.69,.69)*d)
            stone(m,r,origin,w*frac,height,d*frac,turn+r.uniform(-.15,.2),r.choice(colours),8)
    # Small bright splinters line the upstream channel. Preserve channels
    # between groups for the stream surface and the main cataracts.
    for i in range(76):
        x=r.uniform(11,19)
        z=20.14+.114*(x-8)+2.98*sin((x-12)*.093)
        z+=r.uniform(-5,12)
        w=.17+r.random()**2*1.17
        stone(m,r,pt(x,-2.29+(x-7)*.044,z),w,r.uniform(.59,.89)*w,w*.61,r.random(),r.choice(colours),6)
    for i in range(56):
        z=r.uniform(-4,24)
        y=r.uniform(-12.97,-6.9 if z>11 else -2.49)
        x=(.162*z-3.36 if i%2 or z>12 else .13*z+3.8)+r.uniform(-.27,.39)
        s=r.uniform(.46,1.16)
        stone(m,r,pt(x,y,z),.86*s,.64*s,1.4*s,r.uniform(-.53,.15),r.choice(colours),6)
    # Low irregular fins run from the head of each cataract downstream.
    for x,z,y,w,d,a in [(6.34,11.34,-1.17,1.31,1.23,-.38),(8.55,15.84,-1.72,2.45,.48,-.14),
                  (7.3,18.82,-1.66,1.9,.48,-.16),(6.7,21.56,-1.92,2.14,.51,-.18),
                  (2.9,24.3,-1.39,2.73,1.24,.34),(.83,24.1,-2.79,1.61,1.33,-.24),
                  (5.1,8.47,-2.23,2.21,2.35,-.29),(6.49,4.77,-.59,3.04,3.14,-.13),
                  (-3.74,5.12,-1.17,2.06,3.64,-.41),(-3.79,9.79,-2.27,1.08,2.13,-.51)]:
        stone(m,r,pt(x,y-.66,z),w,.72,d,a,r.choice(colours),9)
        for j in range(10):
            u,v=r.uniform(-.96,.93)*w,r.uniform(-.74,.71)*d
            origin=pt(x+u*cos(a)-v*sin(a),y-r.uniform(.082,.47),z+u*sin(a)+v*cos(a))
            stone(m,r,origin,.23*w,r.uniform(.09,.37),.38*d,a,r.choice(colours),6)
    return m.output()

def deadfall():
    m=Model()
    r=Random(114)
    def trunk(a,b,w):
        t=norm(b-a);v=norm(cross(t,Y))
        m.tube([a,a+.44*(b-a)+Y*.042,b],[w,w*.87,w*.61],rgb('644730'),.28,13,True)
        for i in range(12):
            p=a+(b-a)*r.random()
            q=p+v*(r.choice([-1,1])*r.uniform(.19,.47))+Y*r.uniform(-.14,.37)
            m.tube([p,q],[.056,.025],rgb('856945'),.15,6,True)
        for k,h in ((0,w),(.46,w*.93),(.77,w*.78)):
            t=.204
            m.tube([a+(b-a)*k+Y*h*.834,a+(b-a)*(k+t)+Y*h*.786],
                   [h*.53,h*.36],rgb('738032'),.38,7,True)
    trunk(pt(-3.81,-9.48,6.73),pt(9.76,-1.08,11.39),.223)
    trunk(pt(7.71,-1.66,17.95),pt(21.34,-.13,30.12),.192)
    trunk(pt(-6.17,-4.11,-4.32),pt(-12.58,.04,-14.68),.27)
    return m.output()


def ribbon(m,rows,columns,vertex):
    start=len(m.p)
    for j in range(rows+1):
        for k in range(columns+1):
            m.point(*vertex(j/rows,k/columns*2-1))
            if j and k:
                a=start+j*(columns+1)+k
                m.strip(a-columns-2,a-1,a,a-columns-1)

def river():
    m=Model()
    start=np.array([[8.72,18.83,5.81],[11.61,19.78,6.02],[15.2,23.41,5.66],
         [16.9,30.8,5.57],[13.3,40.1,6.91],[12.17,51.8,6.42],[8.71,63.7,5.79],[7.29,76.1,5.52]])
    markers=np.r_[0,np.cumsum(np.linalg.norm(np.diff(start[:,:2],axis=0),axis=1))]
    def u_at(d):
        return np.array([np.interp(d,markers,k) for k in start.T])
    def upstream(t,s):
        dist=markers[-1]*(1.-t)
        x,z,w=u_at(dist)
        u,v=u_at(dist+2.03)[:2]-u_at(dist-2.03)[:2]
        scale=1.01*w*s/math.hypot(u,v)
        x+=v*scale;z-=u*scale
        y=-2.1+max(0,z-20)*.057+.07*sin(x*2.1+z*1.8)+.044*sin(z*4.27)
        y-=min(1,max(0,(z-55)/19))**2*5.
        y-=min(1,max(0,(3.18-dist)/3.18))**2*.45
        return pt(x,y,z),Y,(abs(s),t,1.),.07,[s*6.86,t*65]
    ribbon(m,94,14,upstream)
    lower=[[5.26,24.4,1.52,-13.26],[3.67,21,2.9,-13.25],[2.48,16.5,2.92,-13.38],
           [2.05,11.8,2.74,-13.4],[1.47,6.5,2.57,-13.55],[.14,1.71,2.51,-13.67],
           [-.35,-2,2.43,-14.14],[-1,-5.82,2.63,-15.26],[-1.6,-8.57,3.17,-16.42],
           [-1,-12.94,3.93,-16.84],[1,-17,4.15,-16.95],[2,-24,4.59,-17.13],
           [1,-34,5.42,-17.57],[-3,-46,5.8,-18.26],[-13,-58,5.7,-18.9],[-28,-68,5.82,-20.1]]
    a=np.array(lower)
    stations=np.r_[0,np.cumsum(np.linalg.norm(np.diff(a[:,:2],axis=0),axis=1))]
    def lower_at(q):
        return np.array([np.interp(q,stations,k)for k in a.T])
    def whitewater(t,s):
        l=t*stations[-1]
        x,z,w,y=lower_at(l)
        u,v=lower_at(l+.63)[:2]-lower_at(l-.63)[:2]
        d=w*1.07*s/math.hypot(u,v)
        x+=v*d;z-=u*d
        y+=.113*sin(l*1.32+2*s)+.054*sin(2.54*l+s*.9)
        return pt(x,y,z),Y,(abs(s),t,0.),.32,[s*3.2,l]
    ribbon(m,146,9,whitewater)
    return m.output()

def falls():
    m=Model()
    r=Random(951)
    for i,(x,z,w,length,angle) in enumerate([(8.32,13.99,1.53,5.26,-.142),
                   (7.41,17.18,1.19,4.75,-.085),(6.51,20.07,.93,3.81,-.076),
                   (5.63,22.55,.53,2.35,-.101)]):
        def pour(t,s):
            tilt=angle+.031*cos(t*6.15+i)
            width=w*(1.-.34*sin(t*3.24)+.072*cos(t*13)+.39*t*t)
            df=s*width
            l=length*t+.32*sin(t*pi)
            height=-2.064-12.14*t*t+.081*cos(3*s+3*t)
            n=norm(pt(-23*t,length,-angle*22*t))
            offset=.058*sin(5*s+6*t)+.072*cos(s*11-t*7)
            xx=x-l+offset+df*tilt
            zz=z+df+l*tilt
            foam=abs(s)
            return pt(xx,height,zz),n,(foam,t,.42+i*.16),.71,[s*w,t+i*3.]
        ribbon(m,24,12,pour)
        def lip(t,s):
            delta=(1.-t)*(13-x)
            e=delta*(.193 if i>=2 else .22)
            return pt(x+delta+s*w*angle,-2.056+.047*delta+.051*sin(s*2.4+t*6.5),z+s*(1.08*w+e)+e),Y,(abs(s),t,.87),.56,[s*w,t*(13-x)]
        ribbon(m,9,9,lip)
    return m.output()

def spray():
    m=Model()
    for x,y,z,width,height,u,v in [
        (2.41,-13.2,12.61,3.24,8.97,.07,1),
        (1.92,-13.4,14.57,4.06,6.92,.33,1),
        (1.47,-13.4,7.85,3.98,5.16,1,-.18),
        (3.68,-13.52,18.42,4.51,8.5,1,.29),
        (4.68,-13.54,21.41,3.46,8.33,1,.14),
        (-1.82,-15.28,-5.79,3.06,6.44,1,.31)]:
        def plume(t,s):
            d=width*(.62+t*.61)*s
            return pt(x+d*u-.56*t*t,y+t*height,z+d*v-t*.57),Y,(1.,1.,1.),.91,[s,t]
        ribbon(m,9,6,plume)
    return m.output()

def fern():
    m=Model()
    r=Random(630)
    for x,z,h in [(-4.04,.34,-.49),(-4.34,4.8,-.39),(-4.46,8.8,-.32),(-3.56,9.45,-1.21),
                  (-4.6,12.16,-.66),(-3.28,14.6,-2.06),(-3.76,16.31,-.99),
                  (-2.11,19.8,-3.29),(6.,2.35,-.11),(6.43,4.42,-.42),(8.7,7.41,-.37),
                  (10.8,8.77,-.57),(12.7,8.78,-.51),(13.91,8.01,-.42),
                  (13.35,3.5,-.29),(-7.39,-3.21,-.46),(5.27,-2.8,-.18),
                  (-8.26,2.15,-.22),(11.,1.92,-.22),(17.51,13.79,-.51)]:
        root=pt(x,h,z)
        for k in range(3):
            offset=pt(r.uniform(-.54,.54),-.136,r.uniform(-.43,.49))
            m.oval(root+offset,pt(.57,.23,.59),rgb('505225')*r.uniform(.78,1.24),.27,sides=6,segments=4)
        for k in range(10):
            angle=2*pi*k/10+r.uniform(-.21,.21)
            radial=pt(cos(angle),0,sin(angle));side=cross(Y,radial)
            size=r.uniform(.51,1.16)
            def leaf(t):
                return root+(Y*(1.45*t-.99*t*t)+radial*(.94*t*t+.14*t))*size
            pigment=rgb('628334')*r.uniform(.62,1.2)
            for j in range(12):
                t=.05+.076*j
                length=(.061+.103*sin(pi*t))*(1-.6*t)*size
                a,b=leaf(t),leaf(t+.077)
                n=norm(Y-radial*(.82-t))
                for sign in [-1,1]:
                    fringe=length*side*sign
                    m.quad([a,a+fringe+.23*(b-a),b+fringe*.41,b],n,pigment*(.51+.53*t),.1)
    return m.output()

def build(lib):
    import soltrail
    lib.add('solShelter',52,[soltrail.shelter()])
    lib.add('solMap',52,[soltrail.trailboard()])
    lib.add('solPointer',52,[soltrail.pointer()])
    for name,tag,make in [('Deck',52,bridge),('Basalt',49,shelves),('Moss',51,fern),
                          ('Run',50,river),('Curtain',53,falls),('Fallen',52,deadfall),('Spray',54,spray)]:
        lib.add('sol'+name,tag,[make()])
