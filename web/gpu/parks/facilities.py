"""Historic and current visitor facilities, with a shared metre pivot.

The survey anchors and uncertainty notes are in campgrounds.md. The comfort
station, two vault types and information/work equipment can be placed in
other pockets independently. Every part has a close and a distant model.
"""
from math import cos, sin, pi
from craft import Model, X, Y, Z, O, rgb, face, norm, cross
from wawona import box
from quarters import STEEL, TRIM, BOARD, CAST, TIN, IVORY, PLASTER, GLASS, DARK, bar
from queen import STAIN, CEMENT, IRON, WOOD, FRAME, CHIP
from hidden_valley import type_line
from gables import gable
from campgrounds import screw, rail

SAND=rgb('c89676')
ASH=rgb('837567')
PALE=rgb('d2b49c')
CHALK=rgb('dbceb6')
SHALE=rgb('4a3e38')
BUFF=rgb('cca568')
AGGREGATE=.462


def visitor(m, p, t, n, scale=1., dress=False):
    def pt(u,v):
        return p+t*u*scale+Y*v*scale
    h=IVORY
    m.tube([pt(0,.079),pt(0,.079)+n*.004],.023*scale,h,STEEL,10,True)
    if dress:
        m.quad([pt(-.014,.044),pt(-.051,-.053),pt(.051,-.053),pt(.014,.044)],n,h,STEEL)
    else:
        m.plate(pt(0,.005),t*.032*scale,Y*.043*scale,h,STEEL)
    for s in (-1,1):
        m.tube([pt(s*.009,.041),pt(s*.035,.035),pt(s*.046,-.016)],.0092*scale,h,STEEL,6)
        m.plate(pt(s*.017,-.065),t*.011*scale,Y*.044*scale,h,STEEL)


def decal(m,p,t,n,near):
    # Stacked accessibility and restroom signs, fixed to the aggregate
    # exterior. The smaller figures are readable in a close camera.
    for y in (.169,-.169):
        q=p+Y*y
        bar(m,q,t,n,.305,.306,.021,IRON)
        m.plate(q+n*.012,t*.139,Y*.14,IVORY,STEEL)
        m.plate(q+n*.0135,t*.129,Y*.13,rgb('262222'),STEEL)
    if not near:return
    q=p+n*.018+Y*.169
    m.tube([q+Y*.089,q+Y*.089+n*.004],.019,IVORY,STEEL,9,True)
    m.tube([q+.058*Y,q+t*.008-Y*.007,q+.063*t-Y*.007,q+.091*t-Y*.071],
           .012,IVORY,STEEL,7)
    m.tube([q+t*(.061*cos(.82+i*.44)-.019)+Y*(.061*sin(.82+i*.44)-.034) for i in range(12)],
           .011,IVORY,STEEL,6)
    for k in (-1,1):
        visitor(m,p+t*k*.061+n*.019-Y*.17,t,n,.816,k==1)
    m.plate(p-Y*.17+n*.018,t*.004,Y*.089,IVORY,STEEL)


def opening(m,p,t,n,w,h,tint,near):
    # Metal return, reveal and tread. X may point along either eave.
    bar(m,p+Y*(h*.497),t,n,w+.092,h+.062,.028,tint*.92,STEEL)
    bar(m,p+Y*(h*.5)+n*.016,t,n,w+.016,h,.018,IRON)
    bar(m,p+Y*(h*.5)+n*.028,t,n,w-.013,h-.021,.024,tint,STEEL)
    bar(m,p+Y*.012+n*.049,t,n,w+.027,.027,.092,TIN,TRIM)
    if near:
        for ht in (.23,1.051,h-.16):
            a=p+t*w*.497+Y*ht+n*.037
            m.tube([a-Y*.066,a+Y*.066],.012,IRON,STEEL,7,True)
        a=p+n*.044+Y*1.04-t*(w*.406)
        bar(m,a,t,n,.074,.269,.013,TIN,TRIM)
        m.tube([a,a+n*.074,a+n*.116+t*.028,a+n*.116+t*.173],.018,FRAME,TRIM,9,True)
        m.tube([a+.111*Y,a+.111*Y+n*.036],.028,SHALE,STEEL,8,True)
        for j in (-1,1):screw(m,a+t*.026*j-.072*Y+n*.006,n,.006)


def light(m,p,t,n,w,h,near,opaque=False):
    bar(m,p,t,n,w+.08,h+.083,.061,PALE*.821,STEEL)
    bar(m,p+.033*n,t,n,w+.007,h+.007,.012,SHALE,STEEL)
    bar(m,p+.039*n,t,n,w-.028,h-.032,.012,rgb('496069') if not opaque else IRON,GLASS if not opaque else STEEL)
    if near:
        bar(m,p+.077*n-Y*(h*.5+.02),t,n,w+.123,.045,.072,TIN*.844,TRIM)
        if opaque:
            rows=round(h/.046)
            for j in range(rows):
                a=p+n*.052+Y*((j+.5)/rows-.5)*h
                m.plate(a,t*(w*.481),Y*.015-n*.017,SHALE*1.28,STEEL)


def tap(m,a,n,t,near):
    m.tube([a,a+n*.212,a+n*.281-Y*.03,a+n*.281-Y*.154],.021,TIN,TRIM,8,True)
    m.tube([a+n*.156,a+n*.156+Y*.08],.026,IRON,STEEL,8)
    if near:
        b=a+n*.156+.092*Y
        m.tube([b+t*(cos(i*pi/5)*.072)+n*(sin(i*pi/5)*.072) for i in range(11)],
               .012,rgb('a63826'),STEEL,6)
        m.tube([b-t*.07,b+t*.07],.009,FRAME,TRIM,6)
        screw(m,b,Y,.016)
        m.tube([a+n*.281-Y*.122,a+n*.281-Y*.146],.028,FRAME,TRIM,8,True)


def comfort(near):
    # Cottonwood. NPS photo 13. Peach shell, clerestories, independent
    # entries on the eastern side of each end wall. Each ridge cap is a separate tile.
    m=Model()
    wall=5.646
    depth=8.212
    gable(m,wall,depth,3.262,.306,.488,.508,rgb('c8987d'),rgb('c69f82'),near,individual=True)
    a,b=wall*.5,depth*.5
    walk=rgb('bd9f89')
    box(m,-Y*.284,(wall+3.94,.582,depth+4.056),walk,CAST)
    if near:
        for i in (-1,1):
            m.plate(X*i*a+Y*.008,X*.007,Z*(b+2.023),ASH,CAST)
            m.plate(Z*i*b+Y*.008,X*(a+1.969),Z*.007,ASH,CAST)
            m.plate(X*i*(a+.872)+Y*.008,X*.006,Z*(b+2.013),walk*.739,CAST)
        for i in (-1,0,1):
            m.plate(Z*(i*2.075)+Y*.008,X*(a+1.959),Z*.006,walk*.699,CAST)
    for t in (-1,1):
        n=Z*t
        v=X*t
        p=n*b
        opening(m,p+X*1.68+.014*Y,v,n,1.03,2.19,PALE,near)
        light(m,p-v*.1+Y*2.11,v,n,1.3 if t>0 else 1.46,.4,near)
        light(m,p-X*.05+Y*3.014,v,n,.404,.292,near,True)
        badge=p+n*.022+X*2.39+Y*1.607
        m.tube([badge,badge+n*.012],.176,rgb('192d38'),STEEL,23 if near else 9,True)
        if near:visitor(m,badge+n*.017+Y*.016,v,n,1.12,t>0)
        opening_at=v*a
        for z in ((-2.62,2.58) if t>0 else (-3.09,2.59)):
            light(m,opening_at+n*z+Y*2.09,-n,v,1.23,.388,near)
        # A shallow wall joint under the high windows.
        bar(m,p+Y*1.823,v,n,wall,.031,.014,SAND*.827,PLASTER)
        bar(m,opening_at+Y*1.823,-n,v,depth,.031,.012,SAND*.821,PLASTER)
        if near:
            m.plate(p+X*1.671+Y*.012+n*.678,v*.78,n*.677,rgb('929698'),CAST)
            m.plate(p+X*1.556+Y*.013+n*.704,v*.009,n*.667,ASH,CAST)
            m.plate(X*(a+.825)+Z*t*2.733+Y*.012,X*.991,Z*.009,ASH,CAST)
    opening(m,X*a-Z*.13+Y*.013,-Z,X,1.04,2.16,PALE*.944,near)
    tap(m,X*a-Z*1.1+Y*.66,X,-Z,near)
    box(m,X*(a+.684)+Y*.011,(1.338,.007,2.936),rgb('96928a'),CAST)
    if near:
        for i in (-1,1):
            box(m,X*(a+.831)+Z*i*1.237+Y*.016,(.199,.006,.199),TIN,TRIM)
            for k in range(6):
                m.plate(X*(a+.831)+Z*(i*1.237+.029*k-.073)+Y*.02,X*.077,Z*.006,DARK,STEEL)
    return m.output()


def vent(m,p,near):
    m.tube([p+Y*y for y in (2.34,2.689,2.763,3.649,3.722)],
           [.172,.194,.169,.169,.194],rgb('312929'),STEEL,15 if near else 7,True)
    if near:
        m.tube([p+Y*3.722,p+Y*3.738],.158,IRON*.38,STEEL,14,True)
        for y in (2.84,3.638):
            m.tube([p+Y*y,p+Y*(y+.043)],.18,TIN*.513,STEEL,12)


def section(m,p,start,end,edge,tint):
    for t in (-1,1):
        u=p+X*(t*.084)
        m.quad([u+Z*start,u+Z*end,u+Z*end+Y*edge(end),u+Z*start+Y*edge(start)],t*X,tint,AGGREGATE)
    box(m,p+Z*(end-.078)+Y*(edge(end)*.5),(.17,edge(end),.156),tint,AGGREGATE)


def dry(near,double=False):
    # The single's gable ends face the sides, not the door. The group
    # double has two recesses along its long side and a pair of flues.
    m=Model()
    width=5.8 if double else 3.33
    depth=4.03 if double else 5.117
    a=width*.5
    b=depth*.5
    wall=rgb('89776a')
    ink=rgb('695344')
    wash=rgb('998777')
    eave=2.204
    gable_top=2.827
    front=.76 if double else .364
    back=-b+.197
    box(m,-Y*.209,(width-.13,.513,depth-.06),CEMENT,CAST)
    sill=2.164
    def edge(z):
        return gable_top-.031-abs(z)*(gable_top-eave)/b
    box(m,Y*(sill*.5-.015)+Z*(front+back)*.5,(width-.38,sill+.03,front-back),wall,AGGREGATE)
    # The gable slopes through the enclosed part and the open porch.
    # Close both ends at the underside of the standing seam, retaining
    # the daylight over the free-standing privacy screen.
    for end,s in [(back,-1),(front,1)]:
        box(m,Y*((edge(end)+sill)*.5-.004)+Z*(end-.032*s),
            (width-.381,edge(end)-sill+.008,.065),wall,AGGREGATE)
        if near:
            box(m,Y*(edge(end)-.034)+Z*(end+s*.024),(width-.39,.058,.068),ink*.78,STEEL)
    for s in (-1,1):
        normal=X*s
        u=normal*(a-.19)
        for start,end in [(back,0),(0,front)]:
            m.quad([u+Y*sill+Z*start,u+Y*sill+Z*end,u+Y*edge(end)+Z*end,
                    u+Y*edge(start)+Z*start],normal,wall,AGGREGATE)
        if not double:
            # High trapezoidal vent and a pictogram on the approach wall.
            p=u+normal*.009
            m.quad([p-Z*1.791+Y*2.182,p-Z*.223+Y*2.182,p-Z*.223+Y*2.565,
                    p-Z*1.791+Y*2.236],normal,IRON,STEEL)
            if near:
                for k in range(8):
                    h=2.196+.042*k
                    z=-1.09+.09*k
                    length=.858-.091*k
                    m.plate(p+normal*.008+Y*h+Z*z,-Z*s*length,Y*.012-normal*.011,ink,STEEL)
            decal(m,p+Y*1.417+Z*.046,-Z*s,normal,near)
            m.beam(normal*(a-.224)+Z*(b-.2),normal*(a-.224)+Z*(b-.197)+Y*2.235,
                   .156,.124,ink,STEEL,guide=X)
        else:
            light(m,u-.493*Z+Y*2.045,-Z*s,normal,1.236,.303,near,True)
            decal(m,X*s*2.413+Y*1.45+Z*(front+.004),X,Z,near)
        # Profiled eave, edge strip, four lapped deck panels on top.
        high=Y*gable_top
        low=Z*b*s+Y*eave
        up=norm(Y+Z*s*((gable_top-eave)/b))
        m.beam(high,low,width,.113,ink,BOARD,guide=X,chamfer=.017)
        m.beam(low-X*a,low+X*a,.065,.139,wash,BOARD,guide=Z)
        for t in (-1,1):
            origin=X*t*a
            m.beam(origin+high,origin+low,.064,.144,wash,BOARD,guide=X)
        if near:
            for j in range(1,7 if double else 5):
                x=width*(j/(7. if double else 5.)-.5)
                m.beam(high+X*x+up*.063,low+X*x+up*.063,.031,.018,ink*.673,STEEL,guide=X)
    m.beam(gable_top*Y-X*a,gable_top*Y+X*a,.132,.157,ink*.831,STEEL,guide=Z)
    if double:
        for t in (-1,1):
            vent(m,X*t*1.287-1.362*Z,near)
            opening(m,X*t*1.426+Z*front+Y*.054,X,Z,.976,2.083,ink*.686,near)
            section(m,X*t*2.627,front,b-.16,edge,wall)
        section(m,O,front,b-.16,edge,wall)
    else:
        vent(m,-Z*1.735+X*.238,near)
        opening(m,-X*.226+Z*front+Y*.048,X,Z,.982,2.092,ink*.744,near)
        box(m,Z*(b-.214)+Y*.865,(2.771,1.694,.094),ink*.862,STEEL)
        if near:
            for h in (.197,1.626):
                box(m,Z*(b-.218)+Y*h,(2.77,.043,.109),FRAME*.657,STEEL)
    return m.output()


def build(lib):
    for name,fn in [('Cotton',comfort),('Vault',dry),('Double',lambda n:dry(n,True))]:
        lib.add('pitch'+name,56,[fn(near) for near in (True,False)])
