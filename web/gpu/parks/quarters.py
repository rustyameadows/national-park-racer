"""Entrance structures, Joshua Tree. See sources.md for the dated references.

The survey frame has metres right, up and back toward the arriving kart.
Low parts follow the finished longitudinal grade. Upper floors, window
tracks and door lintels stay level. The two roof types are intentionally
separate: the raked steel deck at West and the clay tiles at North.
"""
from math import pi,cos,sin
import numpy as np
from craft import Model, X,Y,Z,O,face,norm,cross,rgb
from wawona import box

GLASS=.066
PLASTER=.154
STEEL=.218
TRIM=.298
DECK=.344
CAST=.421
BLOCK=.556
STONE=.58
BLACK_INK=.681
WHITE_INK=.707
NOTICE=.747
BOARD=.814
LIGHT=.888
WHITE=.944
UMBER=rgb('513d32')
BRASS=rgb('947764')
IVORY=rgb('fff5e0')
SAND=rgb('e3c9a2')
TIN=rgb('cec8bf')
SILL=rgb('ac9b81')
MASON=rgb('ab7042')
DARK=rgb('2e2824')
GLAZE=rgb('375763')
ROOF=rgb('726964')
GRADE=.041


def bar(m,c,t,r,w,h,d,color,material=STEEL):
    """A thin oriented member along t. r is its outward normal."""
    u,v,q=t*(w/2),Y*(h/2),r*(d/2)
    for a,b,e in [(u,v,q),(v,q,u),(q,u,v)]:
        m.plate(c+a,b,e,color,material)
        m.plate(c-a,e,b,color*.937,material)


def blockwork(m,c,span,depth,low,high,color=MASON,window=None):
    # A single running bond around the narrow end. Window reveals
    # interrupt the courses, but not the pattern.
    center = c+Y*((low+high)*.5)
    for d,t,w,q in [(Z,X,span,depth),(X,-Z,depth,span),(-Z,-X,span,depth),(-X,Z,depth,span)]:
        o=center+d*q*.5
        cuts=window(w,d) if window else [(0.,w)]
        for a,b in cuts:
            st=[[a,low],[b,low],[b,high],[a,high]]
            m.plate(o+t*((a+b-w)*.5),t*((b-a)*.5),Y*((high-low)*.5),color,BLOCK,st)
            box(m,o+t*((a+b-w)*.5)+Y*((high-low)*.5),
                ((b-a)*abs(t)+.061*abs(d)+Y*.036),color*1.1,CAST)


def triangle(m,xyz,n,tint):
    first=len(m.p)
    for p in xyz:m.point(p,n,tint,STEEL,(0.,0.))
    m.f.append([first,first+1,first+2])


def frame(m,u,t,n,w,lo,hi,near,door=False,front=False,screen=True):
    h=hi-lo
    rail=.041 if not door else .059
    def panel(x,y,z,w,h,d,ink,kind):
        bar(m,u+t*x+Y*y+n*z,t,n,w,h,d,ink,kind)
    # A dark continuous gasket behind the moving half. Its shadow sits
    # clear of the painted reveal, particularly below the white track.
    panel(0,(hi+lo)*.5,.008,w+.119,h+.109,.036,UMBER,STEEL)
    color = TIN
    panel(0,(hi+lo)*.5,.032,w+.102,h+.094,.045,color,TRIM)
    panel(0,(hi+lo)*.5,.058,w+.012,h+.014,.011,DARK,STEEL)
    for side in [-1,1]:
        x=side*w*.25
        panel(x,(lo+hi)*.5,.072+side*.009,w*.5-.023,h-.029,.019,GLAZE,GLASS)
        if near:
            panel(x,(lo+hi)*.5,.076+side*.009,w*.5-.061,h-.078,.017,GLAZE,GLASS)
        panel((w*.5+.019)*side,(hi+lo)*.5,.097,.046,h+.065,.044,color,TRIM)
    panel(0,(hi+lo)*.5,.104,rail,h+.021,.058,color,TRIM)
    for y in (lo-.02,hi+.02):
        panel(0,y,.097,w+.09,rail,.051,color,TRIM)
    if near:
        panel(0,lo-.059,.131,w+.168,.041,.177,color*.837,TRIM)
        panel(0,lo-.08,.215,w+.168,.018,.017,color,TRIM)
        panel(0,lo+.016,.079,w,.009,.071,IVORY,TRIM)
        if not door and not front:
            # Slender sliding lock, channel, pass-through shelf and brackets.
            panel(-.043,lo+.217,.116,.018,.142,.028,BRASS,STEEL)
            panel(-.023,lo+.284,.126,.031,.017,.018,TIN,TRIM)
            panel(w*.133,lo-.095,.148,w*.56,.031,.239,TIN*.846,TRIM)
            for s in [-.16,.391]:
                a=u+t*w*s+Y*(lo-.117)+n*.245
                m.beam(a-n*.158-Y*.14,a,.018,.018,UMBER,STEEL)
        if door:
            panel(-.097,1.146,.127,.026,.344,.096,IVORY,TRIM)
            panel(-.131,.984,.091,.055,.114,.046,BRASS,TRIM)
    if screen:
        top=2.952 if front else 2.67
        if top>hi+.15:
            panel(0,(top+hi+.055)*.5,.041,w+.084,top-hi-.055,.042,TIN,TRIM)
            panel(0,(top+hi+.063)*.5,.069,w,top-hi-.111,.02,SILL,PLASTER)
        if lo>.516 and not front:
            panel(0,(lo+.314)*.5,.019,w+.088,lo-.316,.043,TIN,TRIM)
            panel(0,(lo+.32)*.5,.049,w,lo-.414,.019,SILL,PLASTER)


def sconce(m,p,t,n,near):
    bar(m,p,t,n,.216,.259,.084,DARK)
    a=p+Y*.115+n*.043
    b=p-Y*.07+n*.159
    m.beam(a,b,.224,.035,UMBER,STEEL,guide=t)
    for side in (-1,1):
        start=p+t*.104*side
        points=[start+Y*.119,start+n*.152-Y*.084,start-Y*.123]
        triangle(m,points,t*side,UMBER*.86)
    bar(m,b-.027*Y-.064*n,t,n,.17,.018,.088,IVORY,LIGHT)
    if near:
        for side in (-1,1):
            center=p+t*(.069*side)+Y*.081+n*.059
            m.tube([center,center+n*.012],.006,TIN,TRIM,6,True)


def security(m,p,n):
    m.tube([p,p+n*.052],.059,IVORY,TRIM,12,True)
    m.oval(p+n*.06-Y*.007,(.051,.049,.051),DARK,GLASS,sides=10,segments=5)
    m.oval(p+n*.095-Y*.022,(.019,.019,.019),GLAZE,GLASS,sides=7,segments=4)


def envelope(m,w,d,bottom,h,slope,color):
    """Shed with runoff towards the entry. The canopy pitch is separate."""
    u,v=w*.5,d*.5
    for side in [-1,1]:
        f=lambda z: X*(side*u)+Z*z
        e=[f(-v)+Y*bottom,f(v)+Y*bottom,f(v)+Y*(h-v*slope),f(-v)+Y*(h+v*slope)]
        m.quad(e,X*side,color,PLASTER)
        height=h-side*v*slope
        m.plate(Z*(v*side)+Y*((bottom+height)*.5),X*(u*side),Y*((height-bottom)*.5),color,PLASTER)
    m.plate(Y*h,X*u,(Z-Y*slope)*v,color,PLASTER)


def eave(m,w,d,h,slope,near):
    # Continuous folded edge with a narrow shadow rebate and pale soffit.
    u,v=w*.5,d*.5
    def edge(x,z):return X*x+Z*z+Y*(h-z*slope)
    for side in [-1,1]:
        for x0,z0,x1,z1 in [(-u,v*side,u,v*side),(u*side,-v,u*side,v)]:
            a,b=edge(x0,z0),edge(x1,z1)
            t=norm(cross(Y,b-a))
            m.beam(a,b,.13,.224,UMBER,STEEL,guide=t,chamfer=.055)
            if near:
                m.beam(a+.102*Y,b+.102*Y,.156,.041,ROOF*.76,STEEL,guide=t)
                m.beam(a-.08*Y,b-.08*Y,.145,.015,DARK,STEEL,guide=t)
    m.plate(Y*(h+.066),X*u,(Z-Y*slope)*v,ROOF,DECK)
    m.plate(Y*(h-.094),(Z-Y*slope)*v,X*u,IVORY*.84,PLASTER)


def toll(near):
    m=Model()
    height=3.626
    slope=.092
    width,depth=2.632,4.344
    u,v=width*.5,depth*.5
    envelope(m,width,depth,-.093,height,slope,SAND*1.06)
    box(m,Y*.097,(width+.071,.261,depth+.074),SILL,CAST)
    def aperture(length,n):
        if abs(n[0])>.4:
            width=1.473 if n[0]>0 else 1.288
            mid=length*.5-.375*n[0]
            return [(0,mid-width*.5),(mid+width*.5,length)]
        return [(0.,length)] if n[2]>0 else [(0.,.462),(length-.462,length)]
    blockwork(m,O,width+.064,depth+.064,-.044,1.136,MASON,aperture)
    frame(m,Z*v,X,Z,2.042,1.204,2.491,near,front=True)
    for s in (-1,1):
        extent=1.368 if s>0 else 1.185
        anchor=X*(s*u)+Z*.375
        frame(m,anchor,-Z*s,X*s,extent,.717,2.067,near)
        sconce(m,X*(s*u+.039*s)+Z*1.629+Y*2.214,-Z*s,X*s,near)
    frame(m,-Z*v,-X,-Z,1.664,.252,2.412,near,door=True,screen=False)
    if near:
        sconce(m,-Z*(v+.043)+X*.987+Y*2.717,-X,-Z,True)
        for s in (-1,1):
            security(m,X*u*s-Z*(v-.517)+Y*3.49,X*s)
        security(m,Z*v+Y*3.08,Z)
        a=X*(-u-.049)-Z*(v-.134)
        m.tube([a+Y*.195,a+Y*2.478,a+Y*2.506+Z*.041],.016,UMBER,STEEL,7)
        box(m,a+Y*2.477,(.071,.127,.105),SILL,TRIM)
    eave(m,width+1.329,depth+1.36,height,slope,near)
    return m.output()


def ink(m,o,w,h,slot,color,code=WHITE_INK):
    if isinstance(slot,int) and slot<4:
        left=264+508*slot-223
        top=1771
        width,height=446,94
    elif slot==4:
        left,top,width,height=1466,1500,558,473
    else:
        left,top,width,height=slot[0],slot[1],slot[2],slot[3]
    st=np.asarray([(0.,1.),(1.,1.),(1.,0.),(0.,0.)])*[width,height]+[left,top]
    m.plate(o,X*w*.5,Y*h*.5,color,code,st/2048.)


def clearance(m,o,near):
    w,h=1.846,.578
    box(m,o,(w,h,.039),DARK,STEEL)
    ink(m,o+Z*.023,w-.043,h-.036,0,rgb('ffbe22'),BLACK_INK)
    if near:
        for s in (-1,1):
            p=o+X*(w*.5-.058)*s+Z*.028
            box(m,p,(.018,h-.098,.009),DARK,STEEL)
            m.tube([p+.009*X,p+Z*.019],.016,DARK,STEEL,8,True)
            box(m,o+Y*(h*.5-.052)*s+.028*Z,(w-.121,.016,.01),DARK,STEEL)
        for dx in [-.691,.691]:
            p=o+X*dx
            box(m,p-Z*.041+Y*.161,(.048,.466,.032),UMBER,STEEL)


def steel_deck(near):
    # One shelter spans both booths. Positive Z looks down the approach.
    # The first and last 100 mm are a drip edge beyond the fascia.
    m=Model()
    height=5.888
    pitch=.062
    u,v=8.06,5.824
    def at(x,z):return X*x+Y*(height-pitch*z)+Z*z
    for j,x in enumerate([-7.436,.021,7.618]):
        for s in [-1,1]:
            head=at(x,s*4.72)-Y*.265
            foot=X*x+Z*(s*4.72)
            bottom=foot-Y*(GRADE*foot[2])
            m.beam(bottom-.074*Y,head,.183,.166,UMBER*.797,STEEL,guide=X,chamfer=.056)
            box(m,bottom+Y*.21,(.287,.142,.269),UMBER,STEEL)
            if near:
                box(m,head-Y*.096,(.31,.173,.32),UMBER,STEEL)
                for a in (-1,1):
                    for b in (-1,1):
                        bolt=bottom+.108*X*a+.099*Z*b
                        m.tube([bolt+Y*.255,bolt+Y*.314],.02,TIN,TRIM,6,True)
                c=head-X*.126
                cable=bottom-X*.121
                trace=[c+Y*.073,c-Z*.069,c-Z*.069-.085*Y,cable+Y*.371,
                       cable+Y*.296-X*.094,cable+Y*.241-X*.116,cable-X*.116]
                m.tube(trace,.013,BRASS,TRIM,8)
                if s>0:
                    box(m,cable+.774*Y,(.123,.274,.105),UMBER,STEEL)
                    box(m,cable+.783*Y+Z*.059,(.096,.187,.041),BRASS,STEEL)
                    m.tube([cable+.8*Y+Z*.083,cable+.8*Y+Z*.116],.028,rgb('d63822'),TRIM,12,True)
        def rail(z):return at(x,z)
        m.beam(rail(-v)-Y*.251,rail(v)-Y*.251,.094,.268,UMBER*.867,STEEL,guide=X)
        for gap in (.373,.124):
            m.beam(rail(-v)-Y*gap,rail(v)-Y*gap,.257,.036,UMBER,STEEL,guide=X)
    for z in np.linspace(-v+.19,v-.19,9):
        p=at(0.,z)-Y*.071
        m.beam(p-X*u,p+X*u,.127,.166,UMBER,STEEL,guide=Z,chamfer=.026)
        if near:
            m.beam(p-X*u-Y*.071,p+X*u-Y*.071,.177,.024,UMBER*.84,STEEL,guide=Z)
    if near:
        # Real ribs give the two canopies a serrated silhouette. The darker
        # trapezoidal webs are visible against the sky from the fee lane.
        count=74
        unit=2*u/count
        for k in range(count):
            origin=-u+k*unit
            for (x0,h0),(x1,h1) in zip([(0.,0.),(.29,0.),(.48,.082),(.77,.082)],
                                        [(.29,0.),(.48,.082),(.77,.082),(1.,0.)]):
                x0=origin+x0*unit;x1=origin+x1*unit
                points=[at(x,z)+Y*y for x,z,y in [(x0,-v,h0),(x1,-v,h1),(x1,v,h1),(x0,v,h0)]]
                n=norm(cross(points[2]-points[0],points[1]-points[0]))
                m.quad(points,n,TIN*(.736+.77*h0),DECK)
        for j in range(4):
            for side in (-1,1):
                lamp=at(-5.86+3.98*j,side*2.834)-Y*.202
                box(m,lamp,(.69,.071,.201),DARK,STEEL)
                box(m,lamp-Y*.044,(.62,.024,.143),TIN,LIGHT)
    else:
        m.plate(at(0.,0.)+Y*.06,X*u,(Z-Y*pitch)*v,TIN*.73,DECK)
    for j in range(3):
        c=at(0.,-3.59+3.59*j)+Y*.146
        m.plate(c,(Z-Y*pitch)*1.742,X*(u-.283),rgb('2e3945'),DECK)
        if near:
            for r in (-1,1):
                p=c+(Z-Y*pitch)*r*1.737
                box(m,p,(2*u-.55,.068,.046),DARK,STEEL)
            for x in np.linspace(-u+.283,u-.283,13):
                a=c+X*x
                b=(Z-Y*pitch)*1.74
                m.beam(a-b,a+b,.028,.059,ROOF,STEEL,guide=X)
    for x in (-2.401,5.117):
        clearance(m,at(x,v)-Y*.319+Z*.011,near)
    return m.output()


def access(near,right):
    m=Model()
    blockwork(m,O,2.57,.397,.06,1.897,rgb('925632'))
    box(m,Y*1.904,(2.619,.054,.434),MASON,CAST)
    box(m,Y*1.089+Z*.237,(1.889,1.496,.047),DARK,STEEL)
    ink(m,Y*1.089+Z*.264,1.878,1.484,4,IVORY,NOTICE)
    if near:
        for s in (-1,1):
            for t in (-1,1):
                p=Y*(1.089+s*.694)+Z*.267+X*(.894*t)
                m.tube([p,p+Z*.014],.014,BRASS,STEEL,8,True)
    if right:
        sign=rgb('752330')
        p=Y*2.294
        box(m,p,(1.97,.557,.049),TIN,TRIM)
        box(m,p+.032*Z,(1.945,.531,.019),sign,STEEL)
        for s in [-1,1]:
            box(m,p+X*(.668*s)-.05*Z-.197*Y,(.049,.414,.068),UMBER,STEEL)
            ink(m,p+.095*Y+s*.468*X+.044*Z,.874,.206,1 if s<0 else 2,sign)
            ink(m,p-.129*Y+s*.341*X+.044*Z,.447,.173,3,sign)
            q=p+X*(s*.804)-.141*Y+Z*.044
            d=norm(X*s-Y);e=norm(X*s+Y)
            m.plate(q-d*.032,e*.027,d*.071,IVORY,TRIM)
            tri=[q+d*.077,q-d*.032+e*.074,q-d*.032-e*.074]
            triangle(m,tri,Z,IVORY)
    return m.output()


def delineator(near):
    m=Model()
    count=16 if near else 7
    m.tube([Y*i for i in (-.063,.013,.046,.071)],[.117,.117,.076,.049],DARK,STEEL,count,True)
    m.tube([.067*Y,.979*Y],[.044,.038],IVORY,WHITE,count,True)
    for y in (.659,.788,.911):
        m.tube([Y*y,Y*(y+.049)],.0445,TIN*.827,TRIM,count)
    if near:
        m.tube([Y*.963,Y*.99],[.042,.035],IVORY,WHITE,count,True)
        for i in range(3):
            a=face(i*2*pi/3)*.083
            m.tube([a+Y*.021,a+Y*.038],.012,TIN,STEEL,6,True)
    return m.output()


def median(near,radius,lo,hi,grade=GRADE):
    """Rounded curb from back (lo) to nose (hi) along the Z axis."""
    m=Model()
    count=24 if near else 10
    def path(width):
        seg=count//2+1
        return [X*(cos(t)*width)+Z*(v+sin(t)*width)
                for offset,v in ((0.,hi-radius),(pi,lo+radius))
                for t in np.linspace(offset,offset+pi,seg)]
    def seat(p,h):
        return p+Y*(h-grade*p[2])
    def cap(verts,h,color):
        start=len(m.p)
        n=norm(Y+grade*Z)
        for p in verts:m.point(seat(p,h),n,color,.464,(0.,0.))
        m.f.extend([[start,start+i+1,start+i] for i in range(1,len(verts)-1)])
    def border(a,h1,b,h2,color):
        x,z=path(a),path(b)
        for i in range(len(x)):
            p=[seat(x[i-1],h1),seat(z[i-1],h2),seat(z[i],h2),seat(x[i],h1)]
            m.quad(p,norm(cross(p[1]-p[0],p[3]-p[0])),color,CAST)
    cap(path(radius-.183),.125,rgb('b58f67'))
    border(radius,-.084,radius-.015,.128,TIN*.94)
    border(radius-.015,.128,radius-.046,.158,IVORY*.898)
    border(radius-.046,.158,radius-.18,.158,TIN*1.047)
    border(radius-.18,.158,radius-.2,.123,TIN*.841)
    if near:
        for s in (-1,1):
            for v in np.arange(lo+radius+1.3,hi-radius,2.61):
                c=seat(Z*v,.1585)+X*((radius-.114)*s)
                m.plate(c,X*.073,Z*.004,SILL*.785,CAST)
                a=seat(Z*v,.025)+X*((radius-.001)*s)
                m.plate(a,Y*.07,Z*.006,BRASS,CAST)
    return m.output()


def service(near):
    """Small support building beyond the staff bays, by the flagpole."""
    m=Model()
    height=3.58
    envelope(m,5.64,10.38,-.35,height,.056,SAND)
    blockwork(m,O,5.7,10.436,-.37,.922)
    for z in (-2.08,3.141):
        frame(m,X*2.84+Z*z,-Z,X,1.683,1.146,2.341,near)
        sconce(m,X*2.849+Z*(z-1.278)+Y*2.366,-Z,X,near)
    frame(m,Z*5.251+X*.484,X,Z,1.22,.173,2.384,near,door=True,screen=False)
    frame(m,-Z*5.19,-X,-Z,2.38,1.22,2.433,near)
    for z in (-4.,-1.,2.3):
        frame(m,-X*2.824+Z*z,Z,-X,1.18,1.336,2.34,near,screen=False)
    eave(m,7.722,11.858,height,.056,near)
    return m.output()


def flagstaff(near):
    m=Model()
    sides=16 if near else 8
    m.tube([-.18*Y,.154*Y,.192*Y],[.373,.373,.336],SILL,CAST,sides,True)
    m.tube([Y*.192,Y*.258,Y*.32],[.223,.189,.088],TIN,TRIM,sides,True)
    m.tube([.317*Y,Y*9.12],[.093,.051],IVORY,TRIM,sides,True)
    m.tube([Y*y for y in (9.074,9.122,9.19,9.254,9.316)],[.087,.065,.096,.085,.028],
           rgb('b9914e'),TRIM,sides,True)
    if near:
        for s in (-1,1):
            m.tube([Y*1.202+X*.129+Z*(s*.021),Y*9.096+X*.073+Z*(s*.021)],.0068,SAND,CAST,6)
            m.tube([Y*1.207+X*.056,Y*(1.207+s*.116)+X*.153],.015,TIN,TRIM,6)
        for i in range(5):
            m.tube([Y*(1.163+.019*i)+X*.096,Y*(1.19+.019*i)+X*.138],.011,SAND,TRIM,5)
    # A pinned hoist and a free, hemmed fly. Geometry and shading use
    # the same parameterization at both viewing distances.
    cols,rows=(32,15) if near else (13,5)
    for j in range(rows+1):
        for i in range(cols+1):
            u,v=i/cols,j/rows
            p=X*(.09+u*2.746)+Y*(8.931-1.524*v)
            m.point(p,Z,IVORY,.633,(u,v))
            if i and j:
                k=len(m.p)-1
                m.f.extend([[k-cols-2,k-1,k],[k-cols-2,k,k-cols-1]])
    return m.output()


def build(lib):
    for key,fn in [('stationFlag',flagstaff),('westTandem',toll),('westSteel',steel_deck),
                   ('westKiosk',lambda n:access(n,False)),('westOpen',lambda n:access(n,True)),
                   ('westMedian',lambda n:median(n,1.72,-25.73,46.62)),
                   ('westSecond',lambda n:median(n,1.72,-22.45,46.62)),
                   ('westOuter',lambda n:median(n,.562,-16.438,26.67)),
                   ('westOffices',service),('westBollard',delineator)]:
        lib.add(key,56,[fn(n) for n in (True,False)])
