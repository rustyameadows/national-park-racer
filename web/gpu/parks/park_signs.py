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


def build(lib):
    for key in ('White','Flora','Sites','Speed','Stop'):
        lib.add('pitch'+key,56,[rules(n,key) for n in (True,False)])
    for key,fn in [('Waste',trough),('FenceBin',lambda n:trough(n,True)),('Tap',tap),('Mesh',mesh)]:
        lib.add('pitch'+key,56,[fn(n) for n in (True,False)])
