"""Forest floor and high meadow. Coordinates are metres at the root collar."""
import random
from craft import Model,face,norm,cross,Y,O,rgb,cos,sin,pi


def blade(m,begin,end,wide,colour,fold=.27,detail=0):
    # An actual keel. Light comes off the two halves at different angles.
    d=end-begin
    side=norm(wide)
    up=norm(cross(d,side))
    if up[1]<0:up=-up
    span=(wide@wide)**.5
    mid=begin+d*.56+up*(span*.21)
    a=len(m.p)
    left=norm(up+fold*side)
    right=norm(up-fold*side)
    m.point(begin,up,colour*.71,.42,(0,0))
    m.point(mid-wide+up*span*fold,left,colour*.91,.49,(0,.5))
    m.point(end,norm(up+d*.64),colour*1.18,.49,(.5,1))
    m.point(mid+wide+up*span*fold,right,colour,.49,(1,.5))
    if detail:
        m.strip(a,a+1,a+2,a+3)
    else:
        m.point(mid,up,colour*1.04,.49,(.5,.5))
        for i in range(4):m.f.append((a+i,a+(i+1)%4,a+4))


def swords(variant,lod):
    # The old fronds arch almost horizontal, new growth points straight up.
    m=Model()
    r=random.Random(41963+variant)
    u=r.uniform
    n=[16,12,8][lod]
    for j in range(n):
        a=2.39996*j+u(-.29,.31)
        d=face(a)
        b=face(a+pi*.5)
        reach=u(.57,.98)*(1.-.56*(j%4==2))
        rise=u(.52,.91)+.21*(j%4==2)
        bend=u(.34,.81)-.27*(j%4==2)
        colour=rgb(['618831','669639','608635','90a438'][j%4])*u(.67,1.12)
        def pos(t):
            return d*(reach*t**1.18)+Y*(rise*t*(1.54-bend*t)-.084)+b*(.088*t*t*sin(a*3))
        if lod==2:
            blade(m,pos(.0),pos(.66),b*.105,colour*.92,detail=1)
            blade(m,pos(.37),pos(1),b*.112,colour*1.12,detail=1)
            continue
        count=15 if not lod else 7
        if not lod:
            m.tube([pos(i*.2) for i in range(6)],[.011,.011,.009,.008,.006,.002],colour*.874,.254,3)
        else:
            blade(m,pos(.0),pos(.76),b*.039,colour*.94,detail=1)
            blade(m,pos(.45),pos(1),b*.047,colour*1.07,detail=1)
        for k in range(count):
            t=.112+.833*k/count
            width=(.043+.093*sin(t*pi)**.76)*(1.-.51*t*t)
            for sign in (-1,1):
                s=t+(.022 if sign==1 else 0)
                e=pos(s+.086*width/.114)+b*(width*sign)+Y*.021
                blade(m,pos(s),e,(d+Y*.42)*(.024 if not lod else .047),colour*(.62+.6*s),.145,lod)
    return m.output()


def thicket(variant,lod):
    # Loosely grouped stems with paired oval leaves and copper new growth.
    m=Model()
    u=random.Random(61478+variant*147).uniform
    for i in range([10,8,5][lod]):
        a=i*2.399+u(-.35,.35)
        d=face(a)
        reach=u(.245,.81)
        tip=d*reach+Y*u(.36,.82)
        foot=d*.06-Y*.091
        hinge=tip*.54+Y*.147
        if lod==0:m.tube([foot,hinge,tip],[.015,.011,.004],rgb('834829'),.14,4)
        elif lod==1:m.tube([foot,tip],[.024,.012],rgb('65662c'),.16,3)
        green=rgb(['567530','486737','89973c','4b763c'][i%4])*u(.81,1.08)
        for j in range([9,6,3][lod]):
            t=.26+j*.735/[9,6,3][lod]
            o=foot*(1.-t)+tip*t+Y*.12*sin(t*pi)
            turn=a+j*2.399
            axis=face(turn)
            side=face(turn+pi/2)
            end=o+axis*[.18,.239,.37][lod]+Y*(.073+.054*cos(turn*2))
            ink=green*(.732+t*.52)
            blade(m,o,end,side*[.073,.109,.175][lod],ink,.36,lod)
            if lod==0:
                blade(m,o+axis*.021,o+Y*.17+d*.114,side*.049,ink*1.08,.38)
                if j==8:blade(m,o+Y*.08,o+Y*.206+axis*.063,side*.029,rgb('bc5d32'))
    return m.output()


def meadow(variant,lod):
    # Violet spires, flame-coloured bracts and the broad yellow composite
    # flowers each need a silhouette that survives the kart camera.
    m=Model()
    u=random.Random(6788+variant*717).uniform
    tint=rgb(['8774d8','d84221','ffc63d'][variant])
    for j in range([7,6,4][lod]):
        a=j*2.398+u(-.51,.51)
        axis=face(a)
        o=axis*u(.03,.249)-Y*.056
        top=o+axis*u(.041,.14)+Y*u(.275,.733)*(1.-.12*variant)
        bright=tint*u(.89,1.12)
        green=rgb('7a933a' if variant!=0 else '718748')*u(.89,1.11)
        if lod<2:m.tube([o,top],[.009,.006],green,.29,3)
        for i in range([9,4,2][lod]):
            q=face(a+2.397*i)
            s=face(a+2.397*i+pi/2)
            blade(m,o,o+q*.164+Y*(.12+.123*sin(i*1.65)**2),s*(.031+.016*lod),green,.25,lod)
        if variant==2:
            for k in range([11,6,4][lod]):
                theta=2*pi*k/[11,6,4][lod]
                blade(m,top,top+face(theta)*.074+Y*.026,face(theta+pi/2)*(.017+.012*lod),bright,.163,lod)
            if not lod:m.oval(top+Y*.018,[.023,.012,.024],rgb('bf731a'),.55,None,6,3)
        else:
            n=[16,7,3][lod]
            for k in range(n):
                t=k/n
                e=top+Y*(.221 if variant==0 else .148)*t
                theta=k*2.4
                w=(.045+.016*lod)*(1.-.51*t*t)
                tip=face(theta)*w+Y*(.038+.01*lod)
                blade(m,e,tip+e,face(theta+pi/2)*w*.72,bright*(.912+.44*t),.29,lod)
                if not lod:blade(m,e+tip*.45,e+tip+Y*.015,face(theta+pi/2)*.011,rgb('ffd994') if variant else rgb('ebcaf5'))
    return m.output()


def litter(variant,lod):
    # Assembled clusters of last year's leaf litter, stones and broken stems.
    m=Model()
    u=random.Random(12036+variant).uniform
    bark=rgb('704222')
    if lod<2:
        tip=face(1.23)
        m.tube([-tip*.43+Y*.024,Y*.053,tip*.33+Y*.027],[.024,.017,.009],bark,.13,4,True)
        m.tube([Y*.054,tip*.16+face(.31)*.18+Y*.041],[.014,.006],bark,.13,3)
    for j in range([21,13,7][lod]):
        q=face(2.4*j)*u(.01,.62)+Y*u(.009,.033)
        a=u(0,6.28)
        ink=rgb(['ad6927','ceb151','774229','8f8740','99753f'][j%5])*.9
        blade(m,q,q+face(a)*u(.153,.258),face(a+pi/2)*(.059+lod*.02),ink,.32,lod)
    return m.output()
