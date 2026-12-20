"""The small concrete vault and the information point at Intersection Rock.

Horizontal X right, Z toward parking. The two vent caps independently
constrain the end wall, and the pitch comes from the surveyed roof.
See sources.md for the photographs of the phone before and after renewal.
"""
from math import sin, cos, pi
from craft import Model, O, X, Y, Z, rgb, norm
from wawona import box
from quarters import STEEL, TRIM, BOARD, CAST, TIN, SILL, IVORY, DARK, bar, ink
from gables import access_door, shutter
from waysides import slot, PAPER, LEAF, STAIN, FRAME, RED
from lettershop import LETTERS, contours

WALL=rgb('aba08e')
ROOF=rgb('847869')
PIPE=rgb('302a28')
BLUE=rgb('0e438e')
YELLOW=rgb('ffbf05')
SIGN=rgb('be160e')


def hatch(m,at,near):
    dark=rgb('211e1b')
    for y in (.236,-.115):
        p=at+Y*y
        box(m,p,(.263,.324,.031),DARK,STEEL)
        m.plate(p+.016*Z,X*.12,Y*.149,IVORY,STEEL)
        m.plate(p+.017*Z,X*.111,Y*.14,dark,STEEL)
        if not near:continue
        w=p+.019*Z
        z=w+.089*Y
        m.tube([z,z+Z*.004],.023,IVORY,STEEL,9,True)
        if y>0:
            # Access figure in the upper panel.
            m.tube([w+Y*.052,w-.046*X-.008*Y,w+.037*X-.016*Y,w+.074*X-.068*Y],
                   .012,IVORY,STEEL,5)
            ring=[w+X*(.06*cos(.87+i*.44)-.021)+Y*(.06*sin(.87+i*.44)-.045) for i in range(12)]
            m.tube(ring,.011,IVORY,STEEL,5)
        else:
            box(m,w+Y*.012,(.056,.094,.006),IVORY,STEEL)
            for s in [-1,1]:
                box(m,w+X*s*.017-Y*.062,(.021,.101,.005),IVORY,STEEL)
                m.tube([w+Y*.052+X*s*.027,w-Y*.027+X*s*.053],.009,IVORY,STEEL,5)


def vault(near):
    m=Model()
    # A shallow recessed porch. Roof rises 24 cm per metre of run.
    ridge=2.766
    eave=ridge-2.33*.243
    box(m,-Y*.173+Z*.177,(4.96,.337,4.09),rgb('c9c0b3'),CAST)
    box(m,Y*(eave-.084)*.5-Z*.314,(4.61,eave+.084,2.595),WALL,CAST)
    for k in (-1,1):
        side=X*k
        box(m,side*2.24+Y*eave*.5+Z*1.338,(.136,eave,.764),WALL,CAST)
        access_door(m,X*(k*1.467)+Z*.984,X,Z,.986,2.094,near)
        hatch(m,X*(k*.539)+Z*1.016+Y*1.272,near)
        if near:
            for j in range(7):
                box(m,X*(k*1.467)+Y*(.315+.023*j)+Z*1.081,(.568,.014,.009),PIPE,STEEL)
        for z in (-.827,.537):
            shutter(m,side*2.305+Y*1.856+Z*z,-Z*k,side,.781,.254,near)
        # Triangular end above the two steel doors, cast canopy, flashing and skylights.
        m.quad([Z*k*1.624-X*2.31+Y*eave,Z*k*1.624+X*2.31+Y*eave,
                Z*k*1.624+X*.001+Y*ridge,Z*k*1.624-X*.001+Y*ridge],Z*k,WALL,CAST)
        from_top=side-Y*.243
        up=norm(Y+side*.243)
        top=Y*ridge
        toe=top+from_top*2.694
        m.beam(top,toe,3.991,.133,ROOF,CAST,guide=Z,chamfer=.022)
        m.beam(toe-Z*2.,toe+Z*2.,.074,.127,ROOF*.92,STEEL,guide=X)
        for z in (-1.993,1.993):
            m.beam(top+Z*z,toe+Z*z,.06,.126,ROOF*1.09,CAST,guide=Z)
        p=top+from_top*1.281+Z*.297+up*.085
        m.plate(p,from_top*.598,Z*(-.504*k),TIN,TRIM)
        m.plate(p+.012*up,from_top*.546,Z*(-.458*k),rgb('a3b1b2'),TRIM)
        # Paired vents. Black ducts with a lighter screen and a metal rain cap.
        a=side*1.762-Z*1.327
        seg=16 if near else 8
        m.tube([a+Y*h for h in [2.11,3.139,3.162]],[.168,.168,.182],PIPE,STEEL,seg,True)
        m.tube([a+Y*3.16,a+Y*3.47],.153,rgb('666560'),STEEL,seg,True)
        for j in range(4):
            p=a+X*.158*cos(j*pi*.5)+Z*.158*sin(j*pi*.5)
            m.tube([p+Y*3.154,p+Y*3.48],.015,PIPE,STEEL,5)
        m.tube([a+Y*h for h in [3.46,3.487,3.537]],[.214,.214,.102],PIPE,TRIM,seg,True)
    return m.output()


def type_line(m,o,text,w,h):
    # Enamel sign. Build white strokes on the plate at their actual size.
    step=w/(len(text)*1.31-.31)
    for i,ch in enumerate(text):
        for path in contours(LETTERS[ch]):
            path=list(path)
            pts=[o+X*(step*(i*1.31+pt.real*.1)-w*.5)+Y*(.5-pt.imag/14)*h for pt in path]
            for a,b in zip(pts,pts[1:]):
                d=b-a
                t=X*d[1]-Y*d[0]
                if abs(d[0])+abs(d[1])>.00003:
                    m.plate((a+b)*.5,d*.551,norm(-t)*h*.078,IVORY,STEEL)


def phone(near):
    m=Model()
    seg=14 if near else 7
    box(m,-Y*.084,(.369,.238,.382),WALL,CAST)
    m.tube([Y*y for y in [-.08,.141,.169,2.759]],[.096,.096,.061,.061],BLUE,STEEL,seg,True)
    case=Y*1.115+.137*Z
    box(m,case,(.357,.504,.175),YELLOW,STEEL)
    box(m,case+Z*.108,(.313,.443,.066),YELLOW*.914,STEEL)
    box(m,case+Z*.144,(.291,.412,.012),YELLOW*1.136,STEEL)
    box(m,case+Y*.252,(.389,.03,.212),YELLOW*1.02,STEEL)
    if near:
        box(m,case+.163*X+.132*Z,(.025,.147,.042),PIPE,TRIM)
        for y in [-.171,.168]:
            a=case-.156*X+Y*y+.137*Z
            m.tube([a-.037*Y,a+.037*Y],.011,TIN,TRIM,7,True)
    sign=Y*2.366+.098*Z
    box(m,sign,(.336,.467,.046),SIGN,STEEL)
    p=sign+.024*Z
    # Curved white receiver and the arrow down toward the yellow box.
    grip=[p+Y*(.101+.075*sin(a))+X*(.047-.078*cos(a)) for a in [-1.23,-1.,-.689,-.312,.0,.332,.711,1.041,1.21]]
    m.tube(grip,[.019,.019,.012,.011,.01,.011,.012,.019,.019],IVORY,STEEL,6,True)
    m.plate(p-Y*.136,X*.022,Y*.029,IVORY,STEEL)
    m.quad([p-Y*.143-X*.063,p-Y*.194-X*.001,p-Y*.194+X*.001,p-Y*.143+X*.063],Z,IVORY,STEEL)
    if near:
        type_line(m,p+.002*Z-.008*Y,'EMERGENCY',.283,.042)
        type_line(m,p+.002*Z-.071*Y,'PHONE',.214,.047)
    m.tube([Y*2.74,Y*2.967],.049,FRAME,STEEL,seg,True)
    m.tube([Y*2.962,Y*3.125,Y*3.143],[.03,.021,.005],IVORY,TRIM,seg,True)
    a=norm(Y+.589*Z)
    t=norm(Z-.589*Y)
    b=Y*2.831
    m.plate(b,X*.296,t*.182,FRAME,STEEL)
    m.plate(b+.012*a,-X*.296,t*.182,TIN,TRIM)
    for k in range(8):
        m.plate(b+.014*a+X*(k-3.5)*.068,-X*.032,t*.16,rgb('172c49'),TRIM)
    return m.output()


def board(near,shade):
    m=Model()
    top=2.371 if shade else 2.021
    half=.692 if shade else .81
    for sign in [-1,1]:
        stem=sign*X*half
        m.beam(stem-Y*.381,stem+Y*top,.155,.167,STAIN,BOARD,guide=X)
        box(m,stem-Y*.042,(.19,.21,.192),FRAME,STEEL)
        if near:
            for h in [top-.145,top-.872]:
                p=stem+Y*h+Z*.079
                m.tube([p,p+Z*.014],[.018,.015],TIN,TRIM,7,True)
    p=Y*(1.395 if shade else 1.487)
    box(m,p,(2*half-.12,1.149 if shade else .881,.076),FRAME,BOARD)
    if shade:
        for i in (-1,1):
            v=Z*i-Y*.316
            m.beam(Y*top,Y*top+.78*v,2.052,.082,STAIN,BOARD,guide=X)
            m.beam(Y*top+X*.692,Y*top+X*.692+.667*v,.097,.134,STAIN,BOARD,guide=X)
            m.beam(Y*top-X*.692,Y*top-X*.692+.667*v,.097,.134,STAIN,BOARD,guide=X)
        m.beam(Y*(top+.044)-X*1.031,Y*(top+.044)+X*1.031,.134,.06,TIN,TRIM,guide=Z)
        a=p+Z*.041
        m.plate(a,X*.545,Y*.52,PAPER,STEEL)
        m.plate(a+Z*.001+Y*.411,X*.545,Y*.109,LEAF,STEEL)
        ink(m,a+Z*.003+Y*.411,.932,.152,slot(11),LEAF)
        # Two-colour illustration of the view from the parking arc.
        m.plate(a+Z*.003-Y*.047,X*.485,Y*.294,rgb('95bdc7'),STEEL)
        m.plate(a+Z*.004-Y*.222,X*.485,Y*.122,rgb('dab079'),STEEL)
        rock=[(-.384,-.215),(-.372,-.102),(-.241,.086),(-.146,.144),
              (-.08,.212),(.043,.221),(.236,.164),(.264,.063),(.32,-.097),(.444,-.215)]
        for j,((x,y),(u,v)) in enumerate(zip(rock,rock[1:])):
            c=a+Z*.006
            m.quad([c+x*X-.235*Y,c+u*X-.235*Y,c+u*X+v*Y,c+x*X+y*Y],Z,
                   rgb('ac7556')*(.8+.41*cos(j*1.2)),STEEL)
        ink(m,a+Z*.003-Y*.426,.642,.098,slot(0),PAPER,.681)
    else:
        box(m,Y*1.924,(1.688,.054,.159),STAIN,BOARD)
        for i in range(3):
            for j in range(5):
                point=p+X*(j-2)*.263+Y*((1-i)*.261)+.041*Z
                c=RED if j==1 and i==0 else rgb('e2daba')*(.85+.095*cos(i+j))
                m.plate(point,X*.121,Y*.119,c,STEEL)
                if near:
                    m.plate(point+.082*Y+.001*Z,X*.091,Y*.013,LEAF,STEEL)
                    for k in range(4):
                        span=.061+.028*cos(k*.576+j)
                        m.plate(point+Y*(.029-.031*k)+X*(span-.091)+Z*.001,
                                X*span,Y*.004,STAIN,STEEL)
                    dot=point+.104*Y+Z*.001
                    m.tube([dot,dot+.005*Z],.007,FRAME,TRIM,6)
    return m.output()


def build(lib):
    for key,fn in [('stationVault',vault),('stationPhone',phone),
                   ('stationNotices',lambda n:board(n,False)),('stationRock',lambda n:board(n,True))]:
        lib.add(key,56,[fn(near) for near in [True,False]])
