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


def build(lib):
    pieces=[('CottonTable',picnic),('Wire',guard),('GroupNotice',reservation),('Riser',riser),
            ('Pebbles',tray),('Hatch',lambda n:tray(n,True))]
    for i in (1,2,3):
        pieces.append(('Ramada'+str(i),lambda near,i=i:placard(near,i)))
    for name,fn in pieces:
        lib.add('pitch'+name,56,[fn(True),fn(False)])
