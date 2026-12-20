"""Field kit for the Sheep Pass loop and the Geology Tour pullout.

Dimensions in metres. Roof, entry screen, notice planks and the small post
alongside the map have independent silhouettes. See sources.md for controls.
"""
from math import cos,sin,pi
from craft import Model, X,Y,Z,O,rgb,norm
from wawona import box
from quarters import STEEL, TRIM, BOARD, CAST, TIN, IVORY, DARK, bar, ink, BLACK_INK
from gables import access_door
from waysides import slot, PAPER, LEAF, STAIN, FRAME, RED
from hidden_valley import hatch, type_line

CEMENT=rgb('b3a489')
CHIP=rgb('968a7f')
WOOD=rgb('89623d')
IRON=rgb('302f32')
RUST=rgb('7e5035')
EDGE=rgb('d0c4ac')


def single(near):
    # Single seat with an offset privacy screen, pale clerestory and rear
    # flue. The roof over the porch continues on two narrow steel straps.
    m=Model()
    box(m,-Y*.132,(3.03,.301,5.15),CEMENT,CAST)
    box(m,-Z*.897+Y*1.118,(2.842,2.628,2.97),CHIP,CAST)
    box(m,Z*1.944+Y*.941,(1.748,1.875,.143),CHIP*.918,CAST)
    access_door(m,.189*X+.589*Z+.016*Y,X,Z,.985,2.101,near)
    hatch(m,X*.584+Z*2.023+Y*1.217,near)
    ridge=Y*2.906
    for sign in (-1,1):
        x=X*sign
        end=ridge+1.641*x-.511*Y
        side=end-ridge
        m.beam(ridge,end,5.211,.089,CHIP*.84,CAST,guide=Z,chamfer=.04)
        m.beam(end-Z*2.613,end+Z*2.613,.049,.132,STAIN,BOARD,guide=X)
        for z in [-2.373,.587]:
            m.quad([Y*2.425+Z*z,Y*2.425+Z*z+x*1.421,Y*2.469+Z*z+x*1.421,
                    ridge+Z*z],Z*(1 if z>0 else -1),CHIP,CAST)
        for z in [-2.59,2.59]:
            m.beam(ridge+Z*z,end+Z*z,.061,.095,STAIN,BOARD,guide=Z)
        for k in [1.35,1.98]:
            m.beam(Z*k+X*.813*sign+Y*1.82,Z*k+X*.813*sign+Y*2.62,.061,.057,STAIN,STEEL,guide=X)
        v=1.417*x+2.216*Y-.894*Z
        bar(m,v,-Z*sign,x,1.594,.326,.056,WOOD,BOARD)
        bar(m,v+.031*x,-Z*sign,x,1.495,.244,.009,IVORY,TRIM)
        if near:
            for k in range(6):
                a=Z*(-2.44+.894*k)
                m.beam(ridge+a+.048*Y,end+a+.048*Y,.029,.016,CHIP*.736,TRIM,guide=Z)
            bar(m,1.423*x+1.411*Y+.304*Z,-Z*sign,x,.203,.376,.018,DARK)
            bar(m,1.435*x+1.523*Y+.304*Z,-Z*sign,x,.051,.094,.014,IVORY)
            for k in (-1,1):
                bar(m,1.436*x+1.393*Y+Z*(.304+k*.019),-Z*sign,x,.017,.138,.014,IVORY)
    box(m,Y*1.9+Z*1.944,(1.79,.044,.184),WOOD,BOARD)
    m.beam(-Z*2.636+ridge,Z*2.636+ridge,.167,.077,STAIN,BOARD,guide=X)
    stem=-1.679*Z+.324*X
    m.tube([stem+Y*h for h in [2.719,2.898,2.925,3.767,3.798]],
           [.216,.211,.176,.176,.192],rgb('5f4a38'),STEEL,16 if near else 7,True)
    if near:
        m.tube([stem+Y*3.796,stem+Y*3.809],.147,DARK*.264,STEEL,16,True)
        for h in [3.077,3.672]:
            m.tube([stem+Y*h,stem+Y*(h+.021)],.181,TIN*.66,STEEL,16)
    return m.output()


def page(m,p,t,n,width,height,tint,head,near):
    """Pinned sheets read as silhouettes at middle distance."""
    m.plate(p,t*(width*.5),Y*(height*.5),tint,STEEL)
    m.plate(p+n*.002+Y*(height*.341),t*(width*.351),Y*(height*.056),head,STEEL)
    if near:
        for line in range(6):
            w=(.24+.15*abs(sin(1.341*line)))*width
            m.plate(p+n*.002+Y*(height*(.167-line*.095))+t*(w-.384*width),t*w,
                    Y*(height*.012),FRAME*.986,STEEL)
        pin=p+n*.003+Y*(height*.45)
        m.tube([pin,pin+n*.005],.006,TIN,TRIM,5,True)


def kiosk(near,sheep=True):
    m=Model()
    for i in range(3):
        a=2*pi*i/3
        n=Z*cos(a)+X*sin(a)
        t=X*cos(a)-Z*sin(a)
        center=n*.339
        pole=center-t*.586
        box(m,pole-Y*.082,(.298,.314,.292),CEMENT,CAST)
        bar(m,pole+Y*.107,t,n,.209,.079,.209,IRON)
        m.beam(pole+Y*.147,pole+Y*2.357,.129,.127,WOOD,BOARD,guide=t)
        m.beam(pole+Y*2.257,pole+t*1.174+Y*2.257,.143,.134,STAIN,BOARD,guide=n)
        u=center+Y*1.569
        bar(m,u,t,n,1.068,1.251,.093,FRAME)
        p=u+.049*n
        m.plate(p,t*.481,Y*.578,PAPER,STEEL)
        m.plate(p+n*.002+.487*Y,t*.478,Y*.09,LEAF,STEEL)
        if not sheep:
            m.plate(p+n*.003-Y*.248,t*.481,Y*.026,RED,STEEL)
        elif i==0:
            ink(m,p+Y*.485+n*.004,.79,.138,slot(10),LEAF)
        for k in range(3):
            page(m,p+n*.003+t*((k-1)*.289)+Y*(.019+.071*cos(3*k)),t,n,.242,.391,
                 [IVORY,rgb('d8ae7e'),EDGE][k],RED if k==1 else LEAF,near)
        if near:
            for h in [.154,2.194]:
                at=pole+Y*h+n*.068
                m.tube([at,at+n*.017],.018,TIN,TRIM,7,True)
    peak=2.743*Y
    for i in range(4):
        v=[Z,X,-Z,-X][i]
        t=[X,-Z,-X,Z][i]
        def roof(u,k):return peak+(v+t*k)*1.237*u-Y*.354*u
        m.beam(roof(1,-1),roof(1,1),.107,.118,WOOD,BOARD,guide=Y)
        m.beam(peak,roof(1,1),.074,.099,STAIN,BOARD,guide=t-v)
        m.quad([roof(1,-1),roof(1,1),roof(.002,1),roof(.002,-1)],norm(Y+.286*v),STAIN,BOARD)
        if near:
            for j in range(7):
                f=(j+1)/7
                r=j/7+.0007
                m.quad([roof(f,-1)+.028*Y,roof(f,1)+.028*Y,roof(r,1)+.014*Y,roof(r,-1)+.014*Y],
                       norm(Y+.307*v),WOOD*(.684+.141*sin(2.1*j+i)),BOARD)
                for k in range(-j+1,j,2):
                    m.beam(roof(r,k/(j+.144))+.015*Y,roof(f,k/(j+1))+.03*Y,
                           .011,.006,STAIN*.44,BOARD,guide=t)
    return m.output()


def notices(near):
    m=Model()
    for sign in (-1,1):
        v=X*sign*.732
        m.beam(v-Y*.235,v+Y*1.926,.162,.145,STAIN,BOARD,guide=X)
        for h in [1.124,1.737]:
            p=v+Z*.114+Y*h
            m.tube([p,p+.021*Z],.013,TIN,TRIM,6,True)
    for i in range(4):
        box(m,Z*.092+Y*(1.099+i*.206),(1.95,.203,.049),
            FRAME*(1.02+.064*sin(4*i)),BOARD)
    c=Y*1.359+Z*.12
    if near:type_line(m,c+.367*Y,'INFORMATION',.726,.078)
    for k,(x,y,w,h) in enumerate([(-.582,-.128,.321,.386),(-.272,.107,.222,.281),
                                    (-.272,-.155,.221,.189),(-.023,.101,.206,.267),
                                    (-.023,-.157,.203,.213),(.241,.109,.243,.193),
                                    (.249,-.166,.255,.263),(.531,-.053,.262,.481),
                                    (.794,.04,.194,.328)]):
        tint=LEAF if not k else RUST if k==6 else IVORY
        page(m,c+X*x+Y*y,X,Z,w,h,tint,RED if k==2 else LEAF,near)
    return m.output()


def guide(near):
    # Freestanding narrow frame and the shaded inset at the third point
    # of the curb. Draw the real shape of the southbound road in plan.
    m=Model()
    for s in (-1,1):
        x=X*s*.51
        m.beam(x-Y*.204,x+Y*2.08,.069,.058,FRAME,TRIM,guide=X)
        for h in [1.01,1.925]:
            p=x+Z*.029+Y*h
            m.tube([p,p+.006*Z],.009,TIN,TRIM,7,True)
    box(m,Y*1.459,(1.012,1.219,.069),FRAME,STEEL)
    p=Y*1.459+Z*.036
    m.plate(p,X*.474,Y*.578,PAPER,STEEL)
    ink(m,p+.523*Y+.001*Z,.744,.108,slot(8),PAPER,BLACK_INK)
    for i in (-1,1):
        page(m,p+X*i*.321+Z*.001+.308*Y,X,Z,.251,.266,PAPER,LEAF,near)
        page(m,p+X*i*.321+Z*.001+.008*Y,X,Z,.251,.252,EDGE,STAIN,near)
        q=p+X*i*.324+.001*Z-Y*.346
        m.plate(q,X*.132,Y*.196,LEAF if i==1 else STAIN,STEEL)
        m.plate(q+.102*Y+Z*.001,.132*X,.094*Y,rgb('abc6d2'),STEEL)
        for k,levels in enumerate([(.051,.086,.068,.092,.133,.128,.062,.048),
                                   (.032,.014,-.041,.012,.037,.018,-.029,-.049)]):
            for j,(a,b) in enumerate(zip(levels,levels[1:])):
                left=-.132+.264*j/7
                right=left+.264/7
                at=q+Z*(.0023+.0009*k)
                m.quad([at+X*left-Y*.116,at+X*right-Y*.116,at+X*right+Y*b,at+X*left+Y*a],
                       Z,[rgb('87736b'),rgb('c69364')][k]*(1+.072*sin(i+j*2)),STEEL)
    center=p+Z*.003
    m.plate(center-Y*.06,X*.171,Y*.464,rgb('dfbf89'),STEEL)
    if near:
        line=[(8,.88),(7.95,1.18),(8.02,2.18),(8.11,2.63),(8.27,3.1),(8.34,3.6),
              (8.49,4.5),(8.6,5.28),(8.7,6.17),(8.67,6.35),(8.75,7.35),(8.64,7.83),
              (8.79,8.76),(8.83,9.604),(9.28,9.82),(9.77,9.93),(10.,9.87),
              (10.92,10.02),(10.92,10.26),(10.63,11.47),(9.35,11.91),(8.8,11.96),
              (8.,12.54),(8.35,11.34),(8.83,9.604)]
        marks=[center+.003*Z+X*((x-9.417)*.078)+Y*(.424-z*.073) for x,z in line]
        m.tube(marks,.005,RED,STEEL,5)
        m.tube([marks[0],marks[0]+.006*Z],.016,LEAF,STEEL,9,True)
    return m.output()


def mailbox(near):
    m=Model()
    m.beam(-.21*Y,.927*Y,.124,.126,STAIN,BOARD,guide=X)
    p=.899*Y
    box(m,p,(.307,.222,.341),rgb('776c5c'),STEEL)
    box(m,p+Y*.167-Z*.129,(.297,.147,.06),WOOD,BOARD)
    box(m,p+Y*.119+Z*.009,(.326,.034,.372),TIN*.663,STEEL)
    box(m,p+Z*.189,(.253,.158,.035),STAIN,TRIM)
    page(m,p+Z*.207,X,Z,.191,.117,IVORY,LEAF,near)
    return m.output()


def kerb(near):
    # Offset from the map centre. Set the two visible faces of each pour
    # perpendicular to the turn with a short expansion joint every 1.7 m.
    m=Model()
    points=[(-2.83,-4.08),(-2.64,-3.23),(-2.31,-2.63),(-1.98,-2.21),
            (-1.49,-1.84),(-.71,-1.31),(.443,-.578),(1.39,.24),
            (1.792,.849),(2.019,1.538),(2.224,2.23),(2.422,4.21),(2.433,5.94),
            (2.447,7.43),(2.83,8.08),(3.497,8.35)]
    for j,((x,z),(a,b)) in enumerate(zip(points,points[1:])):
        start=X*x+Z*z+Y*(.032+.012*z)
        end=X*a+Z*b+Y*(.032+.012*b)
        m.beam(start,end,.226,.203,CEMENT*(1+.044*cos(j*4)),CAST,guide=Y)
        if near and j%3==0:
            m.beam(start,start+.019*norm(end-start),.229,.206,FRAME*.94,CAST,guide=Y)
    return m.output()


def site(near,number):
    # Indian Cove. The signpost is narrower than a timber stake.
    # Its turned edge and two screw heads catch the afternoon light.
    from desks import label, RIM
    m=Model()
    p=Y*.884+Z*.04
    m.beam(-.28*Y,1.065*Y,.039,.041,rgb('513325'),TRIM,guide=X)
    m.beam(p-X*.255,p+X*.255,.492,.033,rgb('673221'),STEEL,guide=Y,chamfer=.06)
    if near:
        for off in (.02,.028):
            ink=RIM if off==.02 else rgb('71351c')
            m.beam(p-X*(.259-off)+Z*off,p+X*(.259-off)+Z*off,.503-2*off,.009,ink,STEEL,guide=Y,chamfer=.061)
        front=p+.035*Z
        label(m,front+Y*.139,'Group',.355,.079,RIM,.081)
        label(m,front+.006*Y,'Site',.231,.089,RIM,.082)
        label(m,front-.131*Y,str(number),.063 if number<10 else .152,.089,RIM,.082)
        for h in (.198,-.201):
            at=front+Y*h
            m.tube([at,at+Z*.006],.006,TIN,TRIM,6,True)
    return m.output()


def gate(near):
    # Leaf parked open along the shoulder. Origin is at the hinge.
    m=Model()
    m.tube([Y*h for h in [-.328,1.177,1.212]],[.081,.081,.072],STAIN,TRIM,14 if near else 7,True)
    for h in [.42,.978]:
        a=Y*h
        m.tube([a,a+X*3.926],.042,RUST,STEEL,10,True)
        m.tube([a-.065*Y,a+.066*Y],.092,FRAME,STEEL,10,True)
        m.tube([a-.027*Y,a+.047*Y],.094,TIN*.738,TRIM,10)
    for u in [.123,3.914]:
        m.tube([X*u+.42*Y,X*u+.978*Y],.037,RUST,STEEL,8)
    m.tube([X*.139+.422*Y,X*3.878+.965*Y],.029,STAIN,STEEL,8)
    if near:
        for x in [.416,1.87,3.404]:
            for k in [-1,1]:
                p=X*(x+k*.071)+Y*.978
                m.tube([p-.072*X,p+.072*X],.043,IVORY if k>0 else RED,TRIM,10)
    return m.output()


def table(near):
    m=Model()
    wood=rgb('b3906d')
    for side in [-1,1]:
        for t in [-1,1]:
            center=side*X*.642+Z*.212*t
            m.beam(center+Y*.67,center-.22*Y+Z*.27*t,.112,.114,wood*.745,BOARD,guide=X)
        m.beam(X*.642*side-Y*.061+Z*.559,X*.642*side-Y*.061-Z*.559,.129,.125,STAIN,BOARD,guide=Y)
        m.beam(X*.642*side+Y*.344+Z*.813,X*.642*side+Y*.344-Z*.813,.123,.091,wood*.843,BOARD,guide=X)
        m.beam(X*.642*side+Y*.649+Z*.423,X*.642*side+Y*.649-Z*.423,.101,.103,STAIN,BOARD,guide=X)
    for z,h,w in [(-.684,.423,.272),(.684,.423,.272),(-.31,.733,.196),(-.103,.733,.196),
                   (.103,.733,.196),(.31,.733,.196)]:
        p=Z*z+Y*h
        m.beam(p-X*1.189,p+X*1.189,.072,w,wood*(1+.118*sin(z*28)),BOARD,guide=Y,chamfer=.065)
        if near:
            for x in [-.642,.642]:
                q=p+X*x+Y*.035
                m.tube([q,q+.006*Y],.014,TIN*.694,TRIM,6,True)
    return m.output()


def grill(near):
    m=Model()
    m.tube([Y*h for h in [-.32,.067,.086,.657]],[.178,.178,.068,.068],IRON,STEEL,11,True)
    for sign in [-1,1]:
        box(m,X*.417*sign+Y*.789,(.02,.281,.622),IRON,STEEL)
        m.tube([X*.417*sign+Y*.926+Z*z for z in [-.319,.312]],.014,FRAME,STEEL,8,True)
    box(m,Y*.657,(.858,.031,.627),IRON,STEEL)
    box(m,Y*.788-Z*.3,(.827,.242,.019),IRON,STEEL)
    if near:
        for h in [.673,.909]:
            for x in [-.391,.391]:
                m.tube([X*x+Y*h+Z*z for z in [-.3,.313]],.011,TIN*.54,TRIM,6)
            for j in range(20):
                z=j*.029-.282
                m.tube([X*x+Y*h+Z*z for x in [-.409,.409]],.007,IRON*(1.21+.42*cos(j)),STEEL,5)
    else:box(m,Y*.903,(.826,.015,.586),FRAME,STEEL)
    return m.output()


def build(lib):
    for name,fn in [('Sheep',kiosk),('Planks',notices),('PassVault',single),('Swing',gate),
                    ('Guide',guide),('GuideKerb',kerb),('Box',mailbox),('Table',table),('Grill',grill)]:
        lib.add('station'+name,56,[fn(n) for n in (True,False)])
    for i in range(1,14):
        lib.add('stationGroup'+str(i),56,[site(n,i) for n in (True,False)])
