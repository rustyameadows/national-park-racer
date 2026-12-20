"""Two generations of stucco and clay at the Joshua Tree entrances.

North has a radio mast, roll-up blind, side doors and sliding windows.
West's older public comfort station has a much broader span, utility
court, horizontal clerestory, louvres and a separate railed approach.
"""
from math import cos, sin, pi
from craft import Model, X,Y,Z,O,norm,rgb,cross
from wawona import box
from quarters import (bar, frame, ink, median, sconce, security, PLASTER, CAST, STEEL, TRIM,
                      IVORY, UMBER, DECK, TIN, SILL, GLAZE, GLASS, DARK, NOTICE, LIGHT)

CLAY=rgb('b39f88')
SUN=rgb('f0d9b0')
STUCCO=rgb('e3d9c5')
TRUFFLE=rgb('56433d')


def barrel(m,a,b,t,n,r,shade,near,cap=False):
    # Vary each roll in the same range as the mixed desert clay.
    sides=8 if near else 4
    start=len(m.p)
    for i in range(sides+1):
        u=pi*i/sides
        f=t*cos(u)+n*sin(u)
        dip=shade*(.796+.204*sin(u))
        m.point(a+f*r,f,dip,DECK,(0.,u/pi))
        m.point(b+f*r,f,dip,DECK,(1.,u/pi))
        if i:
            k=start+2*i
            m.strip(k-2,k,k+1,k-1)
    if cap:
        # Rolled ends are hollow. A recessed dark end and rounded clay lip
        # keep the little scallops readable in silhouette from below.
        outward=norm(b-a)
        first=len(m.p)
        for i in range(sides+1):
            u=pi*i/sides
            f=t*cos(u)+n*sin(u)
            m.point(b+f*r,outward,shade,DECK,(0.,0.))
            m.point(b+f*r*.794-outward*.017,outward,shade*.717,DECK,(0.,0.))
            if i:
                k=first+2*i
                m.strip(k-2,k,k+1,k-1)
        m.point(b-outward*.019,outward,DARK,DECK,(0.,0.))
        stop=len(m.p)-1
        for i in range(sides):
            k=first+2*i+1
            m.f.append((k,k+2,stop))


def gable(m,w,d,top,pitch,rake,tails,color,tile,near,individual=False):
    """w and d are wall dimensions. top is the stucco gable apex."""
    eave=top-w*.5*pitch
    v=d*.5
    box(m,Y*(eave-.461)*.5,(w,eave+.461,d),color,PLASTER)
    run=w*.5+rake
    length=d+tails*2
    count=round(length/.223)
    step=length/count
    slates=round(run/.357)
    for s in (-1,1):
        n=Z*s
        m.quad([n*v-X*w*.5+Y*eave,n*v+X*w*.5+Y*eave,
                n*v+X*.002+Y*top,n*v-X*.002+Y*top],n,color,PLASTER)
        down=(X*s-Y*pitch)
        up=norm(Y+X*s*pitch)
        crown=Y*top
        low=crown+down*run
        m.beam(crown+up*.044,low+up*.044,length,.13,tile*.71,DECK,guide=Z,chamfer=.028)
        m.beam(low-Z*length*.499,low+Z*length*.499,.105,.174,TRUFFLE,STEEL,guide=X)
        m.plate((crown+low)*.5+up*.14,Z*(length*.5*s),down*run*.5,tile*.862,DECK)
        for j in (-1,1):
            toe=Z*j*(length*.5-.089)
            m.beam(crown+toe,low+toe,.115,.203,TRUFFLE,STEEL,guide=Z)
        for j in range(count):
            a=Z*((j+.5)*step-length*.5)+crown+up*.14
            shade=tile*(.985+.058*cos(13.7*j+s))
            if near and individual:
                # Separate rolls overlap down the pitch. A tiny radial
                # step leaves a dark line under each sunlit lip.
                for k in range(slates):
                    head=a+down*(run*k/slates)+up*.012
                    foot=a+down*(run*(k+1)/slates+.053)+up*.036
                    layer=shade*(.99+.055*sin(k*32.71+j*2.47))
                    barrel(m,head,foot,Z,up,step*.446,layer,True,True)
            else:
                barrel(m,a,a+down*(run+.056),Z,up,step*.404,shade,near,near)
        for j in range(slates):
            # A rolled verge on the gable and a shadow at each lap.
            for side in (-1,1):
                o=crown+Z*side*(length*.5-.009)+up*.109
                a=o+down*(run*j/slates)
                b=a+down*(run/slates+.027)
                barrel(m,a,b,Z,up,.135,tile*(.931+.061*sin(j+.31*side)),near,near)
            if near and j and not individual:
                off=crown+down*(run*j/slates)+up*.14
                # Shape the exposed return to follow each barrel.
                for k in range(count):
                    p=off+Z*((k+.5)*step-length*.5)
                    pts=[p-Z*step*.435,p-Z*step*.264+up*step*.354,
                         p+up*step*.427,p+Z*step*.264+up*step*.354,p+Z*step*.435]
                    for a,b in zip(pts,pts[1:]):
                        m.plate((a+b)*.5,(b-a)*.5,down*.013,tile*.777,DECK)
    for j in range(round(length/.44)):
        n=round(length/.44)
        p=Y*(top+.156)+Z*(length*(j/n-.5))
        barrel(m,p,p+Z*(length/n+.014),X,Y,.148,tile*(.973+.061*sin(.832*j)),near,True)


def shutter(m,u,t,n,w,h,near):
    bar(m,u,t,n,w+.106,h+.089,.077,UMBER)
    bar(m,u+n*.052,t,n,w,h,.043,DARK)
    if near:
        rows=round(h/.059)
        for i in range(rows):
            center=u+Y*(h*((i+.5)/rows-.5))+n*.082
            m.plate(center,t*(w*.494),Y*.023-n*.012,TRUFFLE,STEEL)


def access_door(m,u,t,n,w,h,near):
    bar(m,u+Y*(h*.5),t,n,w+.122,h+.096,.111,STUCCO,PLASTER)
    bar(m,u+Y*(h*.5)+n*.058,t,n,w,h,.028,DARK)
    bar(m,u+Y*(h*.5)+n*.079,t,n,w-.076,h-.096,.023,TRUFFLE)
    if near:
        bar(m,u+Y*.078+n*.099,t,n,w-.083,.151,.017,SILL,TRIM)
        lever=u+Y*.941+n*.094-t*w*.369
        m.tube([lever,lever+n*.043],.043,TIN,TRIM,9,True)
        m.tube([lever+n*.042,lever+n*.083,lever+n*.099+t*.107],.016,TIN,TRIM,7,True)
        for k in (.261,1.15,h-.17):
            bar(m,u+Y*k+t*(w*.5-.017)+n*.092,t,n,.027,.095,.021,TIN,TRIM)


def aerial(m,u,near,h):
    m.tube([u-Y*.342,u+Y*h],[.027,.011],TRUFFLE,STEEL,7,True)
    m.tube([u-.231*Y+Z*.116,u+Z*.116+Y*.083],.022,TIN,TRIM,7)
    box(m,u+Z*.122+Y*.148,(.174,.13,.065),IVORY,TRIM)
    if near:
        wire=[u-X*.631-Y*.425-Z*.191,u-X*.627-Y*.491-Z*.069,
              u-X*.534-Y*.517+Z*.051,u-X*.281-Y*.384+Z*.088,
              u-X*.112-Y*.17+Z*.108,u+Z*.116]
        m.tube([u-Z*.276,u+Z*.128],.021,UMBER,STEEL,6)
        m.tube(wire,.009,TRUFFLE,STEEL,6)


def north(near):
    m=Model()
    u,v=1.22,3.96
    gable(m,u*2,v*2,3.153,.408,.606,.49,STUCCO,CLAY,near)
    # South end is the smaller rear window. Service windows oppose one
    # another at the north end. Black weatherstrips and a dark inset frame.
    for s in (-1,1):
        n=X*s
        t=-Z*s
        q=n*u+Z*2.233
        frame(m,q,t,n,1.61,.974,2.039,near,screen=False)
        bar(m,q+Y*1.498+t*.98+n*.093,t,n,.369,1.037,.052,TRUFFLE)
        bar(m,q+Y*1.493+t*.98+n*.129,t,n,.319,.971,.034,TIN*.631,TRIM)
        sconce(m,q+Y*2.391+n*.029,t,n,near)
        if s==1:
            access_door(m,n*u-Z*3.246,t,n,.919,2.21,near)
            access_door(m,n*u-Z*2.134,t,n,.847,2.21,near)
        else:
            frame(m,n*u-Z*1.137,t,n,.811,1.47,1.993,near,screen=False)
        face=Z*s*v
        shutter(m,face+Y*2.721,X*s,Z*s,.263,.227,near)
        security(m,face+Y*2.726+X*(.456*s),Z*s)
        # Stucco-clad utility plinths on the two planted ends.
        for k in [-1,1]:
            point=face+X*(1.116*k)+Z*.652*s-Y*(.053*s*(v+.642))
            box(m,point+Y*.461,(.38,1.184,.431),STUCCO,PLASTER)
            box(m,point+Y*1.062,(.403,.038,.452),IVORY,CAST)
    # Pavement inset under the two windows slopes with the island.
    for s in (-1,1):
        p=X*(s*1.41)-Y*.001
        m.plate(p,X*.223,(Z-Y*.053)*3.965,CLAY,CAST)
    shutter(m,Z*v+Y*1.707,X,Z,1.473,.769,near)
    box(m,Z*(v+.044)+Y*.844,(1.654,1.386,.054),DARK,STEEL)
    ink(m,Z*(v+.076)+Y*.864,1.567,1.242,4,rgb('732c26'),NOTICE)
    frame(m,-Z*v,-X,-Z,.873,1.285,1.961,near,screen=False)
    aerial(m,Z*(v+.583)-X*.236+Y*3.349,near,.557)
    aerial(m,-Z*(v+.513)+X*.15+Y*3.369,near,1.692)
    if near:
        q=Z*(v+.073)+X*.973
        m.tube([q+Y*2.721,q+Y*2.641-X*.073,q+Y*2.491-X*.098,
                q+Y*2.337-X*.036,q+Y*2.321+X*.043,q+Y*2.43+X*.103,q+Y*2.728+X*.063],
                .009,TRUFFLE,STEEL,6)
        box(m,q+Y*.828,(.246,1.184,.124),UMBER,STEEL)
    return m.output()


def solar(near):
    m=Model()
    span=X
    up=norm(Y*.55-Z)
    front=norm(Y+Z*.55)
    o=Y*1.63
    for j in range(8):
        c=o+X*(j-3.5)*1.017
        m.beam(c-up*.963,c+up*.963,1.009,.107,TIN,TRIM,guide=span)
        m.plate(c+front*.06,X*.472,up*.935,rgb('182038'),STEEL)
        if near:
            for k in range(1,7):
                p=c+front*.062+span*(k/7-.5)*.93
                m.plate(p,X*.003,up*.929,TIN,TRIM)
            for k in range(1,13):
                p=c+front*.062+up*(k/13-.5)*1.854
                m.plate(p,X*.466,up*.003,TIN,TRIM)
        if not j%2:
            p=c+span*.486
            m.beam(p-Y*2.3,p,.083,.092,UMBER,STEEL)
            m.beam(p-Y*.648,p+up*.635,.041,.059,SILL,TRIM)
    return m.output()


def rest(near):
    m=Model()
    u,v=3.503,4.827
    gable(m,u*2,v*2,4.42,.392,.993,.691,SUN,rgb('b19165'),near)
    for s in (-1,1):
        n=Z*s
        t=X*s
        c=n*v+Y*2.482
        bar(m,c-t*1.18,t,n,1.58,.399,.066,SILL,TRIM)
        for j in [-1,0,1]:
            bar(m,c-t*(1.18-.496*j)+n*.063,t,n,.46,.336,.066,GLAZE,GLASS)
        shutter(m,c+t*1.906-Y*.481,t,n,1.329,.866,near)
        shutter(m,Y*3.964+n*v,t,n,.171,.247,near)
        for z in (-2.86,2.86):
            p=X*u*s+Z*z
            if s>0:
                shutter(m,p+Y*2.147,-Z*s,X*s,.969,1.123,near)
            else:
                access_door(m,p,-Z*s,X*s,1.037,2.181,near)
                sconce(m,p+Y*2.587-X*.029,-Z*s,X*s,near)
                box(m,p-X*.035+Z*.783,(.105,.257,.219),UMBER,STEEL)
                box(m,p-X*.604,(1.24,.212,2.16),SILL,CAST)
                box(m,p-X*.611+Z*(1.09 if z>0 else -1.09)+Y*.958,(1.279,2.427,.192),SUN,PLASTER)
    for z in [-1.008,1.008]:
        shutter(m,X*u+Z*z+Y*2.12,-Z,X,.661,.86,near)
        c=-X*(u+.023)+Z*z+Y*1.22
        bar(m,c,Z,-X,.666,1.324,.094,SILL,TRIM)
        bar(m,c+Y*.012-X*.089,Z,-X,.557,.763,.052,DARK,STEEL)
        bar(m,c-X*.102-Y*.394,Z,-X,.579,.065,.146,TIN,TRIM)
        m.tube([c-X*.133+Y*.309,c-X*.133+Y*.216],.033,TIN,TRIM,7)
    # Double landing and railed ramp parallel with the road.
    box(m,-X*4.429-Y*.371,(2.136,.837,10.684),SILL,CAST)
    for s in (-1,1):
        box(m,X*1.283*s+Z*6.827-Y*.415,(.24,1.42,4.41),SUN,PLASTER)
    # The ramp meets the path at the low end of each cheek wall.
    p=-5.996*X+Z*2.46
    m.plate(p-.178*Y,X*.738,(Z-Y*.05)*4.84,STUCCO,CAST)
    for a in [-1,1]:
        x=p+X*.711*a
        m.beam(x-Z*4.83+Y*.083,x+Z*4.83-Y*.459,.149,.786,SUN,PLASTER,guide=X)
        posts=[]
        for j in range(7):
            r=x+Z*(j-3)*1.586+Y*(.953-.082*j)
            m.tube([r-Y*.711,r],.022,TRUFFLE,STEEL,7,True)
            posts.append(r)
        a,b=posts[0],posts[-1]
        m.tube([a-Z*.086-Y*.221,a-Z*.086,b+Z*.086,b+Z*.086-Y*.221],
               .032,TRUFFLE,STEEL,8)
    for j in range(3):
        c=X*1.281*(j-1)+Z*9.072-Y*.63
        box(m,c,(1.296,1.25-.143*j,.287),SUN,PLASTER)
    box(m,X*3.908-Y*.084,(.244,1.49,9.769),SUN*.861,PLASTER)
    aerial(m,Z*(v+.617)+X*.573+Y*4.257,near,.846)
    if near:
        q=X*1.419+Z*(v+.291)+Y*4.378
        m.tube([q-Y*.551,q+Y*.079],.028,SILL,TRIM,8)
        m.tube([q,q+.048*Z,q+.074*Z],[.031,.183,.207],IVORY,TRIM,14,True)
        m.tube([q+Z*.082,q+Z*.151],.032,TRUFFLE,STEEL,8,True)
    return m.output()


def build(lib):
    for key,func in [('westRest',rest),('northBooth',north),('northPanels',solar),
                     ('northIsland',lambda near:median(near,1.825,-14.67,13.44,.053))]:
        lib.add(key,56,[func(q) for q in [True,False]])
