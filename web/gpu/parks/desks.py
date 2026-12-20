"""Indian Cove and Cottonwood roadside fittings. Units are metres.

Details follow inventory photos at the two forks, the amphitheater walk
and the two sides of the dump lane. No posted prices or permits in game.
"""
from math import sin, cos, pi
from craft import Model, X, Y, Z, O, rgb, norm, cross
from lettershop import LETTERS, contours
from quarters import BOARD, CAST, STEEL, TRIM, IVORY, TIN, DARK
from queen import CEMENT, STAIN, FRAME, RUST, IRON, WOOD, kiosk
from campgrounds import screw, rail, footing
from wawona import box

BROWN = rgb('5e2b1b')
RIM = rgb('ede4cc')
INK = rgb('242927')
BIN = rgb('c2ad79')
LEAF = rgb('498541')


def label(m, p, text, w, h, tint=IVORY, weight=.073):
    # The single-stroke library includes lower case and a narrow 1.
    widths={'i':1.2, 'm':12, 'f':5, 'I':1.1, 'r':6., 't':5, ' ':5, 'l':1.}
    spans=[widths.get(c,8 if c.islower() else 10.) for c in text]
    dx=w/(sum(spans)+3.91*(len(text)-1))
    left=-.5*w
    for ch,span in zip(text,spans):
        if ch!=' ':
            for line in contours(LETTERS[ch]):
                pts=[p+X*(left+v.real*dx)+Y*(.5-v.imag/14)*h for v in line]
                for a,b in zip(pts,pts[1:]):
                    d=b-a
                    if abs(d[0])+abs(d[1])>.000012:
                        m.plate((a+b)*.5,d*.551,norm(cross(Z,d))*h*weight,tint,STEEL)
        left+=(span+3.91)*dx


def board(m,p,w,h,near):
    # Two narrow rolled edges and a recessed red-brown enamel field.
    rail(m,p,w,h,.034,BROWN,TRIM)
    q=p+Z*.019
    m.plate(q,X*(w*.5-.006),Y*(h*.5-.006),RIM,TRIM)
    m.plate(q+Z*.002,X*(w*.5-.018),Y*(h*.5-.018),BROWN,STEEL)
    if near:
        for s in (-1,1):
            screw(m,q+Y*(h*.5-.031)*s,r=.005)
    return q+.004*Z


def uplight(m,p,top,near):
    box(m,p+Y*(.5*top-.117),(.055,top+.234,.051),rgb('493327'),TRIM)
    if near:
        for s in [-1,1]:
            box(m,p+X*.025*s+Z*.026+Y*(.5*top-.018),(.006,top-.036,.02),IRON,STEEL)
        for j in range(8):
            m.plate(p+.026*Z+Y*(.267+.055*j),.006*X,.008*Y,DARK,STEEL)


def direction(near,right=False):
    m=Model()
    uplight(m,O,1.199,near)
    at=board(m,1.04*Y+.056*Z,.87,.403,near)
    if near:
        label(m,at+.088*Y,'Camp Sites',.74,.097)
        label(m,at-.088*Y+X*.103,'40 101' if right else '1 39',.489 if right else .386,.091)
        m.plate(at-.094*Y-X*(.023 if right else -.036),X*.029,Y*.007,IVORY,STEEL)
    s=1 if right else -1
    a=at-X*.273-Y*.088
    arrow(m,a,X*s,.151,.099)
    return m.output()


def arrow(m,p,d,w,h,c=IVORY):
    u=norm(cross(Z,d))
    v=p-d*(w*.048)
    m.plate(p-d*(w*.274),d*(w*.232),u*(h*.214),c,STEEL)
    m.quad([v-u*.5*h,p+d*.5*w,p+d*.5*w,v+u*.5*h],Z,c,STEEL)


def tent(m,p,h):
    m.quad([p-X*h*.683-Y*h*.5,p+X*.683*h-Y*h*.5,p+Y*h*.5,p+Y*h*.5],Z,IVORY,TRIM)
    q=p+Z*.001
    m.quad([q-X*h*.286-Y*h*.51,q+X*h*.286-Y*h*.51,q,q],Z,BROWN,STEEL)


def directions(near):
    m=Model()
    for s in (-1,1):
        uplight(m,X*s*.344,2.306,near)
    p=board(m,Y*2.111+Z*.054,1.124,.516,near)
    a=board(m,Y*1.517+Z*.059-X*.344,.389,.61,near)
    tent(m,a+Y*.151,.163)
    table=p-Y*.076-X*.182
    trail=p-Y*.076+X*.182
    for q in [table,trail]:
        m.plate(q,X*.108,Y*.098,IVORY,TRIM)
        m.plate(q+.001*Z,X*.099,Y*.089,BROWN,STEEL)
    if near:
        label(m,a-Y*.022,'14',.087,.057)
        label(m,a-Y*.124,'Day',.159,.061)
        label(m,a-Y*.22,'Limit',.225,.056)
        label(m,p+Y*.169,'Camping Information',.781,.047)
        label(m,p+Y*.094,'On Bulletin Board',.646,.046)
        table=table+Z*.003
        trail=trail+Z*.003
        for s in [-1,1]:
            m.plate(table+X*s*.059,X*.029,Y*.007,IVORY,TRIM)
            m.plate(table+X*s*.036,X*.009-Y*.003*s,Y*.066+X*.024*s,IVORY,TRIM)
        m.plate(table+Y*.061,X*.069,Y*.008,IVORY,TRIM)
        m.tube([trail+Y*.052,trail+Y*.052+Z*.002],.016,IVORY,TRIM,8,True)
        for x,y,u,v,r in [(-.002,.032,-.014,-.018,.015),(-.014,-.016,-.052,-.064,.009),
                           (-.014,-.014,.025,-.03,.009),(.025,-.03,.017,-.071,.009),
                           (-.002,.022,.031,.002,.008),(.031,.002,.054,.017,.008),
                           (.056,.041,.049,-.071,.004),(-.034,.036,-.045,-.002,.011)]:
            d=X*(u-x)+Y*(v-y)
            m.plate(trail+X*x+Y*y+d*.5,d*.576,norm(cross(Z,d))*r,IVORY,STEEL)
    return m.output()


def recycle(m,p,r,fg=LEAF,bg=IVORY,t=X,n=Z):
    # Mobius loop on the door, downturned corners and tapered arrowheads.
    m.tube([p,p+n*.003],r,bg,STEEL,22,True)
    for k in range(3):
        a=k*2*pi/3
        f=(t*cos(a)-Y*sin(a))*r
        up=(Y*cos(a)+t*sin(a))*r
        points=[(-.637,-.274),(-.461,.014),(-.657,.122),(-.192,.154),(.015,-.218),
                (-.167,-.124),(-.328,-.389),(-.657,-.357)]
        def draw(x,y):
            return p+n*.005+f*x+up*y
        m.quad([draw(*points[i]) for i in (0,6,5,1)],n,fg,TRIM)
        m.quad([draw(*points[i]) for i in (2,5,4,3)],n,fg,TRIM)
        m.quad([draw(-.634,-.349),draw(-.478,-.647),draw(-.061,-.647),draw(-.061,-.373)],n,fg,TRIM)


def enclosure(m,near):
    for t,n,p,w in [(X,Z,-Z*.553,3.07),(Z,-X,X*1.526,1.24),(-Z,X,-X*1.526,1.24)]:
        for s in [-1,1]:
            v=p+t*(.5*w-.043)*s
            m.beam(v-Y*.214,v+Y*1.636,.072,.079,RUST,TRIM,guide=t)
        m.beam(p-t*.51*w+Y*1.61,p+t*.51*w+Y*1.61,.071,.078,RUST,TRIM,guide=Y)
        count=round(w/.176) if near else 1
        for j in range(count):
            q=p+t*w*((j+.5)/count-.5)
            shade=rgb('ae9c87')*(.886+.146*cos(j*2.19))
            m.beam(q-Y*.173,q+Y*1.594,w/count-.004,.049,shade,BOARD,guide=t,chamfer=.018)
    if near:
        p=X*1.568+Y*1.01
        m.plate(p,-Z*.363,Y*.465,IVORY,TRIM)
        m.plate(p+X*.001+Y*.147,-Z*.341,Y*.296,rgb('243d35'),TRIM)
        recycle(m,p+.147*Y+.004*X,.281,IVORY,rgb('243d35'),-Z,X)
        for j in range(3):
            m.plate(p+X*.002-Y*(.21+.071*j),-Z*(.243-.018*j),Y*.023,INK,STEEL)


def dumpsters(near,screen=False):
    m=Model()
    if screen:
        enclosure(m,near)
    box(m,-Y*.063,(2.958,.22,1.037),CEMENT,CAST)
    rail(m,.531*Y,2.862,.932,.876,BIN*.9,TRIM)
    for s in [-1,1]:
        p=X*.715*s+Z*.456+Y*.533
        rail(m,p,1.423,.913,.046,BIN,TRIM)
        if near:
            recycle(m,p+.024*Z,.211)
            for h in [-.293,.256]:
                screw(m,p+.028*Z+.685*X*s+Y*h,r=.009)
            a=p+.028*Z-.64*X*s+.137*Y
            m.tube([a,a+.034*Z],.025,IRON,TRIM,9,True)
            rail(m,a+.037*Z+.039*X*s,.124,.024,.015,TIN,TRIM)
        for x in [.379,1.068]:
            q=X*s*x+Y*1.006
            rail(m,q,.389,.031,.29,DARK,STEEL)
            if near:
                for j in [-1,1]:
                    m.beam(q+Y*.024+Z*.136*j-X*.188,q+Y*.024+Z*.136*j+X*.188,
                           .027,.02,IRON,STEEL,guide=Y)
                for j in range(6):
                    m.plate(q+Y*.019+X*(j-2.5)*.064,X*.031,-Z*.115,IRON*(.61+.478*cos(1.553*j)),TRIM)
    return m.output()


def cardboard(near):
    m=Model()
    footing(m,O,.854,.69)
    rail(m,Y*.648,.903,1.22,.724,BIN*.868,TRIM)
    rail(m,Y*.564+Z*.381,.862,.994,.041,BIN,TRIM)
    rail(m,Y*1.273,.941,.047,.783,BIN*1.046,TRIM)
    if near:
        label(m,Y*.951+Z*.405,'CARDBOARD',.341,.044,INK)
        rail(m,Y*1.157+Z*.371,.782,.076,.037,INK,STEEL)
        rail(m,Y*1.201+Z*.376,.795,.022,.071,IRON,STEEL)
        m.tube([X*-.342+Z*z+Y*.63 for z in (.4,.418,.426)],[.022,.028,.021],TIN,TRIM,8,True)
        for h in (.205,.834):
            screw(m,Y*h+Z*.402+X*.399)
    return m.output()


def pedestal(near):
    m=Model()
    footing(m,O,.402,.412)
    rail(m,Y*.481,.337,.998,.312,rgb('959594'),STEEL)
    rail(m,Y*1.008,.366,.057,.353,rgb('8a8988'),TRIM)
    if near:
        for z in [-1,1]:
            p=Z*.161*z+Y*.847
            rail(m,p,.221,.186,.013,BROWN,TRIM)
            rail(m,p+Z*.009*z,.172,.024,.012,INK,TRIM)
            rail(m,p+Z*.029*z+Y*.026,.195,.016,.065,TIN*.653,STEEL)
            for s in [-1,1]:
                screw(m,p+X*.086*s+.009*Z*z-Y*.07,Z*z,.005)
    return m.output()


def standpipe(near):
    m=Model()
    n=12 if near else 6
    m.tube([Y*h for h in [.024,.21,.279,2.415,2.492,2.554]],[.077,.077,.039,.038,.052,.042],TIN,STEEL,n,True)
    m.tube([-X*.332+Y*.111,-X*.332+Y*.256,-X*.061+Y*.453,O+.513*Y],
           .033,IRON,STEEL,n)
    if near:
        for h in (1.307,1.351,2.36):
            m.tube([Y*h,Y*(h+.034)],.04,rgb('af5329'),TRIM,n)
        m.tube([Y*.534-X*.473,Y*.637-X*.425,Y*.649-X*.154,Y*.733],.017,TIN*.651,STEEL,n)
        m.tube([Y*h-X*.47 for h in (.177,.57,.61)],[.021,.028,.045],rgb('ad4228'),STEEL,n,True)
        m.tube([Y*.186-X*.462,Y*.137-X*.342,Y*.276-X*.285,Y*.381-X*.082,Y*.421],.017,DARK,TRIM,7)
    return m.output()


def lid(near,can=False):
    m=Model()
    h=.74 if can else .041
    r=.298 if can else .126
    m.tube([Y*y for y in (-.04,h-.023,h,h+.009)],[r,r,r+.012,r*.906],
           rgb('807672') if can else IRON,TRIM,16 if near else 8,True)
    if near:
        m.tube([Y*h,Y*(h+.019)],r*.813,IRON,TRIM,16,True)
        rail(m,Y*(h+.021)+X*r*.641,.046,.019,r*.792,TIN*.651,TRIM)
    return m.output()


def post(near):
    m=Model()
    m.tube([Y*y for y in (-.235,.966,1.074,1.102)],[.074,.074,.086,.058],RUST,TRIM,11,True)
    if near:
        m.tube([Y*.833,Y*.922],.076,IVORY,STEEL,11)
        rail(m,Y*.875+Z*.1,.093,.075,.082,IRON,TRIM)
    return m.output()


def cotton(near):
    m=Model()
    for s in (-1,1):
        v=X*s*.801
        m.beam(v-Y*.274,v+Y*2.832,.097,.083,IRON,STEEL,guide=X)
    a=board(m,Y*2.146+.063*Z,2.12,1.53,near)
    m.plate(a-Y*.21,X*1.046,Y*.006,IVORY,TRIM)
    arrow(m,a-.813*X+.548*Y,Y,.213,.206)
    arrow(m,a-.813*X-.399*Y,-X,.213,.206)
    for y in [.496,.083,-.444]:
        q=a-X*.454+Y*y
        m.plate(q,X*.124,Y*.126,RIM,STEEL)
        m.plate(q+Z*.001,X*.116,Y*.118,BROWN,STEEL)
    tent(m,a-X*.454+Y*.083+Z*.002,.144)
    if near:
        for caption,w,y in [('Cottonwood',.843,.571),('Springs Trail',.804,.399),('Campground',.851,.149),
                            ('Reservation Only',1.116,-.031),('Visitors Center',.997,-.398)]:
            label(m,a+X*(w*.5-.226)+Y*y,caption,w,.109,weight=.063)
        trail=a-X*.454+Y*.496+Z*.004
        m.tube([trail+.073*Y,trail+.073*Y+Z*.002],.021,IVORY,TRIM,10,True)
        for x,y,u,v,r in [(-.002,.036,-.014,-.014,.018),(-.014,-.014,-.042,-.093,.009),
                           (-.014,-.014,.032,-.091,.009),(-.002,.036,.025,-.004,.011),
                           (.025,-.004,.06,.019,.007),(.062,.056,.05,-.091,.005),
                           (-.048,.058,-.061,.004,.012)]:
            d=X*(u-x)+Y*(v-y)
            m.plate(trail+X*x+Y*y+d*.5,d*.574,norm(cross(Z,d))*r,IVORY,STEEL)
        house=a-X*.454-Y*.454+Z*.004
        m.plate(house-Y*.03,X*.064,Y*.041,IVORY,TRIM)
        m.quad([house-.087*X,house+.087*X,house+.062*Y,house+.062*Y],Z,IVORY,TRIM)
        m.plate(house-Y*.049+Z*.001,X*.017,Y*.023,BROWN,TRIM)
        m.plate(house+.063*X+Y*.047,X*.005,Y*.048,IVORY,TRIM)
        m.plate(house+.084*X+Y*.074,X*.02,Y*.012,IVORY,TRIM)
    return m.output()


def notices(near,mode=0):
    m=Model()
    uplight(m,O,[1.859,1.75,1.556,1.09][mode],near)
    if mode==0:
        a=board(m,1.497*Y+.054*Z,.54,.832,near)
        board(m,.758*Y+.053*Z,.393,.589,near)
        tent(m,a-.041*Y-.123*X,.094)
        m.tube([a-.041*Y+.115*X+Z*.001,a-.041*Y+.115*X+Z*.003],.065,IVORY,TRIM,14,True)
        m.tube([a-.041*Y+.115*X+Z*.003,a-.041*Y+.115*X+Z*.005],.052,BROWN,TRIM,14,True)
        if near:
            for text,w,y in [('PAY',.162,.321),('CAMPING',.359,.219),('FEES HERE',.43,.129),
                             ('14 DAY',.297,-.21),('LIMIT',.22,-.31)]:
                label(m,a+Y*y,text,w,.056)
            for j in range(9):
                m.plate(.995*Y+.076*Z-X*(.014*j% .055)-Y*(.042*(j+j//3)),X*(.138-.014*j% .055),Y*.007,RIM,TRIM)
    elif mode==1:
        a=board(m,1.488*Y+.052*Z,.42,.602,near)
        if near:
            for j in range(8):
                m.plate(a+Y*(.233-.054*(j+j//2)),X*(.161-.012*j% .051),Y*.011,RIM,TRIM)
    elif mode==2:
        a=board(m,1.327*Y+.053*Z,.554,.543,near)
        m.plate(a+Y*.131,X*.163,Y*.067,IVORY,TRIM)
        m.plate(a+Y*.149-X*.006+Z*.001,X*.124,Y*.023,BROWN,TRIM)
        for s in [-1,1]:
            p=a+X*.111*s+Y*.059
            m.tube([p,p+.002*Z],.034,IVORY,TRIM,9,True)
            m.tube([p+.003*Z,p+.004*Z],.022,BROWN,TRIM,9,True)
        m.plate(a+Y*.005,.229*X,.006*Y,IVORY,TRIM)
        arrow(m,a-X*.118-Y*.106,-X,.168,.133)
        m.plate(a+X*.086-Y*.102,X*.061,Y*.082,IVORY,TRIM)
        m.plate(a+X*.085-Y*.118+Z*.002,X*.027,Y*.053,BROWN,TRIM)
    else:
        box(m,Y*.963+Z*.073,(.303,.263,.041),IVORY,STEEL)
        m.plate(Y*1.039+Z*.095,X*.113,Y*.021,BROWN,TRIM)
        box(m,Y*.573+Z*.183,(.374,.414,.283),INK,STEEL)
        box(m,Y*.782+Z*.182,(.344,.027,.256),DARK*.531,STEEL)
        if near:
            for i in range(17):
                m.beam(X*((i-8)*.022)+.356*Y+.324*Z,
                       X*((i-8)*.022)+.791*Y+.324*Z,.009,.008,FRAME*.88,TRIM,guide=X)
    return m.output()


def curb(near):
    # Unit geometry with variable scale, deep skirt and a narrow bevel.
    m=Model()
    box(m,-Y*.674,(.999,3.25,.999),CEMENT,CAST)
    rail(m,Y*.931,1,.138,1,rgb('ccb593'),CAST)
    if near:
        for s in [-1,1]:
            box(m,X*.479*s+Y*1.002,(.003,.003,.998),CEMENT*.781,CAST)
    return m.output()


def build(lib):
    for name,fn in [('ToEast',direction),('ToWest',lambda n:direction(n,True)),('Split',directions),
                    ('Kiosk',lambda n:kiosk(n,False)),('Bins',dumpsters),('Screen',lambda n:dumpsters(n,True)),
                    ('Paper',cardboard),('Key',pedestal),('Hose',standpipe),('Sump',lid),
                    ('Round',lambda n:lid(n,True)),('Curb',curb),('Pin',post),('Junction',cotton),
                    ('Camping',notices),('Instructions',lambda n:notices(n,1)),('RV',lambda n:notices(n,2)),
                    ('Canisters',lambda n:notices(n,3))]:
        lib.add('pitch'+name,56,[fn(n) for n in (True,False)])
