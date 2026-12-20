"""Campground loop structures. Roof and ground heights in campgrounds.md.

Origin for each comfort station is below the ridge midpoint. The two
south-facing doors of 11 are on the positive Z face. The short three
door variant faces back towards the opposite side of the campground.
"""
from math import pi, cos, sin
from craft import Model, O, X, Y, Z, rgb, norm
from wawona import box
from quarters import STEEL, TRIM, CAST, BOARD, TIN, DARK, IVORY, bar, triangle
from campgrounds import rail, screw
from facilities import opening, light, visitor, tap
from desks import arrow
from blackrock_signs import timber, short_lines

STAIN=rgb('6d4431')
TRUSS=rgb('8c694b')
DRAIN=rgb('5a473b')
DUST=rgb('d6bb8e')
SLAB=rgb('aca092')
TILE=rgb('936552')
DARKEN=rgb('443227')
HONOR=rgb('72412b')
RUST=rgb('954734')
BLUE=rgb('3b79a5')
RUBBER=rgb('362c29')


def roof(m,span,depth,h,near,tiled):
    cover=TILE if tiled else rgb('885f45')
    for sign in [-1,1]:
        t=sign*X
        v=norm(sign*Z-Y/3)
        n=norm(Y+Z*sign/3)
        apex=Y*(h-.049)
        length=depth*.5/.948683
        center=apex+v*length*.5
        m.plate(center,-t*span*.5,v*length*.5,cover,STEEL)
        m.plate(center-Y*.142,t*span*.5,v*length*.5,TRUSS,BOARD)
        eave=apex+v*length
        rail(m,eave-Y*.077,span,.162,.059,DRAIN,BOARD)
        for edge in [-1,1]:
            a=apex+t*edge*(.5*span-.031)
            m.beam(a-Y*.058,a+v*(length+.033)-Y*.058,.075,.172,STAIN,BOARD,guide=t)
            if near:
                m.beam(a+n*.021,a+v*(length+.052)+n*.021,.093,.029,DRAIN,TRIM,guide=t)
        if near:
            # Ribbed clay pan tiles on the short roof, a finer shingled
            # texture and lapped courses over the older horizontal siding.
            count=round(span/(.204 if tiled else .51))
            for i in range(1,count):
                p=apex+t*span*(i/count-.5)
                if tiled:
                    m.tube([p,p+v*(length+.022)],.042,cover*(1.+.064*sin(7.8*i)),CAST,6,True)
                else:
                    m.plate(p+v*length*.5+n*.002,t*.003,v*length*.5,STAIN*.859,STEEL)
            count=round(length/(.387 if tiled else .187))
            for i in range(1,count):
                p=apex+v*(length*i/count)
                m.plate(p+.003*n,-t*(span*.499),v*.007,DRAIN,STEEL)
                if not tiled:
                    m.plate(p+.004*n-v*.012,-t*(span*.499),v*.005,cover*1.273,STEEL)
            for i in range(1,round(span/.59)):
                p=eave+t*(span*(i/round(span/.59)-.5))-Y*.166
                m.beam(p,p-v*1.42,.071,.114,DRAIN,BOARD,guide=X)
            rail(m,eave+Z*sign*.034-.009*Y,span,.038,.055,TIN*.674,TRIM)
    if near:
        # Ridges have a slight shingle overlap.
        count=round(span/.418)
        for j in range(count):
            a=Y*(h-.077)+X*span*(j/count-.5)
            m.tube([a,a+X*(span/count+.023)],[.071,.078],cover*1.073,CAST,9,True)
    else:
        m.tube([Y*(h-.075)+X*s*.5*span for s in [-1,1]],.078,cover,CAST,6,True)
    for x,z in [(-span*.207,.836),(span*.211,.718),(span*.033,-1.42)]:
        p=X*x+Z*z+Y*(h-abs(z)/3.)
        m.tube([p-.109*Y,p+.108*Y,p+.114*Y,p+.197*Y],[.109,.074,.105,.091],TIN*.736,STEEL,9 if near else 5,True)
        if near:
            m.tube([p+.183*Y,p+.194*Y,p+.22*Y],[.143,.147,.049],TIN,STEEL,9,True)
            m.tube([p-.131*Y,p+.026*Y],[.254,.116],DRAIN,CAST,8,True)


def comfort(near,kind):
    span,depth,h,color={
        11:(13.,9.56,3.84,DUST),13:(9.21,9.52,4.05,rgb('c39773')),
        14:(13.04,9.55,3.73,rgb('c9a77d')),15:(12.37,9.56,4.04,rgb('bd8861'))
    }[kind]
    m=Model()
    short=kind==13
    horizontal=kind in (11,14)
    width=span-1.04
    end=width*.5
    z=3.289
    high=h-z/3.-.16
    roof(m,span,depth,h,near,short)
    skin=BOARD if horizontal else .164
    box(m,Y*(high*.5-.118),(width,high+.236,z*2),color,skin)
    box(m,Y*(-.229)+Z*.167,(width+1.32,.512,2*z+1.73),SLAB,CAST)
    for s in [-1,1]:
        n=X*s
        t=-Z*s
        p=end*n
        triangle(m,[p-t*z+Y*high,p+t*z+Y*high,p+Y*(h-.14)],n,color)
        if near:
            if horizontal:
                for i in range(1,round((h-.152)/.135)):
                    height=i*.135
                    run=min(z,(h-.164-height)*3)
                    if run<.018:continue
                    m.plate(p+n*.006+Y*height,t*run,Y*.0035,color*.553,BOARD)
                    m.plate(p+n*.006+Y*(height+.008),t*run,Y*.004,color*1.16,BOARD)
            for u in [-z,0,z]:
                rise=h-abs(u)/3.-.19
                bar(m,p+t*u+Y*(rise*.5),t,n,.133,rise,.085,TRUSS,BOARD)
        if kind==11 and s==-1:
            # Looking east from table 2, two steel leaves share one
            # deep recess. The actual visitor doors are on the long side.
            opening(m,p+Y*.029+n*.061,t,n,1.547,2.137,STAIN,near)
            bar(m,p+n*.102+Y*1.061-t*.383,t,n,.737,2.082,.059,rgb('3e302f'),STEEL)
            bar(m,p+n*.102+Y*1.061+t*.381,t,n,.747,2.081,.059,rgb('958571'),STEEL)
            bar(m,p+n*.11+Y*2.199,t,n,1.816,.077,.188,DARKEN,STEEL)
            bar(m,p+n*.097+Y*2.741,t,n,.46,.282,.056,DRAIN,TRIM)
            if near:
                for i in range(6):
                    bar(m,p+n*.128+Y*(2.634+.042*i),t,n,.42,.015,.016,STAIN,STEEL)
                for u in [-1,1]:
                    bar(m,p+n*.164+Y*1.08+t*(u*.074),t,n,.033,.141,.059,TIN,STEEL)
                bar(m,p+n*.68+Y*.172-t*1.154,t,n,.403,.344,.802,SLAB,CAST)
        elif kind==15 and s==1:
            opening(m,p+Y*.031,t,n,1.127,2.064,DARKEN,near)
            light(m,p+Y*2.711,t,n,.451,.281,near,True)
            bar(m,p+n*.08+Y*2.371,t,n,.145,.191,.077,TIN,TRIM)
        else:
            for u in [-.949,.949]:
                a=p+t*u+Y*1.956
                light(m,a,t,n,1.202,.721,near,opaque=kind==13)
                bar(m,a+n*.063,t,n,.029,.715,.034,TIN*.88,TRIM)
        n=Z*s
        t=X*s
        p=n*z
        if near:
            if horizontal:
                for i in range(1,round(high/.135)):
                    a=p+Y*(i*.135)+n*.003
                    m.plate(a,t*end,Y*.0031,color*.503,BOARD)
                    m.plate(a+Y*.008,t*end,Y*.004,color*1.167,BOARD)
            for u in [-end,-end*.72,0,end*.74,end]:
                bar(m,p+t*u+Y*high*.5,t,n,.146,high,.108,TRUSS,BOARD)
            bar(m,p+Y*.113,t,n,width,.148,.04,DRAIN,CAST)
            bar(m,p+Y*(high-.072),t,n,width,.128,.108,STAIN,BOARD)
        if s==1:
            offsets=[-2.308,0,2.308] if short else [-2.478,2.559]
            for i,u in enumerate(offsets):
                at=p+X*u+Y*.032+Z*.017
                opening(m,at,X,Z,.947,2.098,DARKEN,near)
                if near:
                    badge=at+Y*1.53+.052*Z
                    badge+=X*(.698*(-1 if not i else 1)) if not short else O
                    rail(m,badge,.264,.265,.02,IVORY,TRIM)
                    m.plate(badge+.012*Z,.12*X,.12*Y,DARKEN,STEEL)
                    visitor(m,badge+.016*Z,X,Z,.848,i==0)
                    bar(m,at+Y*2.226+Z*.073,X,Z,.372,.082,.102,TIN,TRIM)
                    m.plate(at+Y*2.22+Z*.125,.151*X,.023*Y,IVORY,STEEL)
            if not short:
                for u in [-4.746,-1.11,.995,4.53]:
                    light(m,p+X*u+Y*1.937,t,n,1.142,.601,near)
        else:
            opening(m,p+t*.02+Y*.032+.086*n,t,n,1.014,2.117,STAIN,near)
            for u in [-end*.598,end*.598]:
                light(m,p+t*u+Y*1.937,t,n,1.531,.618,near,opaque=True)
        if near:
            for u in [-end+.172,end-.172]:
                # Elbows turn the corners below the barge boards.
                a=p+t*u+n*.096
                m.tube([a+n*.179+Y*.133,a+.217*Y,a+Y*(high-.309),
                    a+Y*(high-.181)+n*.063,a+Y*(high-.551)+n*1.324,a+Y*(high-.391)+n*1.376],
                    .057,TIN*.733,STEEL,8,True)
    return m.output()


def log_stop(near):
    # Flat cut, one pale end, sun checks and two pins. Bury a little
    # more than a quarter of the log in the shoulder.
    m=Model()
    n=18 if near else 8
    p=Y*.069
    bark=rgb('9f7143')
    m.tube([p+t*X for t in (-1.345,1.345)],.149,bark,BOARD,n,True)
    if near:
        for sign in [-1,1]:
            q=p+sign*1.347*X
            m.tube([q-X*.0009,q+X*.0009],.116,rgb('c69864'),CAST,n,True)
            for r in (.042,.059,.102):
                end=q+X*sign*.0013
                m.tube([end+Y*cos(i*pi/9)*r+Z*sin(i*pi/9)*r for i in range(19)],.0028,bark,TRIM,4)
            screw(m,p+Y*.151+sign*1.057*X,Y,.018)
        for i,(a,u,w) in enumerate([(2,-.9,.44),(0,-.32,.56),(.7,.97,.253),(1.33,.394,.231),(-.78,-1.17,.141)]):
            d=Z*cos(a)+Y*sin(a)
            b=p+d*.148+u*X
            m.tube([b-w*X,b+.02*X,b+w*X],[.001,.006,.001],STAIN,BOARD,3)
    return m.output()


def spray(near,red):
    m=Model()
    dye=RUST if red else BLUE
    sign=1 if red else -1
    n=12 if near else 7
    box(m,Y*.086,(.433,.182,.393),dye,TRIM)
    m.tube([Y*y for y in (.153,.205,.215,1.593,1.796,1.83,2.025,2.051)],
           [.092,.092,.051,.048,.056,.081,.081,.066],dye,STEEL,n,True)
    m.tube([Y*1.922,Y*1.918-X*.133*sign,Y*1.787-X*.231*sign,
            Y*1.219-X*.256*sign,Y*.871-X*.203*sign,Y*.692-X*.106*sign],
            .023,RUBBER,TRIM,n)
    if near:
        tap(m,Y*.717,Z,X,True)
        for y in [.337,.391,1.813]:
            m.tube([Y*y,Y*(y+.041)],.057,TIN,TRIM,n)
        for i in range(14):
            a=Y*(1.795+.019*i)
            m.plate(a+.081*Z,.038*X,.004*Y,DARK,STEEL)
        for u in [-.148,.148]:
            for v in [-.124,.124]:screw(m,u*X+v*Z+.176*Y,Y,.014)
    if red:
        q=X*.616
        for s in [-1,1]:
            p=q-X*.239*s
            m.tube([p-Y*.07,p+Y*.905],.027,DRAIN,TRIM,n,True)
        rail(m,q+.713*Y,.469,.401,.032,STAIN,TRIM)
        m.plate(q+.713*Y+Z*.018,.208*X,.173*Y,IVORY,STEEL)
        if near:short_lines(m,q-.178*X+.827*Y+Z*.021,.379,.238,10,DRAIN)
    return m.output()


def console(near):
    m=Model()
    box(m,Y*.45,(.484,.921,.413),TIN,STEEL)
    box(m,Y*.923,(.51,.048,.436),DRAIN,TRIM)
    rail(m,Y*.695+Z*.215,.396,.297,.043,STAIN,BOARD)
    if near:
        m.plate(Y*.695+Z*.24,X*.179,Y*.126,IVORY,STEEL)
        short_lines(m,-X*.157+Y*.778+Z*.242,.325,.167,8,RUBBER)
    for s in [-1,1]:
        a=X*.312*s+Z*.294
        m.tube([a+Y*y for y in [.005,.052,.561,.571,.603,.62]],
               [.135,.153,.171,.18,.179,.136],rgb('838888'),STEEL,15 if near else 8,True)
        if near:
            m.tube([a+Y*.612,a+Y*.626],.133,DARK,STEEL,15,True)
            for j in range(10):
                d=X*sin(j*pi/5)+Z*cos(j*pi/5)
                m.tube([a+.148*d+.034*Y,a+.172*d+.536*Y],.004,TIN,STEEL,5)
    return m.output()


def concrete(near):
    m=Model()
    box(m,-Y*.139,(1.,.277,1.38),SLAB,CAST)
    if near:
        for s in [-1,1]:
            box(m,Z*s*.663-Y*.054,(1.001,.127,.066),SLAB*1.147,CAST)
            for j in range(4):
                p=Z*s*.691+X*(j*.244-.342)-Y*.086
                m.plate(p+Z*s*.007,X*.034,Y*.029,SLAB*.811,CAST)
    return m.output()


def branch(near):
    m=Model()
    timber(m,O,.083,.081,1.413,STAIN,near)
    # White picnic symbol on brown, a separate red-brown arrow below.
    for i,tone in enumerate([rgb('54382b'),rgb('8d4029')]):
        p=Y*(1.292-.364*i)+Z*.052
        n=6 if near else 2
        edge=[]
        for j,(a,b) in enumerate([(1,1),(-1,1),(-1,-1),(1,-1)]):
            for s in range(n+1):
                z=(j+s/n)*pi*.5
                d=X*cos(z)+Y*sin(z)
                c=p+X*a*.11+Y*b*.111
                edge.append((c+d*.066,c+d*.054))
        for j,(u,v) in enumerate(edge):
            a,b=edge[j-1]
            triangle(m,[b,v,p],Z,tone)
            m.quad([a,u,v,b],Z,IVORY,STEEL)
            m.quad([a-Z*.014,u-Z*.014,u,a],norm((u+a)*.5-p),TIN,TRIM)
            triangle(m,[u-Z*.014,a-Z*.014,p-Z*.014],-Z,tone)
        if near:
            for k in [-1,1]:screw(m,p+Y*k*.146,r=.003)
        if i==1:arrow(m,p+.003*Z,X,.241,.184)
        else:
            m.plate(p+.002*Z+.083*Y,X*.087,Y*.01,IVORY,STEEL)
            m.plate(p+.002*Z-.013*Y,X*.124,Y*.009,IVORY,STEEL)
            for s in [-1,1]:
                m.plate(p+.002*Z+X*s*.055,X*.011+Y*.004*s,Y*.096-X*s*.028,IVORY,STEEL)
    return m.output()


def hosebib(near,post=False):
    m=Model()
    if post:
        timber(m,O,.114,.103,1.066,rgb('6697a5'),near)
        if near:
            box(m,Y*1.066,(.121,.013,.115),TIN,TRIM)
            for i in range(5):
                m.plate(Y*(.633+.064*i)+Z*.053,.023*X,.009*Y,IVORY,STEEL)
    else:
        m.tube([Y*y for y in (-.198,.16,.178,.857,.874,.967)],
               [.051,.052,.038,.038,.048,.048],DRAIN,STEEL,10,True)
        tap(m,Y*.886,Z,X,near)
        box(m,Z*.286,(.567,.07,.782),SLAB,CAST)
        box(m,Z*.308+.037*Y,(.419,.031,.547),RUBBER,CAST)
        if near:
            for i in range(11):
                rail(m,Z*(.074+i*.047)+.063*Y,.441,.022,.021,TIN*.68,STEEL)
    return m.output()


def picnic(near):
    """Pale cast-concrete three-board top and two shorter seat slabs.

    The distinctive C-shaped legs are visible below both ends. The
    seat cantilevers from the inner leg, leaving daylight at its toe.
    """
    m=Model()
    sand=rgb('ebd2bc')
    leg=rgb('c2a48e')
    if near:
        for i in range(-1,2):
            rail(m,Y*.717+Z*(i*.267),2.191,.086,.263,sand*(1-.031*abs(i)))
            for j in (-1,1):
                screw(m,X*(.583*j)+Y*.76+Z*(i*.267),Y,.007)
    else:
        box(m,Y*.715,(2.19,.087,.791),sand,CAST)
    for t in (-1,1):
        if near:rail(m,Y*.38+Z*t*.665,1.894,.078,.297,sand*.989)
        else:box(m,Y*.38+Z*t*.665,(1.894,.078,.297),sand,CAST)
        a=X*t*.584
        box(m,a-Y*.035,(.144,.177,.699),leg*.792,CAST)
        if near:rail(m,a+Y*.644,.154,.065,.742,leg*.889)
        for side in (-1,1):
            n=Z*side
            if near:
                m.beam(a+n*.266-.045*Y,a+n*.217+Y*.659,.133,.112,leg,CAST,guide=X)
                # The support curves up to the outside edge of the seat.
                for j,(u,v,h,g) in enumerate([(.251,.045,.545,.282),(.536,.275,.735,.331)]):
                    l=a+n*u+Y*v
                    r=a+n*h+Y*g
                    m.beam(l,r,.13,.119-j*.025,leg*.934,CAST,guide=X)
                screw(m,a+X*t*.068+Y*.291+n*.568,X*t,.012)
            else:
                box(m,a+.286*Y+n*.238,(.133,.777,.116),leg,CAST)
                m.beam(a+n*.244+.023*Y,a+n*.65+.326*Y,.13,.114,leg,CAST,guide=X)
    return m.output()


def build(lib):
    lib.add("pitchLog",56,[log_stop(n) for n in (True,False)])
    for kind in [11,13,14,15]:
        lib.add('stationRoom'+str(kind),56,[comfort(n,kind) for n in (True,False)])
    for name,fn in [('Red',lambda n:spray(n,True)),('Blue',lambda n:spray(n,False)),('Cabinet',console),
                    ('SandTable',picnic),('Cement',concrete),('Picnic',branch),('Spout',hosebib),('BlueTop',lambda n:hosebib(n,True))]:
        lib.add('pitch'+name,56,[fn(n) for n in (True,False)])
