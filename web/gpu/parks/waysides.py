"""The small flat shelters at Contact Mine and Bajada.

Compare inventory figures in photographs 6-023 / 024 and 6-048 / 049.
The double posts, fascia, slab and steel page supports are modeled from
the photographs. The two illustrated field cards are game artwork.
Their route diagrams simplify the park centerlines in the playable map.
"""
from math import pi, sin, cos
from craft import Model, X, Y, Z, O, rgb, norm, cross
from wawona import box
from quarters import ink, BOARD, CAST, STEEL, TRIM, TIN, BLACK_INK

CAPTIONS=('JOSHUA TREE','NATIONAL PARK','CONTACT MINE','BAJADA NATURE TRAIL',
          'COLORADO DESERT','MOJAVE DESERT','TRAIL MAP','NORTH ENTRANCE',
          'GEOLOGY TOUR ROAD','RYAN RANCH','SHEEP PASS','INTERSECTION ROCK')
STAIN=rgb('493a2d')
SEAM=rgb('321e16')
FRAME=rgb('373334')
LEAD=rgb('706358')
PAPER=rgb('e4d8be')
STONE=rgb('c3987b')
RED=rgb('ba4227')
GOLD=rgb('dea14b')
LEAF=rgb('355759')

BAJADA=[(1,6),(12,10),(29,18),(50,15),(65,31),(79,24),(93,13),(108,2),
        (126,-4),(137,-12),(154,-16),(170,-20),(165,-29),(165,-40),
        (175,-48),(163,-58),(145,-55),(129,-46),(115,-46),(102,-49),
        (90,-57),(79,-60),(67,-52),(58,-42),(62,-28),(56,-18),(42,-15),
        (31,-5),(21,4),(12,10)]
MINE=[(5,5),(-28,31),(-65,85),(-78,218),(-108,271),(-165,296),(-261,380),
      (-373,443),(-430,458),(-474,502),(-552,596),(-654,671),(-742,751),
      (-794,763),(-905,726),(-960,714),(-1013,687),(-1051,642),(-1130,566),
      (-1233,513),(-1355,503),(-1413,508),(-1519,381),(-1557,402),(-1627,486),
      (-1648,531),(-1640,592),(-1688,613),(-1763,686),(-1812,690),(-1824,629),
      (-1883,598),(-1932,500),(-2018,442),(-2064,421),(-2038,379)]


def slot(i):
    return (12+i%4*507,1892+i//4*50,498,46)


def post(m,x,bottom,width,top,near):
    # The side view shows two planks with a narrow slot between them.
    for sign in [-1,1]:
        p=X*x+Z*(sign*.211)+Y*((bottom+top)*.5)
        box(m,p,(width,top-bottom,.412),STAIN*(1.+.044*sign),BOARD)
        if near:
            edge=p+Z*(.207*sign)
            for h in (.145,top-.127):
                at=edge+(h-p[1])*Y
                m.tube([at,at+Z*(.013*sign)],[.026,.019],LEAD,TRIM,7,True)
    box(m,X*x+Y*(bottom+.073),(width+.01,.151,.857),FRAME,STEEL)


def card(m,center,unit,trail,near):
    # A minimal field guide in ink on paper under a folded metal seal.
    left=unit<0
    plate=center-.01*Z
    box(m,plate,(.917,1.214,.049),FRAME,STEEL)
    c=plate+Z*.0251
    m.plate(c,.438*X,.587*Y,PAPER,STEEL)
    m.plate(c+Y*.493+.001*Z,X*.437,Y*.092,LEAF if left else STAIN,STEEL)
    if not near:
        m.plate(c+Z*.002,X*.29,Y*.118,STONE,STEEL)
        return
    name=0 if left else trail
    ink(m,c+.494*Y+.002*Z,.712,.126,slot(name),LEAF if left else STAIN)
    ink(m,c+.294*Y+.002*Z,.494,.076,slot(1 if left else 6),PAPER,BLACK_INK)
    # Raised illustration on the left. The second leaf carries the
    # entire loop or the trail to the mine, with the start marked.
    if left:
        for j,(col,h) in enumerate([(rgb('a9c6c8'),.195),(rgb('d69f6c'),.026),(rgb('bd7342'),-.107)]):
            y0=-.323
            m.plate(c+Y*((h+y0)*.5)+(.0011+.0007*j)*Z,X*.401,Y*((h-y0)*.5),col,STEEL)
        for j,(x,tilt,w,h) in enumerate([(-.174,.064,.069,.124),(-.046,.106,.104,.186),(.183,-.18,.157,.132)]):
            m.plate(c+x*X+(.0021+j*.0004)*Z-.077*Y,(X+Y*tilt)*w,(Y-X*tilt)*h,
                    [rgb('ac6d47'),rgb('91553b'),rgb('a8623c')][j],STEEL)
        # A small silhouette in the style of a printed park foldout.
        palm=rgb('353922')
        for tip,points in [(0,[(-.187,-.296),(-.197,-.204),(-.166,-.131),(-.174,.047)]),
                           (1,[(-.18,-.177),(-.246,-.143),(-.284,-.059)]),
                           (2,[(-.167,-.093),(-.11,-.056),(-.084,.116)])]:
            coords=[c+X*x+Y*y+Z*.004 for x,y in points]
            m.tube(coords,[.023 if not tip else .015]+[.014]*(len(points)-1),palm,STEEL,4)
            for k in range(11):
                a=k*2*pi/11
                r=.039+.018*cos(k*2.47+tip)
                m.plate(coords[-1]+Z*.002,(X*cos(a)+Y*sin(a))*r,(Y*cos(a)-X*sin(a))*.005,palm,STEEL)
        ink(m,c-.453*Y+.002*Z,.696,.096,slot(4 if trail==3 else 5),PAPER,BLACK_INK)
    else:
        south=trail==3
        path=BAJADA if south else MINE
        d=.692/(174 if south else 2069)
        o=c+.012*Z-(.351 if south else -.351)*X+Y*(-.076 if south else .058)
        m.plate(c-.111*Y+Z*.001,X*.397,Y*.318,rgb('d3be97'),STEEL)
        coords=[o+X*(e*d)-Y*(s*d) for e,s in path]
        for a,b in zip(coords,coords[1:]):
            axis=b-a
            m.plate((a+b)*.5,axis*.5+norm(axis)*.003,norm(cross(Z,axis))*.008,LEAF,STEEL)
        for p in [coords[0],coords[-1]]:
            m.tube([p-Z*.001,p+Z*.004],.018,RED,STEEL,9,True)
        m.plate(c-.498*Y+Z*.001,X*.391,Y*.009,GOLD,STEEL)
    for side in [-1,1]:
        for sign in [-1,1]:
            u=c+X*.446*side+Y*.592*sign
            m.tube([u,u+Z*.011],[.008,.006],LEAD,TRIM,6,True)


def kiosk(south,near):
    m=Model()
    # Inside-pair spacing matches the two information leaves. Closed
    # wooden sides at the trail loop, slimmer columns at the mine turnout.
    postX=1.12 if south else 1.26
    slab=rgb('d5ac84' if south else 'c7b9a4')
    box(m,O-.078*Y,(3.69,.316,3.45),slab,CAST)
    if south:
        # Two poured bays link the kiosk pad and the sidewalk. Feather the
        # transverse fall at the outside edge of the sidewalk.
        for j in range(2):
            for h in [-1,1]:
                u=.92*h
                d=2.506+j*1.563
                p=X*u+Z*d+Y*(-.087-.0175*u*d*.67)
                box(m,p,(1.835,.318,1.558),slab*(.969+j*.02),CAST,-.0175*d*.67)
    for sign in [-1,1]:
        if south:
            post(m,postX*sign,.08,.164,2.498,near)
        else:
            for u in [-.067,.067]:
                p=X*(sign*postX+u)+Y*1.292
                box(m,p,(.127,2.44,.244),STAIN,BOARD)
                if near:box(m,p+Y*.951,(.139,.183,.27),LEAD,TRIM)
        beam=X*(postX*sign)+Y*2.496
        box(m,beam,(.194,.124,2.86),STAIN,BOARD)
        box(m,beam-Y*2.353,(.293,.142,.314),FRAME,TRIM)
        card(m,Y*1.51+X*(.474*sign),sign,3 if south else 2,near)
    for x in [-.946,0,.946]:
        box(m,X*x+1.107*Y,(.061,2.068,.068),FRAME,TRIM)
        box(m,X*x+Y*.103,(.247,.057,.233),LEAD,STEEL)
        if near:
            for q in [-1,1]:
                p=X*(x+.08*q)+Y*.127+.064*Z
                m.tube([p,p+Y*.028],[.019,.016],TIN,TRIM,6,True)
    box(m,Y*2.624,(4.012,.146,3.004),STAIN,BOARD)
    box(m,Y*2.699,(4.114,.036,3.08),LEAD,STEEL)
    if near:
        for j in range(18):
            box(m,X*((j-8.5)*.218)+Y*2.546,(.215,.024,2.946),STAIN*(.96+.043*(j%3)),BOARD)
        for sign in [-1,1]:
            edge=2.631*Y+sign*Z*1.528
            box(m,edge,(4.08,.145,.023),SEAM,STEEL)
            for j in range(-7,8):
                p=edge+(j*.266)*X
                m.tube([p,p+.023*sign*Z],.012,LEAD,TRIM,6,True)
        for j in range(-6,7):
            box(m,X*(j*.307)+Y*2.722,(.019,.027,3.044),FRAME,STEEL)
    else:
        box(m,Y*2.628,(4.08,.144,3.051),SEAM,STEEL)
    return m.output()


def fence(near):
    """One weathered three-rail bay, 2.14 m between posts."""
    m=Model()
    timber=rgb('867055')
    for u in [-1.07,1.07]:
        box(m,X*u+.422*Y,(.116,1.329,.125),timber,BOARD,-.026)
        if near:
            box(m,X*u+1.088*Y,(.118,.005,.129),rgb('b49872'),TRIM,-.026)
    for i in range(3):
        y=.313+i*.316
        box(m,Y*y+Z*.079,(2.117,.142,.042),timber*(.893+i*.067),BOARD)
        if near:
            for u in [-1.042,1.042]:
                p=X*u+Y*y+Z*.1
                m.tube([p,p+.011*Z],.016,FRAME,TRIM,7,True)
                if i:
                    m.plate(p-X*(u*.16)+Y*.03+Z*.0004,X*.156,Y*.003,STAIN,TRIM)
    return m.output()


def sidewalk(near):
    m=Model()
    # The long walk climbs with the parking lot. Relief cuts are
    # transverse to the path and interrupted by a trail crossing.
    for j in range(4):
        u=1.48*(j-1.5)
        p=X*u-Y*(.059+.05*u)
        box(m,p,(1.474 if near else 1.48,.302,1.756),rgb('cfaa89')*(.956+.011*j),CAST,-.05)
        if near:
            box(m,p+Z*.876+Y*.094,(1.471,.113,.054),rgb('e6c4a0'),CAST,-.05)
    return m.output()


def kerb(near):
    m=Model()
    if near:
        for j in [-1,1]:
            u=j*.5375
            box(m,X*u-Y*(.05*u+.08),(1.072,.382,.169),rgb('bfac92'),CAST,-.05)
            box(m,X*u-Y*(.05*u-.117),(1.071,.018,.15),rgb('e5c697'),CAST,-.05)
    else:box(m,-Y*.08,(2.15,.388,.167),rgb('d1bea4'),CAST,-.05)
    return m.output()


def build(lib):
    for key,fn in [('northKiosk',lambda n:kiosk(False,n)),('stationBajada',lambda n:kiosk(True,n)),
                   ('stationFence',fence),('stationWalk',sidewalk),('stationCurb',kerb)]:
        lib.add(key,56,[fn(n) for n in (True,False)])
