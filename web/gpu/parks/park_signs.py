"""Small wayside models seen along the campground approaches.

All dimensions are in metres. Stable text is cut from the same glyph
paths as the entrance signs. Notices and operating details are abstract.
"""
from math import sin, cos, pi
from craft import Model, X, Y, Z, O, rgb, norm
from quarters import BOARD, CAST, STEEL, TRIM, IVORY, TIN, DARK
from queen import CEMENT, STAIN, FRAME, RUST, IRON, WOOD
from campgrounds import screw, rail, footing
from desks import label, arrow, board, tent, uplight, BROWN, RIM, INK, BIN, enclosure
from wawona import box

RED=rgb('a12819')
STEEL_GREY=rgb('878b85')


def rules(near,sign):
    m=Model()
    if sign=='White':
        for s in [-1,1]:
            uplight(m,X*s*.486,2.29,near)
        p=board(m,Y*1.926+Z*.054,1.46,.819,near)
        arrow(m,p+X*.531+Y*.206,X,.249,.192)
        tent(m,p-Y*.223-X*.094,.151)
        if near:
            label(m,p-X*.205+Y*.246,'White Tank',.915,.118)
            label(m,p-X*.117+Y*.053,'Campground',1.066,.119)
            for s in [-1,1]:
                m.plate(p-X*.094-Y*(.223+.124*s),X*.136,Y*.005,RIM,TRIM)
                m.plate(p-X*(.094+.134*s)-Y*.223,X*.005,Y*.122,RIM,TRIM)
    if sign=='Sites':
        for s in (-1,1):
            uplight(m,X*s*.493,2.287,near)
        p=board(m,Y*2.099+Z*.054,1.74,.512,near)
        if near:
            label(m,p+Y*.136,'Fires and Camping',1.477,.089)
            label(m,p,'In Designated',1.138,.089)
            label(m,p-Y*.136,'Sites Only',.876,.089)
    if sign=='Flora':
        uplight(m,O,2.311,near)
        p=board(m,Y*2.158+Z*.054,.862,.41,near)
        if near:
            label(m,p+Y*.118,'Gathering',.673,.075)
            label(m,p,'Vegetation',.744,.075)
            label(m,p-Y*.118,'Prohibited',.723,.075)
    if sign=='Stop':
        uplight(m,O,2.01,near)
        p=Y*1.738+Z*.055
        for r,c,h in [(.374,IVORY,.0),(.351,RED,.002)]:
            # Flat top octagon with a pale reflective perimeter.
            for j in range(8):
                def at(k):
                    a=(k+.5)*pi*.25
                    return p+Z*h+(X*cos(a)+Y*sin(a))*r
                m.quad([p+Z*h,at(j),at(j+1),p+Z*h],Z,c,STEEL)
        if near:
            label(m,p+Z*.006,'STOP',.48,.142)
    if sign=='One':
        # The east loop has a small upright enamel panel. Keep the
        # inset border and right arrow when the lettering drops out.
        m.tube([Y*-.271,Y*2.21],.036,BROWN,STEEL,9 if near else 6,True)
        p=Y*2.012+Z*.049
        def panel(at,w,h,r,color):
            ring=[]
            for j,(a,b) in enumerate([(1,1),(-1,1),(-1,-1),(1,-1)]):
                for step in range(5):
                    angle=(j+step*.25)*pi*.5
                    ring.append(at+X*((w*.5-r)*a+r*cos(angle))+Y*((h*.5-r)*b+r*sin(angle)))
            for a,b in zip(ring,ring[1:]+ring[:1]):
                m.quad([at,a,b,b],Z,color,STEEL)
        panel(p,.447,.623,.032,IVORY)
        panel(p+Z*.002,.429,.605,.027,INK)
        panel(p+Z*.003,.405,.581,.021,IVORY)
        arrow(m,p-Y*.154+Z*.006,X,.36,.157,INK)
        if near:
            label(m,p+Y*.184+Z*.007,'ONE',.287,.117,INK,.124)
            label(m,p+Y*.033+Z*.007,'WAY',.318,.114,INK,.127)
            for h in [-.257,.265]:
                screw(m,p+Y*h+Z*.005,r=.006)
        box(m,p-.011*Z,(.423,.59,.017),STEEL_GREY,STEEL)
    if sign=='Small':
        # Only the silhouette and mounting are clear in the scan.
        # Preserve the panel without inventing any instructions.
        uplight(m,O,2.38,near)
        rail(m,Y*2.068+Z*.06,.736,.707,.053,BROWN,BOARD)
        panel=Y*2.064+Z*.088
        m.plate(panel,X*.347,Y*.331,RIM,TRIM)
        m.plate(panel+.002*Z,X*.334,Y*.318,BROWN,TRIM)
        if near:
            for h in [-.28,.28]:
                screw(m,panel+Y*h+Z*.006,r=.008)
    if sign=='Speed':
        uplight(m,O,1.78,near)
        p=Y*1.556+Z*.053
        rail(m,p,.517,.686,.035,IVORY,TRIM)
        m.plate(p+.018*Z,X*.25,Y*.333,INK,STEEL)
        m.plate(p+.019*Z,X*.235,Y*.318,RIM,STEEL)
        if near:
            for text,w,h,y in [('SPEED',.392,.075,.229),('LIMIT',.366,.075,.107),('15',.302,.18,-.108)]:
                label(m,p+.023*Z+Y*y,text,w,h,INK,.094)
            screw(m,p+Z*.021-Y*.283,r=.006)
    return m.output()


def trough(near,screen=False):
    """Pale steel refuse box with a hinged, fluted, two-piece lid."""
    m=Model()
    if screen:
        enclosure(m,near)
    box(m,-Y*.094,(2.326,.25,1.321),CEMENT,CAST)
    rail(m,Y*.558,2.08,1.044,1.199,BIN*.958,TRIM)
    rail(m,Y*1.064,2.143,.069,1.247,BIN*.901,STEEL)
    rail(m,Y*.068,2.101,.068,1.22,IRON,STEEL)
    for s in [-1,1]:
        x=X*1.045*s
        # Side cheek, rising slightly toward the hinge.
        m.quad([x-Z*.601+Y*1.065,x+Z*.599+Y*1.065,x+Z*.599+Y*1.13,x-Z*.601+Y*1.36],
               X*s,BIN,TRIM)
        p0=X*s*.537+Y*1.349-Z*.581
        p1=X*s*.537+Y*1.12+Z*.63
        m.beam(p0,p1,1.063,.061,STEEL_GREY*1.214,STEEL,guide=X)
        if near:
            for j in range(-4,5):
                a=X*j*.112+.033*Y
                m.beam(p0+a*.938+Z*.012,p1+a*.938-Z*.017,.057,.036,
                       TIN*(1.062+.119*cos(2.1*j+s)),STEEL,guide=X,chamfer=.23)
            m.beam(p0-X*.49,p0+X*.49,.061,.041,FRAME,TRIM,guide=Y)
            bar=p1-.025*Y
            m.tube([bar-X*.193,bar-X*.161+Z*.063,bar+X*.161+Z*.063,bar+X*.193],
                   .018,IRON,STEEL,7,False)
            m.beam(x+Y*.69-Z*.449,x+Y*.69+Z*.443,.137,.103,IRON,STEEL,guide=Y)
            m.beam(x+Y*.69-Z*.453+X*.016*s,x+Y*.69+Z*.455+X*.016*s,.161,.086,BIN,STEEL,guide=Y)
            for h in [.377,.816]:
                rail(m,Y*h,2.105,.057,1.232,BIN,TRIM)
    if near:
        p=Y*.933+Z*.603
        m.plate(p,X*.119,Y*.061,IVORY,STEEL)
        m.plate(p+.001*Z+.026*Y,X*.096,Y*.016,RED,TRIM)
        for j in range(2):
            m.plate(p+.001*Z-Y*(.013+j*.019),X*(.071+j*.009),Y*.005,IRON,TRIM)
    return m.output()


def tap(near):
    m=Model()
    footing(m,O,.76,.54)
    pipe=rgb('646563')
    m.tube([Y*k for k in (-.13,.069,.108,.842,.864)],[.073,.073,.054,.054,.046],pipe,STEEL,12,True)
    m.tube([Y*.774,Y*.778+Z*.141,Y*.762+Z*.178,Y*.683+Z*.185],.028,TIN,TRIM,9,True)
    if near:
        m.tube([Y*.707+Z*.185,Y*.667+Z*.185],.034,FRAME,STEEL,9,True)
        m.tube([Y*.863,Y*.914],.018,TIN,STEEL,10,True)
        m.tube([Y*.911+X*.109,Y*.911-X*.109],.017,RED,STEEL,8,True)
        rail(m,Z*.19+Y*.022,.327,.015,.171,DARK,TRIM)
        for j in range(9):
            box(m,Z*.19+X*((j-4)*.035)+Y*.032,(.018,.009,.17),pipe,STEEL)
    return m.output()


def mesh(near):
    m=Model()
    base=rgb('43534a')
    m.tube([Y*.02,Y*.653],.263,base*.561,STEEL,11,True)
    for h in [.044,.317,.51,.678]:
        m.tube([Y*h,Y*(h+.02)],.27,base,STEEL,16)
    if near:
        for j in range(18):
            a=pi*j/9
            p=(X*cos(a)+Z*sin(a))*.266
            m.tube([p+.048*Y,p+.686*Y],.006,STEEL_GREY,STEEL,4)
    return m.output()


# The Ryan bicycle spur, gravel fork and three open gates.
def ryan(near,model):
    m=Model()
    if model=='BikeNote':
        uplight(m,O,1.269,near)
        p=board(m,Y*1.182+Z*.049,.452,.272,near)
        if near:
            # Negative space between the wheels is visible at kart height.
            wheel=p-Y*.015
            for s in (-1,1):
                c=wheel+X*.111*s
                m.tube([c+(.059*X*cos(i*pi/10)+.059*Y*sin(i*pi/10)) for i in range(21)],.006,IVORY,STEEL,5)
            for pts in [[(-.111,0),(-.055,.072),(-.02,0),(-.111,0)],
                        [(-.073,.094),(-.037,.094)],[(-.055,.072),(-.06,.096)],
                        [(-.055,.072),(.082,.072),(-.02,0)],
                        [(.111,0),(.074,.107),(.109,.107)]]:
                m.tube([wheel+X*a+Y*b for a,b in pts],.0053,IVORY,STEEL,5,True)
    elif model=='Slats':
        box(m,Y*.846,(.107,2.268,.104),BROWN*.735,BOARD)
        for j in range(4):
            p=Y*(1.917-.188*j)+Z*.079
            rail(m,p,1.02,.169,.045,BROWN*(.796+.04*j),BOARD)
            if near:
                # The inventory photo resolves the four rows, but the
                # actual destinations are too small to transcribe reliably.
                for s in (-1,1):
                    screw(m,p+Z*.023+X*s*.463,Z,.007)
                for k in range(3):
                    u=-.307+k*.225
                    m.plate(p+X*u+Z*.024,X*(.084-.013*((k+j)%3)),Y*.009,RIM*.871,TRIM)
                m.plate(p+X*.328+Z*.024,X*.059,Y*.011,IVORY,TRIM)
    elif model=='RanchGate':
        steel=rgb('746c5f')
        for s in (-1,1):
            p=X*2.71*s
            box(m,p+Y*.32,(.093,1.392,.092),steel,STEEL)
            if near:
                box(m,p+Y*1.019,(.103,.019,.103),TIN*.774,STEEL)
                for level in [.38,.855]:
                    box(m,p+Y*level,(.12,.082,.117),DARK,TRIM)
                    screw(m,p+Y*level+Z*.061,Z,.012)
        rail(m,Y*.88,5.38,.082,.083,steel,TRIM)
        rail(m,Y*.38+X*2.491,.361,.066,.068,steel,STEEL)
        m.beam(X*2.56+Y*.366,X*(-2.59)+Y*.855,.064,.061,steel,STEEL,guide=Z)
        if near:
            for a in [-2.42,-2.11,2.17,2.48]:
                m.plate(X*a+Y*.88+Z*.042,X*.093,Y*.039,IVORY,TRIM)
    elif model=='Twin':
        # Two split rails approaching the California Riding and Hiking Trail.
        for i in range(3):
            p=X*(i-1)*2.285
            box(m,p+Y*.33,(.16,1.37,.157),WOOD*(.903+.081*i),BOARD)
            if near:
                box(m,p+Y*1.016,(.158,.012,.155),WOOD*1.157,TRIM)
        for i in range(2):
            for k in range(2):
                p=X*(i-.5)*2.285+Y*(.337+.424*k)
                rail(m,p,2.306,.117,.081,WOOD*(.924+.056*k),BOARD)
                if near:
                    for s in (-1,1):
                        for v in (-1,1):
                            screw(m,p+X*1.108*s+Z*.081*v,Z*v,.008)
    elif model=='CampPath':
        box(m,Y*.449,(.134,1.539,.121),BROWN,BOARD)
        p=board(m,Y*1.05+Z*.084,.534,.31,near)
        if near:
            label(m,p+Y*.07,'Trail Access',.454,.064)
            for i in (-1,0,1):
                k=p+X*.141*i-Y*.062
                m.plate(k,X*.043,Y*.041,RIM,TRIM)
                m.plate(k+Z*.001,X*.036,Y*.034,BROWN,TRIM)
                m.plate(k+Z*.002,X*.018,Y*.008,RIM,TRIM)
    return m.output()


def ryan_plate(near, panel):
    # Two exhibit surfaces on the east footpath. Use the four corners
    # of the printed page, excluding the photographed aluminium frames.
    # Images and UVs are documented in campgrounds.md. Subdivide into
    # strips to avoid a kink across the diagonal of the leaning board.
    m=Model()
    coat=rgb('3a3d40')
    border=rgb('222328')
    if panel=='Contact':
        wide=1.022
        tall=.569
        origin=Y*.917
        up=norm(Y*.506-Z*.863)
        out=norm(Y*.863+Z*.506)
        edge=.065
        source=[(47,439),(695,438),(648,66),(95,68)]
        uv=[(x/720.,(y*960/540-96)/1792.) for x,y in source]
    else:
        wide=.841
        tall=1.126
        origin=Y*1.569
        up=Y
        out=Z
        edge=.056
        source=[(193,503),(535,501),(550,25),(181,23)]
        uv=[((x*1536/720-128)/1280.,(688+y*1152/540)/1792.) for x,y in source]
    w=wide*.5
    h=tall*.5
    m.beam(origin-X*w,origin+X*w,tall,.048,coat,STEEL,guide=up)
    center=origin+.026*out
    def corner(u,v):
        def pair(i,j):
            return [(1-u)*a+u*b for a,b in zip(uv[i],uv[j])]
        return [(1-v)*a+v*b for a,b in zip(pair(0,1),pair(3,2))]
    # Ryan is the 960 by 1344 region at top left. The two Hidden
    # Valley boards have separate space below and to its right.
    uv=[(u*960/1440,v*1344/1920) for u,v in uv]
    steps=7 if near else 1
    for row in range(steps):
        lo,hi=row/steps,(row+1)/steps
        p=center+up*h*(lo+hi-1.)
        m.plate(p,X*w,up*(h/steps),IVORY,.852,
                [corner(0,lo),corner(1,lo),corner(1,hi),corner(0,hi)])
    for s in (-1,1):
        p=X*(w+edge*.41)*s
        if panel=='Contact':
            box(m,p+.346*Y,(edge,1.124,.069),coat,STEEL)
            a=origin+p-up*(h+.024)
            b=origin+p+up*(h+.024)
        else:
            a=p-Y*.274
            b=p+Y*2.16
        m.beam(a,b,edge,.081,coat,STEEL,guide=X)
        lip=center+up*s*(h+.005)
        m.beam(lip-w*X,lip+w*X,.027,.027,border,TRIM,guide=up)
        if near:
            footing(m,p,edge+.036,.137)
            side=center+X*(w-.001)*s
            m.beam(side-h*up,side+h*up,.013,.019,border,TRIM,guide=X)
            for level in [.12,.87]:
                screw(m,a+level*(b-a)+out*.041,out,.005)
    return m.output()


def foot_post(near, climb):
    m=Model()
    top=1.928 if climb else 1.421
    box(m,Y*(top-.26)*.5,(.116,top+.26,.096),BROWN,BOARD)
    if near:
        p=Y*(top-.17)+Z*.064
        box(m,p,(.167,.175,.036),IVORY,TRIM)
        c=p+Z*.021
        if climb:
            c-=Y*.017
            for s in (-1,1):
                m.tube([c+X*s*.054-Y*.032,c+X*.008+Y*.041],.009,DARK,STEEL,5)
            m.oval(c+Y*.067,(.022,.018,.005),DARK,TRIM,sides=9,segments=4)
            box(m,Y*(top-.48)+Z*.053,(.072,.066,.018),RIM,TRIM)
        else:
            # Pictogram on the post to the right of the trail.
            m.plate(c-.005*Y,X*.034,Y*.013,DARK,STEEL)
            m.plate(c+.029*X+Y*.016,.013*X,.013*Y,DARK,STEEL)
            m.plate(c+.041*X+Y*.013,.013*X,.005*Y,DARK,STEEL)
            m.tube([c-.031*X,c-.048*X+.031*Y],.004,DARK,STEEL,4)
            for s in (-1,1):
                leg=c+.028*s*X
                m.tube([leg,leg-.038*Y],.006,DARK,STEEL,4)
            m.tube([c+.003*Z+.069*(X*cos(i*pi/16)+Y*sin(i*pi/16))
                    for i in range(33)],.008,RED,TRIM,6)
            m.tube([c+.006*Z+s*.049*(X-Y) for s in (-1,1)],.008,RED,TRIM,6)
        for sign in (-1,1):
            screw(m,p+Z*.019+Y*.078*sign,Z,.004)
    return m.output()


def build(lib):
    for key in ('Contact','Ranch'):
        lib.add('pitch'+key+'Guide',56,[ryan_plate(n,key) for n in (True,False)])
    for key in ('East','Dogs'):
        lib.add('pitch'+key+'Post',56,[foot_post(n,key=='East') for n in (True,False)])
    for key in ('BikeNote','Slats','RanchGate','Twin','CampPath'):
        lib.add('pitch'+key,56,[ryan(n,key) for n in (True,False)])
    for key in ('White','Flora','Sites','Speed','Stop','One','Small'):
        lib.add('pitch'+key,56,[rules(n,key) for n in (True,False)])
    for key,fn in [('Waste',trough),('FenceBin',lambda n:trough(n,True)),('Tap',tap),('Mesh',mesh)]:
        lib.add('pitch'+key,56,[fn(n) for n in (True,False)])
