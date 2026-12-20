"""Joshua Tree campground furnishings. Units are metres.

Every sign can be moved independently of its picnic area. Its plate, clip,
corners, folded receipt and the numerals have different surface finishes.
All pieces share the entrance kit's steel, granite aggregate and lumber.
"""
from math import cos, sin, pi
import numpy as np
from craft import Model, X, Y, Z, O, rgb, norm, face, cross
from wawona import box
from hidden_valley import type_line
from quarters import STEEL, TRIM, BOARD, CAST, TIN, IVORY, BLOCK, PLASTER
from queen import WOOD, IRON, EDGE, CEMENT, FRAME, STAIN, RUST
from lettershop import LETTERS

BROWN = rgb('512913')
RECESS = rgb('36251e')
GRIT = rgb('b5a189')
BLACK = rgb('242225')
BOLT = rgb('a4a09a')


def footing(m, p, w, d):
    # Feet disappear into sand. Do not let an entire footing float between
    # two terrain samples or put the seat boards at the height of an RV.
    box(m, p-Y*.115, (w+.04,.276,d+.04), rgb('897965'), CAST)


def rail(m, p, w, h, d, tone, skin=CAST):
    m.beam(p-X*w*.5, p+X*w*.5, h, d, tone, skin, guide=Y, chamfer=.064)


def screw(m, at, axis=Z, r=.009):
    m.tube([at-.002*axis,at+.004*axis,at+.007*axis],[r*1.19,r*1.19,r*.7],BOLT,TRIM,7,True)


def seat(m, near, p, w, h=.434):
    if near:
        rail(m,p+Y*(h-.034),w-.032,.069,.306,rgb('8c8074'))
        rail(m,p+Y*h,w,.079,.35,GRIT)
    else:
        box(m,p+Y*h,(w,.105,.345),GRIT,CAST)
    for side in (-1,1):
        a=p+X*(side*w*.344)
        box(m,a+Y*.067,(.158,h+.222,.282),CEMENT*.875,CAST)
        if near:
            footing(m,a,.16,.28)
            box(m,a+Y*(h-.081),(.206,.062,.298),CEMENT*.726,CAST)
            for t in (-1,1):
                screw(m,a+Y*(h+.039)+Z*t*.112,Y,.013)


def picnic(near):
    m=Model()
    for t in (-1,1):
        seat(m,near,Z*t*.732,2.307)
        p=X*t*.794
        box(m,p+Y*.241,(.158,.901,.436),CEMENT*.843,CAST)
        box(m,p+Y*.132,(.167,.181,1.618),CEMENT*.943,CAST)
        if near:
            rail(m,p+Y*.628,.164,.081,.547,rgb('867769'))
            for r in (-1,1):
                screw(m,p+(X*t*.084+Z*r*.545)+Y*.146,X*t,.022)
    if near:
        rail(m,Y*.701,2.275,.094,.732,rgb('9c8b71'))
        rail(m,Y*.756,2.384,.109,.834,rgb('c3ad91'))
        for x in (-.794,.794):
            for z in (-.265,.265):
                screw(m,X*x+Z*z+Y*.8105,Y,.011)
    else:
        box(m,Y*.729,(2.372,.155,.818),GRIT,CAST)
    return m.output()


def bench(near):
    m=Model()
    seat(m,near,O,1.87,.417)
    return m.output()


def cylinder(m, y0, y1, r, color, sides):
    m.tube([Y*y0,Y*y1],r,color,STEEL,sides,True)


def fire(near, drum=False):
    m=Model()
    # A hollow steel hoop. The inside is a second, blackened piece of
    # metal. Leave the open top and the cutout vents visible at eye level.
    n=48 if near else 14
    cylinder(m,-.144,.033,.435,rgb('49403a'),n)
    cylinder(m,.028,.044,.398,rgb('695e54'),n)
    rim=.459 if drum else .287
    outside=rgb('646162') if drum else rgb('464240')
    for j in range(n):
        a=2*pi*j/n
        b=2*pi*(j+1)/n
        p,q=face(a),face(b)
        out=face((a+b)*.5)
        low=.111 if near and not drum and j%4==0 else -.077
        tint=outside*(1+.101*cos(7*a))
        def loop(r,h):return p*r+Y*h,q*r+Y*h
        def skirt(r,y,z,t,normal):
            i,k=loop(r,y)
            l,u=loop(r,z)
            m.quad([k,i,l,u] if normal>0 else [i,k,u,l],out*normal,t,STEEL)
        skirt(.442,low,rim,tint,1)
        skirt(.425,low,rim,BLACK,-1)
        a0,b0=loop(.425,rim)
        a1,b1=loop(.442,rim)
        m.quad([a0,b0,b1,a1],Y,FRAME,STEEL)
        if near and low>0:
            skirt(.442,.026,.058,RUST*.84,1)
        if near:
            # Rolled upper lip and oxide stains.
            skirt(.449,rim-.02,rim-.002,rgb('595354'),1)
            if j%8==3:
                screw(m,out*.44+Y*.211,out,.014)
    if near:
        for i in range(13):
            d=face(i*2.4)
            pos=d*(.068+.103*(1+cos(i*17)))+.063*Y
            m.oval(pos,np.array([.064,.036,.045])*(1+.3*sin(i)),rgb(['39322d','2e2a2a','94877b'][i%3]),CAST,
                   sides=5,segments=3,grain=.23)
        for a in ((2.13,5.27) if drum else (.46,3.587)):
            v=face(a)
            u=cross(v,Y)
            h=v*.482+Y*.213
            m.tube([h-u*.093-v*.052,h-u*.093,h+u*.093,h+u*.093-v*.052],.012,IRON,STEEL,7)
    if drum:
        # The grate at Black Rock 32 and 48 drops forward and hooks
        # over the rim by two little ears. Standoff from the ground.
        up=norm(Y-.274*Z)
        bottom=.012*Y+.598*Z
        top=bottom+up*.499
        wire=rgb('282421')
        for side in (-1,1):
            p=top+side*X*.293
            foot=bottom+side*X*.293
            m.tube([foot,p,p-Z*.161,p-Z*.179-Y*.074],.014,wire,STEEL,7 if near else 4)
            if near:
                m.tube([foot+up*.112,foot+up*.112+X*side*.107,foot+up*.189+X*side*.107,foot+up*.189],
                        .011,IRON,STEEL,6)
        for i in range(13 if near else 6):
            p=bottom+up*(.021+i*(.037 if near else .087))
            m.tube([p-X*.292,p+X*.292],.009 if near else .015,wire,STEEL,6 if near else 4)
        if near:
            for j in range(17):
                angle=j*2.401
                tip=face(angle)
                p=tip*.442+Y*(.167+.201*sin(angle*2.03)**2)
                m.oval(p,np.array([.013,.022,.012]),rgb('211e20'),STEEL,sides=5,segments=3)
    return m.output()


def grate(near):
    """Swing-away grate. The hinge sits on the ring's far lip (+X).
    The slope stays a little proud of the open rim even in silhouette.
    """
    m=Model()
    def rod(a,b,r=.015,shade=IRON):
        m.tube([a,b],r,shade,STEEL,8 if near else 5,True)
    def at(x,z):
        return X*x+Z*z+Y*(.344+.273*(.367-x))
    for side in [-1,1]:
        z=.204*side
        rod(X*.397+Z*z+Y*.11,at(.369,z),.026)
        rod(at(.369,z-.03),at(.369,z+.03),.036,FRAME)
        if near:
            screw(m,at(.371,z+.034*side),Z*side,.017)
            rod(at(.062,.36*side),at(.063,.435*side),.011,FRAME)
        rod(at(-.412,.361*side),at(.369,.361*side),.021)
    rod(at(.369,-.394),at(.369,.394),.023)
    rod(at(-.412,-.37),at(-.412,.37),.022,IRON)
    for x in np.linspace(-.34,.31,14 if near else 7):
        rod(at(x,-.362),at(x,.362),.012 if near else .018,BLACK*1.127)
    if near:
        m.tube([at(-.412,-.136),at(-.508,-.136),at(-.508,.136),at(-.412,.136)],.016,FRAME,STEEL,7)
        rod(at(-.508,-.093),at(-.508,.093),.024)
    return m.output()


def sunken(near):
    # Low horseshoe-shaped firebox. Grate at the closed end, the front
    # half open for wood. Cottonwood photo 05, Black Rock NPS site 21.
    m=Model()
    n=24 if near else 8
    ring=[-X*.534-Z*.444,X*.534-Z*.444]
    for j in range(n+1):
        ring.append(X*.534*cos(j*pi/n)+Z*(.063+.427*sin(j*pi/n)))
    floor=Y*.013
    for i,a in enumerate(ring):
        b=ring[(i+1)%len(ring)]
        v=norm(cross(Y,b-a))
        oxide=rgb('59342b')*(.894+.18*sin(1.47*i))
        q=v*.019
        m.quad([a-.156*Y,a+Y*.155,b+Y*.155,b-.156*Y],v,oxide,STEEL)
        m.quad([a-q+Y*.155,a-q-.156*Y,b-q-.156*Y,b-q+Y*.155],-v,BLACK,STEEL)
        m.quad([a+Y*.155,a-q+Y*.155,b-q+Y*.155,b+Y*.155],Y,FRAME,STEEL)
        # Non-degenerate ash bed triangles.
        m.quad([floor+a,floor+.018*a,floor+.018*b,floor+b],Y,rgb('554a47')*(1.+.16*sin(i)),CAST)
        if near:
            m.quad([a+Y*.118+v*.002,a+Y*.155+v*.002,b+Y*.155+v*.002,b+Y*.118+v*.002],v,IRON,STEEL)
    for sign in (-1,1):
        end=X*.537*sign
        box(m,end+Y*.166-Z*.24,(.022,.138,.421),BLACK,STEEL)
        if near:
            p=end*1.12+Y*.18-Z*.239
            m.tube([p-end*.125-Z*.064,p-Z*.064,p+Z*.064,p-end*.125+Z*.064],.012,TIN*.7,TRIM,7)
            screw(m,end+Y*.212-Z*.415,sign*X,.012)
    for z in (-.433,-.05):
        box(m,Y*.181+Z*z,(1.072,.106,.025),IRON,STEEL)
    if near:
        for j in range(12):
            p=Y*.226+Z*(-.412+j*.031)
            m.tube([p-X*.535,p+X*.535],.009,IRON*(1.+.16*cos(j)),STEEL,6)
        for i in range(23):
            pos=X*(sin(i*1.874)*.388)+Z*(.06+cos(i*3.49)*.222)+Y*.033
            m.oval(pos,np.array([.057,.025,.044])*(1.+.356*sin(i)),rgb(['514339','211e1e','988977'][i%3]),
                   CAST,sides=5,segments=3,grain=.23)
    else:
        box(m,Y*.216-Z*.243,(1.07,.029,.376),BLACK,STEEL)
    return m.output()


def lift_rack(near, hitch=False):
    m=Model()
    metal=IRON if hitch else rgb('aaa49a')
    span=1.33 if hitch else 1.397
    h=.935 if hitch else .823
    n=10 if near else 6
    if hitch:
        m.tube([X*u*span+Y*h for u in (-1,1)],.0305,metal,STEEL,n,True)
        for t in (-1,1):
            p=X*t*(span-.061)
            m.tube([p-Y*.24,p+Y*h],.032,metal,STEEL,n,True)
            if near:
                m.tube([p+Y*(h-.094),p+Y*(h-.042)],.041,TIN*.483,TRIM,n)
                screw(m,p+Z*.04+Y*(h-.065),Z,.012)
    else:
        # Ryan #32. A single bowed rail, wheel slots and two spread feet.
        m.tube([-X*span-Y*.18,-X*span+Y*(h-.092),-X*(span-.063)+Y*h,X*(span-.063)+Y*h,
                X*span+Y*(h-.092),X*span-Y*.18],.032,metal,TRIM,n,True)
        for y in (.116,.671):
            m.tube([X*t*span+Y*y for t in (-1,1)],.019,metal,TRIM,n)
        for t in (-1,1):
            p=X*t*span
            m.tube([p-Z*.495,p+Z*.495],.035,metal,TRIM,n,True)
            for s in (-1,1):
                m.tube([p+Z*s*.494,p+Y*(h-.056)],.017,metal,TRIM,n)
        for j in range(7):
            p=X*(j-3)*.416
            for s in (-1,1):
                q=p+s*.071*X
                m.tube([q+Y*.116,q+Y*(h-.028)],.012,metal,TRIM,6)
    return m.output()


def grill(near):
    m=Model()
    cylinder(m,-.227,.039,.173,rgb('67564b'),10)
    cylinder(m,.013,.686,.071,IRON,12)
    cylinder(m,.059,.111,.087,FRAME,12)
    box(m,Y*.652,(.818,.036,.583),BLACK,STEEL)
    box(m,Y*.779-Z*.287,(.837,.272,.021),IRON,STEEL)
    for t in (-1,1):
        x=X*t*.411
        box(m,x+Y*.787,(.021,.293,.596),IRON,STEEL)
        if near:
            for h in (.685,.824,.933):
                m.tube([x+Y*h+Z*z for z in (-.307,.32)],.013,FRAME,STEEL,7,True)
            for z in (-.26,.249):
                screw(m,x*1.025+Y*.776+Z*z,X*t,.014)
            p=Y*.852+x*1.22
            m.tube([p-Z*.13-x*.235,p-Z*.13,p+Z*.13,p+Z*.13-x*.235],.012,TIN,STEEL,6)
            for i in range(7):
                q=p+Z*(i-3)*.032
                m.tube([q-.011*Z,q+.011*Z],.023,IRON,STEEL,6)
    if near:
        for h in (.703,.864):
            for x in (-.381,.381):
                m.tube([Y*h+X*x+Z*z for z in (-.281,.291)],.013,TIN*.62,TRIM,7,True)
            for j in range(16):
                p=Z*(j*.035-.263)+Y*h
                m.tube([p-X*.401,p+X*.401],.0087,IRON*(1.287+.398*cos(j)),STEEL,5)
    else:
        box(m,Y*.852,(.804,.021,.55),FRAME,STEEL)
    return m.output()


def stake(near, slip, region=None):
    m=Model()
    white=region in ('black','cotton')
    wood=rgb('ddd9c8') if white else rgb('a47854')
    if near:
        m.beam(-Y*.316,Y*1.073,.154,.13,wood,BOARD,guide=X,chamfer=.084)
        box(m,Y*.044,(.16,.069,.134),wood*.723,BOARD)
        for x in (-.056,.048):
            a=Y*1.012+X*x+Z*.066
            m.plate(a+Y*.017,X*.0013,Y*.027,STAIN*.76,STEEL)
    else:
        box(m,Y*.402,(.152,1.34,.131),wood,BOARD)
    center=Y*.9
    # Both approaches can read a post, even at a fork in the sand.
    for t in (-1,1):
        p=center+Z*.082*t
        box(m,p,(.31,.22,.036),IVORY,STEEL)
        box(m,p+Z*.019*t,(.294,.204,.006),rgb('b25128') if region=='cotton' else BROWN,STEEL)
        if near:
            for x in (-.127,.127):
                screw(m,p+Z*.022*t+X*x,Z*t,.005)
        if slip:
            mark=Z*t*.069+Y*.577
            box(m,mark,(.144,.196,.008),rgb('ecd7ae'),STEEL)
            box(m,mark+Z*t*.007+Y*.061,(.144,.072,.006),rgb('e2ddcc') if white else rgb('cb4922'),STEEL)
            if near:
                for i in range(3):
                    m.plate(mark+Z*t*.006-Y*(.013+.024*i),X*t*.047,Y*.0021,rgb('72584a'),STEEL)
        if near:
            p=Z*.074*t+Y*.696
            m.tube([p-X*.058,p+X*.058],.012,FRAME,TRIM,7,True)
            box(m,p+Z*t*.008-Y*.021,(.045,.052,.021),TIN,TRIM)
            screw(m,p+Z*t*.019,Z*t,.007)
    return m.output()


def palapa(near, w=7.6, d=5.9):
    # The grouped sites have shallow, seamed sheet roofs with brown
    # pipe posts slightly inset. Keep the swept floor open on every side.
    m=Model()
    span=w*.5-.91
    side=d*.5-.987
    columns=[-span,0.,span] if w>10 else [-span,span]
    from quarters import DARK
    skin=rgb('d4c6b8')
    metal=rgb('523f31')
    box(m,-Y*.18,(w-1.381,.504,d-1.624),rgb('baa692'),CAST)
    box(m,Y*2.313,(w,.101,d),skin,TRIM)
    for t in (-1,1):
        p=Z*(d*.5-.012)*t
        box(m,p+Y*2.294,(w+.02,.113,.047),skin*.798,TRIM)
        q=X*t*(w*.5-.012)
        box(m,q+Y*2.291,(.052,.12,d+.048),skin*.74,TRIM)
        if near:
            rail(m,p+Y*2.348,w+.027,.018,.061,skin*1.025,TRIM)
            box(m,q+Y*2.348,(.063,.017,d+.056),skin*1.025,TRIM)
            for h in (2.242,2.322):
                box(m,q+Y*h,(.056,.011,d+.052),skin*.646,TRIM)
            for sx in (-1,1):
                box(m,X*sx*(w*.5-.107)+Z*side*t+Y*2.211,(.011,.087,.085),DARK,STEEL)
        box(m,Z*side*t+Y*2.211,(w-.22,.116,.108),metal,STEEL)
        for x in columns:
            u=Z*side*t+X*x
            m.tube([u-Y*.032,u+Y*2.19],.053,metal,STEEL,12 if near else 6,True)
            if near:
                for h in (.085,2.129):
                    box(m,u+Y*h,(.213,.028,.193),metal*.774,STEEL)
                    for j in (-1,1):
                        screw(m,u+Z*.069*j+X*.079+Y*(h+.015),Y,.014)
                m.tube([u+Y*.071,u+Y*.181],.075,IRON,STEEL,9)
                box(m,u+Y*2.193,(.319,.156,.153),metal*1.072,STEEL)
                for j in (-1,1):
                    screw(m,u+Z*.076*t+X*.112*j+Y*2.184,Z*t,.019)
    if near:
        # A rolled ridge between each pair of folded sheet panels.
        sheets=round(w/.55)
        for j in range(1,sheets):
            q=X*(w*(j/sheets-.5))
            box(m,q+Y*2.365,(.041,.023,d-.059),skin*.913,TRIM)
            box(m,q+Y*2.269,(.037,.022,d-.054),skin*.73,TRIM)
            if j%3==1:
                box(m,q+Y*2.224,(.057,.078,d-.078),metal,STEEL)
            if j%2:
                for t in (-1,1):
                    screw(m,q+Z*(d*.5+.012)*t+Y*2.295,Z*t,.012)
        for q in columns:
            m.plate(X*q+Y*.0726,X*.008,Z*(d*.5-.826),rgb('8e7b69'),CAST)
    return m.output()


def plaque(near):
    m=Model()
    box(m,O,(.239,.089,.011),IVORY,STEEL)
    box(m,Z*.0057,(.23,.082,.004),BROWN,STEEL)
    if near:
        for t in (-1,1):
            screw(m,Z*.007+X*t*.104,Z,.005)
    return m.output()


def digit(letter):
    # Numerals are real geometry instead of hundreds of unique textures.
    m=Model()
    type_line(m,O,letter,.079,.134)
    return m.output()


def polygon(m, points, y, depth, tone, skin=CAST, edge=None):
    """Pour a concave horizontal slab, with no fan outside the outline."""
    rim = [X*x+Y*y+Z*z for x,z in points]
    def signed(a,b,c):
        return cross(b-a,c-a)[1]
    if sum(signed(O,a,b) for a,b in zip(rim,rim[1:]+rim[:1]))<0:
        rim.reverse()
    count=len(rim)
    corners=list(range(count))
    base=len(m.p)
    for i,a in enumerate(rim):
        m.point(a,Y,tone*(1+.031*sin(1.71*i)),skin,(a[0]*.23,a[2]*.23))
    while len(corners)>=3:
        for j,b in enumerate(corners):
            a,c=corners[j-1],corners[(j+1)%len(corners)]
            A,B,C=rim[a],rim[b],rim[c]
            if signed(A,B,C)<=0:
                continue
            if any(signed(A,B,rim[d])>=0 and signed(B,C,rim[d])>=0 and signed(C,A,rim[d])>=0
                   for d in corners if d not in (a,b,c)):
                continue
            m.f.append((base+a,base+b,base+c))
            corners.pop(j)
            break
        else:
            raise ValueError('Intersecting outline')
    for a,b in zip(rim,rim[1:]+rim[:1]):
        n=norm(cross(b-a,-Y))
        m.quad([a,b,b-Y*depth,a-Y*depth],n,tone*.813 if edge is None else edge,skin)


def cove(near):
    # Concrete terrace at Indian Cove 1. The dogleg at the left leads
    # through a cleft to the raised hearth. Coordinates relative to the
    # drawn apron centre. A single pour spans the car and the picnic area.
    m=Model()
    tone=rgb('b28a6b')
    def local(x,z):
        return round(x-1360,3),round(z+8717,3)
    pts=[local(x,z) for x,z in [
        (1356,-8716.38),(1356.3,-8718.3),(1356.68,-8719.85),(1356.73,-8720.84),
        (1355.21,-8722.44),(1355.84,-8724.7),(1356.96,-8725.55),(1357.91,-8725.12),
        (1358.16,-8723.61),(1359.21,-8722.06),(1360.27,-8720.54),(1363.98,-8719.69),
        (1365.75,-8718.81),(1366.46,-8713.32),(1365.65,-8709.48),(1360.15,-8709.92),
        (1359.55,-8713.34),(1359.11,-8714.28),(1357.38,-8715.26)]]
    polygon(m,pts,.029,.286,tone)
    if near:
        # A much fainter contraction joint across the grain of the slab.
        for x,z,u,v in [(1359.32,-8714.15,1366.19,-8713.58),
                        (1362.29,-8719.84,1361.52,-8714.06),
                        (1356.8,-8720.76,1360.1,-8720.46),
                        (1355.86,-8722.84,1357.98,-8723.38)]:
            a,b=local(x,z)
            c,d=local(u,v)
            p,q=a*X+b*Z,c*X+d*Z
            t=norm(cross(Y,q-p))
            m.plate((p+q)*.5+.032*Y,(q-p)*.5,t*.009,tone*.698,CAST)
    return m.output()


def plinth(near):
    m=Model()
    n=44 if near else 12
    tint=rgb('bb926d')
    m.tube([-.103*Y,.221*Y,.247*Y],[.654,.623,.598],tint,CAST,n,True)
    m.tube([Y*.244,Y*.254],.516,rgb('75665c'),CAST,n,True)
    # The grate hangs from a folded steel backplate on the north rim.
    box(m,Y*.475-Z*.398,(.206,.472,.058),BLACK,STEEL)
    for t in (-1,1):
        x=X*t
        box(m,x*.123+Y*.473-Z*.417,(.038,.445,.079),IRON,STEEL)
        box(m,x*.231+Y*.668-Z*.168,(.037,.04,.621),BLACK,STEEL)
    for d in (-.456,.136):
        box(m,Y*.673+Z*d,(.512,.046,.034),IRON,STEEL)
    if near:
        for i in range(11):
            x=.044*(i-5)*X
            m.tube([x+Y*.68-Z*.46,x+Y*.68+Z*.142],.008,IRON*1.26,STEEL,6)
        for i in range(4):
            box(m,Z*(-.452)+Y*(.511+.048*i),(.162,.018,.019),FRAME,STEEL)
        for side in (-1,1):
            m.tube([Y*.667+X*.23*side-Z*.452,Y*.664+X*.263*side-Z*.452,
                    Y*.663+X*.306*side-Z*.476],.014,IRON,STEEL,7)
            screw(m,face(side*1.11)*.573+Y*.251,Y,.012)
    else:
        box(m,Y*.683-Z*.168,(.5,.02,.562),IRON,STEEL)
    return m.output()


def bollard(near):
    m=Model()
    m.beam(-Y*.347,Y*.921,.153,.153,rgb('92552c'),BOARD,guide=X,chamfer=.103)
    if near:
        box(m,Y*.918,(.143,.009,.143),rgb('c89257'),BOARD)
        for r,x in [(.029,-.015),(.019,-.016),(.012,-.013)]:
            ring=[x*X+Y*.924+face(i*pi/7)*r for i in range(15)]
            m.tube(ring,.0019,BROWN,BOARD,4)
        for z,dx,h in [(.077,-.014,.881),(-.077,.026,.639)]:
            p=Z*z+X*dx+Y*h
            m.quad([p-X*.002,p+X*.002,p+X*.014+Y*.054,p+X*.008+Y*.054],Z,BROWN,BOARD)
    return m.output()


def build(lib):
    for key,fn in [('Table',picnic),('Grate',grate),('Bench',bench),('Plate',plaque),('Barbecue',grill),('Ring',fire),('Drum',lambda n:fire(n,True)),
                   ('Shade',palapa),('Wide',lambda n:palapa(n,9.5,7.7)),('Long',lambda n:palapa(n,13,7.7)),
                   ('Terrace',cove),('Bollard',bollard),('Raised',plinth),
                   ('Firebox',sunken),('Rack',lift_rack),('Rail',lambda n:lift_rack(n,True)),
                   ('Ivory',lambda n:stake(n,True,'black')),('Chalk',lambda n:stake(n,False,'cotton')),
                   ('Slip',lambda n:stake(n,True)),('Stake',lambda n:stake(n,False))]:
        lib.add('pitch'+key,56,[fn(near) for near in (True,False)])
    for glyph in '0123456789ABG':
        assert glyph in LETTERS, glyph
        lib.add('pitchLetter'+glyph,56,[digit(glyph)])
