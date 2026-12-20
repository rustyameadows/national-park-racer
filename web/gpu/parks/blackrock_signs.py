"""Black Rock arrival, Black Rock Canyon Road and the hiking trail board.

Positive Z is the face towards a reader, positive X their right. All
timbers extend into soil. The island's individual rails are fitted to
grade in black-approach.js. No fee, phone number or live permit advice.
"""
from math import pi, sin, cos
from craft import Model, rgb, norm, X, Y, Z, O
from wawona import box
from quarters import BOARD, STEEL, TRIM, DARK, TIN, triangle
from campgrounds import screw, rail
from desks import board
from blackrock_type import SUITES
import yucca

TIMBER=rgb('644331')
WHITE=rgb('f7f0dd')
INK=rgb('1c2329')
FIELD=rgb('683935')
AMBER=rgb('f69511')
GRAIN=rgb('83634a')
SPEED=rgb('efe3c4')
OXIDE=rgb('963321')
MAIL=rgb('48494a')


def stencil(m,p,w,h,key,color,light=True):
    x,y,u,v=SUITES[key]
    uv=[(a/2048.,b/2048.) for a,b in ((x,y+v),(x+u,y+v),(x+u,y),(x,y))]
    m.plate(p,X*(.5*w),Y*(.5*h),color,.711 if light else .684,uv)


def timber(m,p,w,d,h,tint=TIMBER,full=True):
    if full:
        m.beam(p-Y*.376,p+Y*h,w,d,tint,BOARD,guide=X,chamfer=.118)
        for u in [-.41,.14,.335]:
            a=p+w*u*X+d*.501*Z
            low=.174+.611*(u+.41)
            m.plate(a+Y*(low*h*.5),X*(.012*w),Y*(low*h*.5),tint*.703,BOARD)
    else:box(m,p+Y*(.5*h-.166),(w,h+.332,d),tint,BOARD)


def sites(near):
    # Photograph 21. Reflective metal, hairline keyline, two screws,
    # single painted post. Keep real outlines at both levels of detail.
    from desks import label
    m=Model()
    timber(m,-.046*Z,.082,.081,1.736,rgb('54302a'),near)
    p=Y*1.523
    box(m,p,(.607,.526,.016),rgb('7b8081'),STEEL)
    box(m,p+.006*Z,(.603,.523,.006),WHITE,TRIM)
    m.plate(p+Z*.0097,X*.282,Y*.245,FIELD,TRIM)
    o=p+Z*.0108
    label(m,o+.083*Y,'Sites',.285,.103,WHITE,.061)
    label(m,o-.088*Y,'21 30',.339,.103,WHITE,.064)
    m.plate(o-Y*.097,X*.019,Y*.006,WHITE,TRIM)
    if near:
        for y,x,w in ((.03,-.047,.016),(.03,.039,.013),(-.139,-.069,.024),(.113,-.053,.009)):
            m.plate(o+X*x+Y*y,X*w,Y*.0035,WHITE,TRIM)
        for sign in (-1,1):
            screw(m,p+.214*sign*Y+Z*.009,Z,.009)
            screw(m,p+.214*sign*Y-Z*.088,-Z,.008)
    return m.output()


def arrival(near):
    m=Model()
    top=2.531
    for sign in [-1,1]:
        x=sign*.673
        timber(m,x*X-.078*Z,.151,.15,2.44,rgb('5b4033'),near)
        if near:
            for v in [1.364,2.189]:
                screw(m,x*X+v*Y-Z*.155,-Z,.015)
            for yi in [1.382,2.206]:
                screw(m,X*x+Y*yi+Z*.102,r=.009)
    box(m,Y*(top-.686)+Z*.049,(1.83,1.372,.102),FIELD*.839,TRIM)
    # Two different substrates on the same plank, flush under a black lip.
    stencil(m,Y*(top-.1645)+Z*.101,1.83,.329,'top',INK)
    stencil(m,Y*(top-.85)+Z*.101,1.83,1.042,'body',FIELD)
    if near:
        box(m,Y*2.531+Z*.052,(1.836,.005,.103),INK*1.82,TRIM)
        for v in [1.379,2.308]:
            for s in [-1,1]:
                a=X*s*.907+Y*v+Z*.1016
                m.plate(a,X*.007,Y*.041,FIELD*1.26,STEEL)
    return m.output()


def wildlife(near):
    m=Model()
    for s in [-1,1]:
        timber(m,X*s*.477-Z*.048,.095,.095,2.033,TIMBER,near)
    q=Y*1.657+Z*.026
    box(m,q,(1.501,.942,.052),TIMBER,TRIM)
    # Eased corners and a chalk white line just inside the rim.
    bw,bh,r=.759,.483,.053
    tone=rgb('693d2e')
    border=[]
    for a,b,k in [(1,1,0),(-1,1,1),(-1,-1,2),(1,-1,3)]:
        for j in range(5):
            theta=(k+j*.25)*pi*.5
            p=q+X*a*(bw-r)+Y*b*(bh-r)+.032*Z
            n=X*cos(theta)+Y*sin(theta)
            border.append((p+r*n,p+(r-.021)*n))
    for j,(o,i) in enumerate(border):
        a,b=border[j-1]
        m.quad([a,o,i,b],Z,WHITE,STEEL)
        triangle(m,[b,i,q+.031*Z],Z,tone)
    stencil(m,q+Z*.034,1.465,.91,'wild',tone)
    if near:
        for u in [-.477,.477]:
            for y in [-.411,.411]:screw(m,q+Z*.036+X*u+Y*y,r=.008)
    return m.output()


def vegetation(near):
    m=Model()
    timber(m,-Z*.061,.127,.116,1.627,GRAIN,near)
    for j in range(4):
        rail(m,Y*(1.068+.131*j)+Z*.034,1.187,.13,.071,TIMBER*(.95+.022*j),BOARD)
    stencil(m,Y*1.2645+Z*.071,1.171,.521,'flora',TIMBER)
    if near:
        for v in [1.038,1.503]:screw(m,Y*v+Z*.074,r=.0083)
    return m.output()


def speed(near):
    m=Model()
    timber(m,-Z*.047,.087,.086,1.912,GRAIN,near)
    rail(m,Y*1.696+Z*.006,.46,.61,.012,SPEED,TRIM)
    a=Y*1.696+Z*.014
    m.plate(a,X*.224,Y*.298,INK,STEEL)
    stencil(m,a+.001*Z,.432,.58,'speed',SPEED,False)
    if near:
        for v in [-.266,.266]:screw(m,a+Y*v+.001*Z,r=.006)
    return m.output()


def registration(near):
    m=Model()
    for u in [-.474,.474]:
        timber(m,X*u-Z*.055,.109,.109,1.891,TIMBER,near)
    p=board(m,1.539*Y+.021*Z,1.441,.893,near)
    stencil(m,p,1.389,.844,'register',rgb('603125'))
    # Circular tent medallion. Omit the old price tab.
    q=p-.155*Y+.003*Z
    m.tube([q,q+.005*Z],[.124,.121],WHITE,STEEL,24 if near else 11,True)
    if near:
        for k in [-1,1]:
            d=norm(.053*X+k*.094*Y)
            m.plate(q+.009*Z,d*.099,norm(X*.094-k*.053*Y)*.009,OXIDE,STEEL)
        m.plate(q+.009*Z-Y*.056,.089*X,Y*.009,OXIDE,STEEL)
    return m.output()


def mailbox(near):
    m=Model()
    timber(m,O,.109,.116,1.026,GRAIN,near)
    q=Y*1.047+Z*.026
    rail(m,q,.271,.044,.555,GRAIN*1.147,BOARD)
    # Ribbed rural mailbox. Rounded roof, inset door, bent latch,
    # hinge pin, dropped red signal arm and reflective yellow marker.
    n=16 if near else 6
    rim=[(-.142,0.),(.142,0.)]
    for j in range(n+1):
        a=j*pi/n
        rim.append((.142*cos(a),.166+.142*sin(a)))
    def edge(point,scale,z):
        x,y=point
        return q+Z*z+X*(x*scale)+Y*((y-.142)*scale+.164)
    for sign in [-1,1]:
        center=q+.163*Y+sign*.304*Z
        for j,p in enumerate(rim):
            a,b=edge(rim[j-1],1.,.304*sign),edge(p,1.,.304*sign)
            triangle(m,[a,b,center],Z*sign,MAIL*(1.01 if j else .991))
            if sign>0:
                c,d=a-Z*.608,b-Z*.608
                normal=norm((a+b)*.5-center) if j>2 else [-X,-Y,X][j]
                m.quad([a,c,d,b],normal,MAIL*(1+.026*sin(j)),STEEL)
        if near:
            for j,p in enumerate(rim):
                a,b=edge(rim[j-1],1.,.307*sign),edge(p,1.,.307*sign)
                c,d=edge(rim[j-1],.952,.307*sign),edge(p,.952,.307*sign)
                m.quad([a,b,d,c],Z*sign,TIN,TRIM)
                m.quad([a,a-Z*sign*.027,b-Z*sign*.027,b],norm((a+b)*.5-center),MAIL*1.184,STEEL)
    if near:
        box(m,q+.31*Z+.329*Y,(.047,.013,.062),TIN,STEEL)
        box(m,q+.34*Z+.313*Y,(.04,.03,.017),TIN,STEEL)
        m.tube([q+X*u+.316*Z+Y*.037 for u in [-.115,.115]],.009,TIN,STEEL,8,True)
    r=q+X*.149+Y*.16+Z*.085
    box(m,r+Z*.079,(.012,.016,.192),OXIDE*1.321,TRIM)
    box(m,r+.148*Z-.028*Y,(.013,.064,.068),OXIDE*1.522,TRIM)
    screw(m,r+.006*X,X,.013)
    m.tube([Y*.795+v*Z for v in [.056,.072,.075]],[.047,.047,.041],AMBER,STEEL,13,True)
    return m.output()


def fence(near,pole):
    m=Model()
    p=O
    if pole:
        timber(m,p,.13,.119,1.024,TIMBER,near)
        if near:
            box(m,Y*1.025,(.12,.004,.114),GRAIN,BOARD)
            for h in [.359,.786]:
                screw(m,p+Y*h+Z*.061,r=.01)
        rail(m,p+Y*.811+Z*.064,.056,.102,.01,AMBER,TRIM)
    else:
        for i,h in enumerate([.342,.781]):
            q=p+Y*h-Z*.032
            rail(m,q,1.,.079,.051,GRAIN*(.94+i*.16),BOARD)
            if near:
                m.plate(q+Z*.026+Y*.022,X*.343,.003*Y,GRAIN*.644,BOARD)
                m.plate(q+Z*.026-Y*.028,X*.452,.002*Y,GRAIN*1.31,BOARD)
    return m.output()


def bollard(near):
    m=Model()
    a=-.26*Y+X*.037
    b=Y*.678-X*.057+Z*.028
    tone=rgb('e2c76f')
    m.beam(a,b,.114,.107,tone,BOARD,guide=X)
    if near:
        for i in range(6):
            p=a+(b-a)*(.413+i*.09)+.055*Z
            m.plate(p+.022*X*sin(i),X*(.011+.009*cos(i*11)),Y*(.014+.013*sin(i*13.9)),GRAIN,BOARD)
    return m.output()

# NPS trail traces from the same data as regional navigation. Simplified
# to 1.4% of the little paper map. West / north -22700,-6720, 6500 x 5510 m.
PLATE=[
    [71,25,73,23,74,19],
    [37,18,34,7],
    [33,1,26,3],
    [30,32,35,30],
    [5,3,2,15],
    [26,3,23,4],
    [18,51,16,51],
    [16,51,13,50],
    [78,50,76,53,75,50,70,47,69,39,67,39,66,33,63,32,63,30],
    [71,25,59,31,44,25,41,21],
    [2,15,5,41],
    [74,19,72,12,68,8,68,4],
    [67,16,70,25],
    [76,21,76,24,81,26,83,32,76,43,77,45,76,47],
    [23,4,18,7,5,3],
    [100,45,94,30,86,28],
    [86,28,82,22,65,15,57,14,52,8,45,8,41,3],
    [68,4,65,2,46,1,43,5],
    [25,52,25,59,32,65,46,63,45,57,29,46],
    [83,68,77,72,75,65,66,56,64,51,49,36],
    [49,36,41,29,40,24],
    [83,30,86,28],
    [25,9,25,1],
    [23,9,25,9],
    [25,1,20,6,24,14,23,9],
    [40,24,37,18],
    [5,3,0,4],
    [30,32,33,21,37,18],
    [34,7,26,3],
    [90,61,79,52],
    [2,15,11,25,23,32,30,32],
    [43,7,41,23,39,26],
    [36,29,30,36,29,46],
    [18,51,26,52,29,46],
    [93,86,84,80,83,64,79,51,73,44,71,25],
    [83,25,83,30],
    [18,51,16,44]
]


def short_lines(m,p,w,h,n,color):
    for i in range(n):
        v=w*(1.-.081*((i*31+3)%3) if i+1!=n else .673)
        m.plate(p+X*(v*.5)-Y*(i*h/n),X*(v*.5),Y*(.186*h/n),color,STEEL)


def trailhead(near):
    m=Model()
    stain=rgb('47332b')
    jamb=rgb('544943')
    warm=rgb('cfad8c')
    for s in [-1,1]:
        timber(m,X*.639*s,.099,.122,2.484,jamb,near)
        rail(m,Y*(1.483+.802*s),1.2,.052,.071,jamb,TRIM)
        if near:
            box(m,X*.639*s+Y*2.211,(.108,.096,.944),TIMBER,BOARD)
    # Two folded grey steel leaves over a shadowed timber information case.
    for side in [-1,1]:
        v=norm(Z*side*.635-Y*.355)
        n=norm(Z*.355*side+Y*.635)
        q=Y*2.556+.36*v
        m.beam(q-X*.97,q+X*.97,.063,.749,rgb('594943'),STEEL,guide=n)
        if near:
            for u in [-.948,-.628,.628,.948]:
                m.beam(q+X*u-.028*n-.341*v,q+X*u-.028*n+.348*v,.039,.054,TIMBER,BOARD,guide=X)
            m.beam(q-.361*v-.028*n-X*.97,q-.361*v-.028*n+X*.97,.093,.047,MAIL,STEEL,guide=n)
            m.beam(q+.365*v-.03*n-X*.97,q+.365*v-.03*n+X*.97,.114,.043,jamb,STEEL,guide=n)
    box(m,Y*1.48,(1.203,1.585,.071),stain,TRIM)
    q=Y*1.488+.038*Z
    stencil(m,q+.702*Y-X*.246,.65,.096,'name',stain)
    stencil(m,q-.697*Y,1.15,.082,'camp',stain)
    p=q+.207*X+Y*.292
    m.plate(p,X*.347,Y*.333,rgb('d7c5ac'),STEEL)
    m.plate(p-X*.278+Y*.163+.002*Z,X*.067,Y*.094,rgb('908954'),STEEL)
    m.plate(q-X*.356-Y*.39+Z*.002,X*.197,Y*.189,rgb('672f24'),STEEL)
    if near:
        for j in range(1,6):
            m.plate(p+X*(.115*j-.347)+.003*Z,.001*X,.331*Y,warm,STEEL)
        for row in PLATE:
            points=[p+X*(u-50)*.0068+Y*(50-v)*.00569+.004*Z for u,v in zip(row[::2],row[1::2])]
            for a,b in zip(points,points[1:]):
                d=b-a
                if abs(d[0])+abs(d[1])>.0001:
                    m.plate((a+b)*.5,d*.57,norm(X*d[1]-Y*d[0])*.0025,OXIDE,STEEL)
        short_lines(m,p-.337*X-.251*Y+Z*.003,.211,.067,7,TIMBER)
        short_lines(m,q-.553*X+.621*Y,.361,.298,14,warm)
        short_lines(m,q-.521*X-.244*Y+Z*.004,.326,.277,12,WHITE)
        for i in range(3):
            short_lines(m,q+X*(-.089+i*.219)-Y*.101,.191,.255,14,warm)
            short_lines(m,q+X*(-.089+i*.219)-Y*.394,.171,.179,8,warm)
        for s in [-.576,.576]:
            box(m,X*s+Y*1.48+Z*.048,(.02,1.568,.013),DARK,TRIM)
    # Folded cover and clasp on the side receptacle.
    p=X*.873+Y*.951
    box(m,p,(.333,.53,.265),rgb('71635a'),STEEL)
    rail(m,p+.214*Y+.148*Z,.325,.053,.019,DARK,TRIM)
    a=p+.313*Y
    m.beam(a-X*.184,a+X*.184,.028,.355,TIN,STEEL,guide=norm(Y+.443*Z))
    if near:
        for s in [-1,1]:
            q=p+X*.166*s+Y*.263
            triangle(m,[q-Z*.132,q-Z*.132+Y*.112,q+Z*.132],s*X,TIN)
            rail(m,p-X*.197+Y*.131*s+Z*.101,.114,.057,.016,MAIL,STEEL)
            screw(m,p-X*.217+Y*.131*s+Z*.111,r=.012)
    return m.output()


def pets(near):
    m=Model()
    timber(m,O,.067,.058,.941,GRAIN,near)
    q=Y*.684+Z*.042
    box(m,q,(.553,.531,.018),WHITE,STEEL)
    stencil(m,q+.221*Y+.011*Z,.554,.094,'dogs',OXIDE)
    a=q-.135*X+.055*Y+.011*Z
    m.tube([a,a+.003*Z],.098,OXIDE,STEEL,19,True)
    m.tube([a+.004*Z,a+.005*Z],.076,WHITE,STEEL,19,True)
    v=norm(X-Y)
    m.plate(a+.009*Z,v*.087,norm(Y+X)*.01,OXIDE,STEEL)
    rail(m,Y*.306+Z*.064,.193,.209,.013,OXIDE,STEEL)
    if near:
        p=a+.007*Z
        m.plate(p,X*.044,Y*.017,INK,STEEL)
        m.plate(p-.036*X+Y*.023,X*.014,Y*.019,INK,STEEL)
        for s in [-1,1]:
            m.plate(p+.032*X*s-Y*.021,X*.007,Y*.021,INK,STEEL)
        short_lines(m,q+.011*X+.115*Y+Z*.012,.24,.195,10,INK)
        short_lines(m,q-.236*X-.151*Y+Z*.012,.213,.097,5,INK)
        m.plate(q+.126*X-.154*Y+Z*.013,X*.115,Y*.082,rgb('536d88'),STEEL)
    return m.output()


CROWN=[
    ([(0,-.222,0),(-.035,.655,.025),(.071,1.437,-.044),(-.093,1.885,-.019),
        (-.124,2.376,-.071),(-.023,2.94,-.026)],.177,.574),
    ([(.071,1.437,-.044),(.363,1.728,.169),(.556,1.949,.218),(.74,2.549,.24)],.164,.499),
    ([(-.093,1.885,-.019),(-.483,2.019,-.062),(-.878,2.302,-.113),(-.868,2.686,-.055)],.122,.532),
    ([(-.873,2.638,-.062),(-1.1,2.695,-.012),(-1.424,2.796,.008),(-1.712,2.927,-.01)],.023,0),
    ([(-1.281,2.752,.002),(-1.35,2.918,-.032)],.012,0),
    ([(-1.41,2.799,-.006),(-1.552,2.744,.118)],.012,0),
    ([(-1.51,2.829,-.002),(-1.586,2.981,-.013)],.0083,0)
]


def build(lib):
    for name,fn in [('Sites',sites),('Canyon',arrival),('Wildlife',wildlife),('Plants',vegetation),
                    ('Mail',mailbox),('Limit',speed),('Check',registration),
                    ('Picket',lambda n:fence(n,True)),('Pair',lambda n:fence(n,False)),
                    ('Yellow',bollard),('Trailhead',trailhead),('Dogs',pets)]:
        lib.add('station'+name,56,[fn(n) for n in (True,False)])
    lib.add('joshuaFork',35,[yucca.tree(4,j,CROWN) for j in range(3)])
