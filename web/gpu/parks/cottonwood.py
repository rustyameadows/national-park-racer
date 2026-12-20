"""Cottonwood, based on the park photo set and measured group area.

Metres. Table long edge along x. Small signs and taps face +z.
Only hard, collision-relevant parts are carried to the far level.
"""
from math import cos, sin, pi
from craft import Model, X, Y, Z, O, rgb, norm, cross
from desks import label
from quarters import CAST, STEEL, TRIM, BOARD, IVORY, DARK
from queen import STAIN, FRAME, IRON
from campgrounds import screw, rail
from wawona import box

PALE=rgb('ecd4b7')
SLAB=rgb('bc987d')
RED=rgb('ab3326')
BLUE=rgb('184387')


def bracket(m, p, profile, width, tint):
    """Extrude the concave cast leg in the yz plane."""
    rim=[p+Z*z+Y*y for z,y in profile]
    def area(a,b,c):
        return cross(b-a,c-a)[0]
    if sum(area(p,a,b) for a,b in zip(rim,rim[1:]+rim[:1]))<0:
        rim.reverse()
    for side in (-1,1):
        remaining=list(range(len(rim)))
        start=len(m.p)
        for a in rim:
            m.point(a+X*(side*width*.5),X*side,tint,CAST,(a[2],a[1]))
        while len(remaining)>=3:
            for j,b in enumerate(remaining):
                a,c=remaining[j-1],remaining[(j+1)%len(remaining)]
                A,B,C=rim[a],rim[b],rim[c]
                if area(A,B,C)<=0:continue
                if any(area(A,B,rim[k])>=0 and area(B,C,rim[k])>=0 and area(C,A,rim[k])>=0
                       for k in remaining if k not in (a,b,c)):continue
                m.f.append((start+a,start+b,start+c) if side>0 else (start+a,start+c,start+b))
                remaining.pop(j)
                break
            else:raise ValueError('Crossed Cottonwood bracket')
    d=X*width*.5
    for a,b in zip(rim,rim[1:]+rim[:1]):
        m.quad([a+d,b+d,b-d,a-d],norm(cross(b-a,-X)),tint*.863,CAST)


def picnic(near):
    # NPS 05. Two webs carry both benches. Their lower arms lift out of
    # the sand in a curve. The overhangs are deliberately unequal.
    m=Model()
    rail(m,Y*.705,2.205,.089,.793,PALE)
    for side in (-1,1):
        n=Z*side
        rail(m,n*.659+Y*.379,1.984,.085,.29,PALE*.964)
        p=X*side*.637
        box(m,p-Y*.052,(.145,.159,.736),SLAB*.667,CAST)
        if near:
            half=[(.183,-.112),(.224,.069),(.329,.114),(.504,.114),(.59,.182),
                  (.614,.233),(.67,.28),(.77,.3),(.772,.347),(.529,.347),
                  (.517,.243),(.214,.232),(.214,.574),(.279,.636),(.346,.67)]
            bracket(m,p,half+[(-x,y)for x,y in half[::-1]],.132,SLAB)
            for k in (-1,1):
                screw(m,p+X*side*.065+Z*k*.58+Y*.284,X*side,.013)
                screw(m,p+X*side*.065+Z*k*.133+Y*.555,X*side,.012)
                m.plate(p+Z*k*.656+Y*.422,X*.067,Z*.103,SLAB*.875,CAST)
            # The tabletop paint shows shallow scorer lines in grazing light.
            for j in (-1,1):
                u=p+Z*.224*j+Y*.750
                screw(m,u,Y,.006)
        else:
            box(m,p+Y*.313,(.138,.71,.47),SLAB,CAST)
            box(m,p+Y*.161,(.138,.143,1.173),SLAB,CAST)
            for k in (-1,1):box(m,p+Z*k*.594+Y*.24,(.138,.212,.186),SLAB,CAST)
    if near:
        for k in (-1,0,1):m.plate(Y*.75+Z*k*.196,X*1.084,Z*.0023,SLAB*.745,CAST)
    return m.output()


def placard(near,n):
    # Recorded only on the outer right post of each numbered ramada.
    m=Model()
    rail(m,O,.31,.338,.029,rgb('59311e'),BOARD)
    if near:
        for t in (-1,1):
            box(m,Y*(t*.158)+Z*.015,(.292,.004,.002),IVORY,STEEL)
            box(m,X*(t*.146)+Z*.015,(.004,.319,.002),IVORY,STEEL)
            screw(m,Z*.015+Y*(t*.14),Z,.006)
        for title,y,w,h in [('Group',.086,.241,.047),('Site',.002,.159,.048),(str(n),-.091,.053,.061)]:
            label(m,Z*.017+Y*y,title,w,h,IVORY,.062)
        for y in (-.091,.09):
            box(m,-Z*.051+Y*y,(.088,.022,.089),IRON,STEEL)
    return m.output()


def reservation(near):
    # A small notice on two boards. No invented rates or contact details.
    m=Model()
    red=rgb('894938')
    box(m,Y*.628,(.14,1.55,.139),red,BOARD)
    for s in (-1,1):
        m.beam(Y*1.453,Y*1.392+X*s*.066,.139,.028,red,BOARD,guide=Z)
        rail(m,Y*(1.21+.071*s)+Z*.084,.802,.14,.044,red*(.89+.072*s),BOARD)
    p=Y*1.21+Z*.108
    box(m,p-X*.198,(.313,.227,.004),rgb('eee9df'),STEEL)
    box(m,p+X*.233,(.143,.117,.004),rgb('e4d9cb'),STEEL)
    if near:
        for s in (-1,1):
            for t in (-1,1):
                screw(m,p+X*(s*.047)+Y*(t*.076),Z,.009)
                screw(m,p-X*.198+X*s*.146+Y*t*.102,Z,.004)
        for row,w,y in [('Camping at group',.269,.08),('sites by',.132,.048),('reservation only',.251,.018)]:
            label(m,p-X*.198+Z*.004+Y*y,row,w,.018,DARK,.096)
        for i,w in enumerate([.108,.123,.082,.118,.097]):
            m.plate(p-X*.198+Z*.004-Y*(.021+i*.013),X*w,Y*.0018,FRAME,STEEL)
        for s in (-1,1):
            a=p+X*.233+Z*.005
            m.beam(a+Y*.037+X*s*.009,a+X*s*.035-Y*.027,.007,.005,DARK,STEEL,guide=Z)
    return m.output()


def guard(near):
    # Wire around a transplant, held by a skinny stake with a faded cap.
    # Remain permeable to a kart. Omit fine wires in the distant mesh.
    m=Model()
    rust=rgb('846550')
    p=X*.209+Z*.024
    m.tube([p-.109*Y,p+Y*.672],.008,rust,STEEL,6,True)
    box(m,p+Y*.673,(.052,.044,.039),RED,TRIM)
    box(m,p+Y*.696,(.057,.009,.043),rgb('e5b69b'),TRIM)
    if near:
        def point(j,k):
            a=j*pi/9
            r=.202+.021*cos(3*a+1.27)+.012*sin(7*a-.24*k)+.009*sin(1.82*k+4*a)
            return X*(r*cos(a)+.024*k/9)+Z*(r*sin(a)-.029*k/9)+Y*(k/9*(.583+.041*sin(4*a))-.012)
        wire=rgb('817467')
        for j in range(18):
            m.tube([point(j,k)for k in range(10)],.0025,wire,STEEL,3)
        for k in range(10):
            m.tube([point(j,k)for j in range(19)],.0028 if k in (0,9) else .0019,wire*.79,STEEL,3)
        for j in range(5):
            t=Y*.019+X*(sin(j*4)*.051)+Z*(cos(j*4)*.051)
            m.beam(t-Y*.04,t+Y*.07+X*.031,.045,.014,rgb('73633b'),CAST)
    return m.output()


def riser(near):
    m=Model()
    pipe=rgb('5d574d')
    m.tube([Y*h for h in (-.14,.496,.552,.832,.872)],[.048,.048,.039,.032,.03],pipe,STEEL,10,True)
    m.tube([Y*.543,Y*.885],.0353,BLUE,STEEL,12,True)
    m.tube([Y*.689,Y*.701+Z*.101,Y*.706+Z*.148,Y*.639+Z*.16],.023,BLUE,STEEL,10,True)
    m.tube([Y*.883-Z*.109,Y*.883+Z*.063],.016,BLUE,TRIM,9,True)
    if near:
        m.tube([Y*.521,Y*.569],.049,FRAME,STEEL,13,True)
        m.tube([Y*.659+Z*.159,Y*.619+Z*.16],.028,rgb('b38d54'),TRIM,10,True)
        m.tube([Y*.839+X*.03,Y*.881+X*.051,Y*.882+X*.054-Z*.117],.009,BLUE,STEEL,8,True)
        box(m,X*.041+Y*.446,(.012,.096,.061),IVORY,TRIM)
    return m.output()


def tray(near,hatch=False):
    m=Model()
    w,d=(.54,.29) if hatch else (.55,.48)
    box(m,-Y*.067,(w,.147,d),rgb('b09e8a'),CAST)
    box(m,Y*.008,(w-.042,.014,d-.042),DARK,STEEL)
    if hatch:
        rail(m,Y*.016,w-.055,.019,d-.054,rgb('bcb3a2'),TRIM)
        if near:
            box(m,Y*.026,(.071,.004,.019),IRON,TRIM)
            for k in (-1,1):screw(m,Y*.025+Z*k*.097,Y,.011)
    elif near:
        for i in range(11):
            for j in range(9):
                x=.043*(i-5)+.007*sin(j*15-i)
                z=.044*(j-4)+.007*cos(7*i+j)
                stone=rgb('a59983')*(.79+.38*sin(i*26+j*9))
                q=X*x+Z*z
                m.tube([q+Y*.009,q+Y*(.023+.007*sin(39*i+j))],[.027,.016],stone,CAST,4,True)
    return m.output()



# The two reservation loops use planks on separate pedestals. The group
# ramadas have wider tables and cast benches, with different clearances.
PLANK=.789


def composite(near):
    m=Model()
    clay=rgb('ac8e79')
    for sign in [-1,1]:
        side=Z*sign
        t=X*(.639*sign)
        rail(m,side*.589+Y*.381,2.014,.065,.249,rgb('b1998d'),PLANK)
        if near:
            half=[(.137,-.175),(.227,-.158),(.223,.031),(.274,.096),
                  (.332,.146),(.396,.185),(.467,.203),(.586,.205),
                  (.645,.226),(.659,.268),(.66,.349),(.526,.349),
                  (.521,.29),(.362,.289),(.293,.324),(.274,.573),
                  (.314,.634),(.368,.665),(.375,.678)]
            # Cut an opening between the two uprights on each leg casting.
            profile=half+ [(.112,.678),(.146,.62),(.19,.593),(.19,.528),
                            (.153,.153),(.112,.099),(.066,.08),(0,.08),
                            (0,.012),(.132,.012)]
            for s in (-1,1):
                bracket(m,t,[(a*s,b) for a,b in profile],.13,clay)
                u=t+Z*s*.59+Y*.349
                box(m,u,(.138,.009,.209),clay*.74,STEEL)
                screw(m,t+Z*s*.218+X*sign*.065+Y*.473,X*sign,.011)
                screw(m,u+Y*.063,Y,.007)
            box(m,t+Y*.658,(.135,.04,.712),clay*.85,CAST)
        else:
            for v in (-.187,.187):
                box(m,t+Z*v+Y*.286,(.13,.788,.12),clay,CAST)
            box(m,t+Y*.29,(.13,.114,1.24),clay,CAST)
    if near:
        for i,tone in enumerate(['ae988a','b49e90','b39b89','bca698']):
            p=Z*((i-1.5)*.181)
            rail(m,p+Y*.708,2.109,.069,.176,rgb(tone),PLANK)
            for side in [-1,1]:
                q=p+X*(side*.639)+Y*.741
                m.tube([q,q+.0021*Y],.011,rgb('665047'),STEEL,10,True)
                screw(m,q,Y,.0064)
                m.plate(p+X*side*1.055+Y*.704,-Z*side*.081,Y*.027,rgb(tone)*.861,CAST)
    else:
        box(m,Y*.708,(2.109,.069,.72),rgb('b69e90'),PLANK)
    return m.output()


def hearth(near):
    # B8 and A19. Worn cylinder, rolled lip, dark liner, vent holes and a
    # pivot on the far edge. The handle projects slightly beyond the shell.
    from craft import face
    m=Model()
    char=rgb('241f1d')
    ox=rgb('735246')
    pipe=rgb('302c2f')
    n=60 if near else 16
    m.tube([-.183*Y,Y*.023],.394,rgb('574943'),CAST,n,True)
    for i in range(n):
        a,b=2*pi*i/n,2*pi*(i+1)/n
        f,g,normal=face(a),face(b),face((a+b)*.5)
        def band(lo,hi,r,tone,mix,inside=False):
            points=[lo*Y+g*r,lo*Y+f*r,hi*Y+f*r,hi*Y+g*r]
            m.quad(points[::-1] if inside else points,-normal if inside else normal,tone,mix)
        # The exterior uses its own heat-stained steel in country.wgsl.
        band(-.147,.42,.405,ox*(.907+.137*sin(3*a)),.353)
        band(.012,.42,.397,char,STEEL,True)
        m.quad([f*.411+Y*.42,g*.411+Y*.42,g*.396+Y*.42,f*.396+Y*.42],Y,FRAME,TRIM)
        if near:
            band(.408,.419,.411,FRAME*.684,STEEL)
            if not i%4:
                p=normal*.405+Y*.176
                m.tube([p-.006*normal,p+.002*normal,p+.004*normal],[.018,.015,.011],rgb('46342c'),STEEL,8,True)
                m.tube([p+.004*normal,p+.005*normal],.011,rgb('181312'),STEEL,8,True)
    if near:
        for i in range(15):
            t=face(i*2.39996)*(.134+.149*sin(i*3.61))
            m.oval(t+Y*.03,X*.066+Y*(.031+.011*sin(i))+Z*.05,
                   rgb(['2d2926','6d655f','3f3c39'][i%3]),CAST,sides=6,segments=3,grain=.36)
    def rod(a,b,r):
        m.tube([a,b],r,pipe,STEEL,7 if near else 4,True)
    # Axis along X. The swing rack is open beyond the back rim, away
    # from the table. It casts a fine shadow through its individual bars.
    for side in (-1,1):
        f=X*(side*.236)
        rod(f-Z*.324+Y*.153,f-Z*.324+Y*.47,.019)
        rod(f-Z*.324+Y*.47,f-Z*.774+Y*.355,.017)
        if near:
            p=f-Z*.324+Y*.457
            rod(p-X*.044,p+X*.044,.024)
            screw(m,p+X*(side*.041),X*side,.013)
    for t in [0,1]:
        p=-Z*(.324+.45*t)+Y*(.47-.115*t)
        rod(p-.253*X,p+.253*X,.016)
    for j in range(1,13 if near else 6):
        f=X*((j/(13 if near else 6)-.5)*.472)
        rod(f-Z*.324+Y*.47,f-Z*.774+Y*.355,.007 if near else .011)
    p=X*.236-Z*.684+Y*.38
    m.tube([p,p+X*.143,p+X*.143-Z*.088,p-Z*.088],.011,pipe,STEEL,7 if near else 4)
    return m.output()


def hoop(near):
    m=Model()
    edge=[-X*.123-Y*.14,-X*.123+Y*.116,-X*.114+Y*.149,
          -X*.092+Y*.16,X*.092+Y*.16,X*.114+Y*.149,
          X*.123+Y*.116,X*.123-Y*.14]
    m.tube(edge if near else [edge[j] for j in (0,2,5,7)],.041,IVORY,STEEL,9 if near else 5)
    return m.output()


def slim(near,amber):
    # A21. Short folded marker with a small contrasting number at its top.
    m=Model()
    lath=rgb('bac1c7')
    m.beam(-Y*.227,Y*.993,.117,.065,lath,STEEL,guide=X,chamfer=.092)
    for s in (-1,1):
        side=Z*s
        box(m,Y*.916+side*.033,(.115,.137,.007),IVORY,STEEL)
        box(m,Y*.922+side*.037,(.106,.103,.005),rgb('303136'),STEEL)
        if amber:box(m,Y*.837+side*.033,(.116,.043,.006),rgb('d47c24'),STEEL)
        if near:
            screw(m,Y*.779+side*.031,side,.0054)
            screw(m,Y*.969+side*.034,side,.0037)
    return m.output()


def footpath(near):
    """Small russet guide at the sandy side path north of B17.

    Only two plates and pale strokes can be resolved in the wide view.
    Leave out any text or interpretation of the lower circular mark.
    """
    m=Model()
    steel=rgb('6d412d')
    box(m,Y*.644,(.069,2,.054),steel,STEEL)
    for h in (1.18,1.596):
        p=Y*h
        box(m,p,(.27,.268,.041),rgb('894329'),STEEL)
        if near:
            for side in (-1,1):
                v=p+Y*side*.122+Z*.021
                box(m,v,(.245,.006,.003),IVORY*.76,STEEL)
                box(m,p+X*side*.121+Z*.021,(.006,.24,.003),IVORY*.76,STEEL)
                screw(m,p+Y*side*.104+Z*.021,Z,.005)
    if near:
        p=Y*1.596+Z*.024
        m.tube([p-X*.091-Y*.059,p+Y*.069,p+X*.09-Y*.059,p-X*.091-Y*.059],
               .009,IVORY,STEEL,5)
        m.tube([p-Y*.059,p+Y*.058],.007,IVORY,STEEL,4)
        p=Y*1.18+Z*.024
        m.tube([p+.064*(cos(i*pi/8)*X+sin(i*pi/8)*Y) for i in range(17)],
               .009,IVORY*.88,STEEL,5)
    return m.output()


def loops(lib):
    for name,make in [('Composite',composite),('Ash',hearth),('Hoop',hoop),('Footpath',footpath),
                      ('Amber',lambda n:slim(n,True)),('Pale',lambda n:slim(n,False))]:
        lib.add('pitch'+name,56,[make(True),make(False)])


def build(lib):
    pieces=[('CottonTable',picnic),('Wire',guard),('GroupNotice',reservation),('Riser',riser),
            ('Pebbles',tray),('Hatch',lambda n:tray(n,True))]
    for i in (1,2,3):
        pieces.append(('Ramada'+str(i),lambda near,i=i:placard(near,i)))
    for name,fn in pieces:
        lib.add('pitch'+name,56,[fn(True),fn(False)])
