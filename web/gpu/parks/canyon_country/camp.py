"""Rim picnic tables, trail rails, campground and the solar field.

Plan anchors come from the 2024 Utah windows. Furnishings, colour and
facade details are game art. The bridges themselves are in stone.py.
"""
import numpy as np
from country import xy
from geometry import grid
from camping import base,canvas,bench,lantern,chair,panel
from places import Frame,windows
from signs import label

def site(g,p,e,n,yaw=0.,pad=3.6):
    x,z=xy('mes',(e,n))
    g.pads.append((x,z,pad))
    return base(g,p,x,z,yaw)

def shaded(f):
    # Two short shade wings and a raised, narrow vent over the table.
    bench(f)
    for x in (-1.56,1.56):
        for z in (-1.22,1.22):
            f.box(x,1.,z,.117,2.93,.117,'483f36',9,end=498)
            f.edge(x,0,z,.139,2.45)
            f.post((x,1.92,z),(x*.63,2.44,z),.077,'875333',kind=9,end=322)
        f.box(x,2.31,0,.137,.16,3.51,'513a2c',end=471)
    for z in (-1.41,0,1.41):
        f.box(0,2.408,z,4.158,.14,.142,'92582d',end=653)
    for s in (-1,1):
        f.post((0,2.745,0),(0,2.455,s*1.846),4.29,'be7445',.122,kind=9,end=742)
        for x in np.linspace(-1.99,1.99,15):
            f.post((x,2.795,0),(x,2.511,s*1.841),.046,'d88e5d',kind=9,end=220)
    f.box(0,2.844,0,4.39,.138,.221,'e09a65',9,end=737)

def tent(f):
    canvas(f)
    pt=f.p(-.615,0,2.844)
    seat=Frame(f.g,pt,f.yaw-.35)
    chair(seat)
    lantern(seat,1.21,.031,-.19)

def rails(g,p):
    # Short returns on the sides leave an opening at the lookout itself.
    for k,start,end in [('point',28.,40.),('sipapu',76.,90.),
                        ('kachina',185.,201.),('owachomo',64.,80.)]:
        r=p.area.by[k]
        for side in (-1,1):
            s=np.linspace(start,end,1+round((end-start)/2.25))
            q=r.pos(s,(r.half+.63)*side)
            soil=p.field(q[:,0],q[:,2])
            ok=(p.area.gap(q[:,::2])>.39)&(np.abs(soil-q[:,1])<.71)
            foot=q.copy()
            foot[:,1]=np.minimum(soil,q[:,1])-.295
            g.beam(foot[ok],q[ok]+[0,.931,0],.126,'4b3424',end=477)
            g.solid(q[ok],.112,.921)
            span=ok[1:]&ok[:-1]
            for top,d,c in [(.46,.061,'68442c'),(.92,.117,'9b6239')]:
                a=q[:-1][span]+[0,top,0]
                b=q[1:][span]+[0,top,0]
                g.beam(a,b,.156,c,depth=d,end=471)
            for index in (0,-1):
                if not ok[index]:continue
                h=q[index,1]-foot[index,1]+.945
                g.box(foot[index]+[0,h*.5,0],[.416,h,.414],'a46d49',kind=5,end=514)
                g.box(q[index]+[0,1.025,0],[.479,.14,.478],'e9c086',kind=5,end=547)
                g.solid(q[index],.253,1.)

def solar(g,p):
    # Seven staggered rows in mes-center. Each pair of legs follows the
    # slope while the cells share one tilt and a narrow aluminium frame.
    for row,(e,n,count) in enumerate([(590239,4162770,8),(590240,4162775.6,8),
                                    (590241,4162781.1,8),(590242,4162786.5,8),
                                    (590272,4162798,8),(590276,4162803.5,8),
                                    (590276,4162809.1,4)]):
        for j in range(count):
            f=site(g,p,e+j*7.63,n+j*.34,-.044,4.2)
            for x in (-2.38,2.38):
                f.box(x,.556,0,.151,2.36,.157,'999992',9,end=313)
                f.edge(x,-.14,0,.152,1.74)
                f.post((x,.866,0),(x,2.178,-.97),.093,'9b9e9d',kind=9,end=287)
            for z in (-1.177,0,1.177):
                f.box(0,1.58-.532*z,z,7.082,.092,.094,'dee0d8',9,end=420)
            for i in range(6):
                x0=(i-3)*1.17+.017
                shade=['193548','22445a','233e59','294965'][(i+row*2+j)%4]
                panel(g,[[f.p(x,1.586-.532*z,z) for x in (x0,x0+1.143)]
                        for z in (1.162,-1.162)],shade,kind=11,end=597)
                f.post((x0,2.224,-1.173),(x0,.978,1.183),.042,'abc4c8',kind=9,end=188)
            f.box(0,1.34,0,6.795,.237,.251,'6a6152',9,end=518)
            f.edge(np.linspace(-3.1,3.1,7),0,0,.69,1.724)

def center(g,p):
    # Octagonal hall with a recessed glazed porch and a west service wing.
    f=site(g,p,590310,4162966,-.327,15.)
    for low,h,rd,c in [(-2.,2.426,10.22,'976845'),(.425,3.31,9.44,'d6a477'),
                       (3.71,.39,10.48,'70442e'),(4.10,.27,10.43,'e5bb8a'),
                       (4.36,.12,10.1,'f9e7ce'),(4.48,1.31,4.02,'c99160'),
                       (5.78,.31,4.62,'743f29'),(6.08,.13,4.616,'ffe3c7')]:
        # Duplicate corners for a flat normal per wall. Cover both
        # horizontal faces without bevelled shading across an entire roof.
        a=np.arange(9)*np.pi*.25+np.pi/8
        x,z=rd*np.cos(a),rd*np.sin(a)
        for i in range(8):
            panel(g,[[f.p(x[j],y,z[j]) for j in (i+1,i)]
                     for y in (low,low+h)],c,kind=5,end=1740)
        for y,normal in [(low,-1),(low+h,1)]:
            q=f.p(np.array([x*0,x]),y,np.array([z*0,z]))
            g.static(grid(q,c,5,normals=np.broadcast_to([0,normal,0],q.shape)),end=1740)
    for i in range(8):
        side=Frame(g,f.o,f.yaw+i*np.pi/4)
        for x in [-2.1,0,2.1]:
            windows(side,x,2.12,8.797,1.66,1.92,i%3==0)
        side.edge(np.arange(-3.3,3.4,1.),0,8.024,1.013,4.28)
        side.box(0,5.198,3.75,2.74,.681,.147,'345653',11,end=740)
    wing=site(g,p,590294,4162971,-.36,10.)
    wing.box(0,1.23,0,9.97,5.22,12.15,'a9774e',5,end=1383)
    wing.box(0,3.872,0,11.38,.38,13.,'76513b',5,end=1435)
    wing.box(0,4.091,0,11.37,.13,13.,'ead9b8',5,end=1388)
    for x in (-4.35,4.35):wing.edge(x,0,np.arange(-5.4,5.5,.9),.849,4.)
    for z in (-5.59,5.59):wing.edge(np.arange(-4.,4.1,.97),0,z,.687,4.)
    for x in (-2.57,.1,2.77):windows(wing,x,2.33,6.073,1.77,1.63)
    f.box(0,1.688,8.99,3.002,2.871,.37,'70513c',end=433)
    for x in (-.718,.718):
        f.box(x,1.805,9.207,1.25,2.27,.11,'214548',11,end=516)
        f.box(x*.25,1.563,9.285,.071,.686,.119,'daae6f',9,end=174)
    for x in (-4.45,4.45):
        f.box(x,1.225,12.19,.445,4.62,.43,'855338',end=598)
        f.edge(x,0,12.19,.276,3.73)
    f.box(0,3.425,10.69,10.437,.252,4.86,'8c593b',end=584)
    f.box(0,3.447,13.098,9.86,.824,.369,'433727',end=704)
    label(f,'NATURAL BRIDGES',0,3.447,13.3,.485,9.32,end=320)
    for x in np.linspace(-4.98,4.98,27):
        f.box(x,3.71,10.675,.198,.228,5.35,'c78143',end=479)

def install(g,p):
    rails(g,p)
    center(g,p)
    solar(g,p)
    for e,n,a in [(595201,4114789,-.355),(595204,4114846,.34),(595234,4114841,.18),
                  (595309,4114810,-.45),(595361,4114794,-.56)]:
        shaded(site(g,p,e,n,a))
    for e,n,a in [(595484,4114840,.11),(595615,4114783,.86),
                  (589586,4162935,-2.51),(589616,4162961,.33),(589565,4162942,-1.42)]:
        tent(site(g,p,e,n,a,5.1))
    for e,n,a in [(595495,4114843,-.21),(595621,4114780,.245),(595220,4114851,-.91),
                  (589591,4162942,-.25),(589617,4162949,.82),(589575,4162959,-.71),
                  (590277,4162958,-.35),(590268,4162953,.14)]:
        bench(site(g,p,e,n,a))
