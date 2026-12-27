"""Hilo streets, skyline and fairways.

Bands and footprints come from the one-metre height envelope. The two
waterfront arcs, garage, eastern blocks and short roofs around the port
are interpreted at game scale. See the demolition note in the Hilo study
before projecting the older bay buildings back onto the shoreline.
"""
import numpy as np
from scipy.spatial import cKDTree

from geometry import place, rgb
from places import Frame, pad, UP, PI, gable
from roads import band
from routes import sidewalk
from forest import tint

COLORS=['dfdbba','d3d8d1','cdbfaa','ccc5b3','d6c8bc','bfb9b1']
CAP=['4a6965','758889','785f56','628984','ac6447','7d7470']


def wing(g,p,x,z,w,d,yaw,h,levels,rim,glass='385b63'):
    """Balconies and galleries step with the roof under a light parapet."""
    f=pad(g,p,x,z,np.radians(yaw))
    f.o[1]=max(1.5,f.o[1])
    wall=COLORS[levels%len(COLORS)]
    shade='faebd3'
    # Use one spine. Cast solid contacts at the outer wall only. Plant
    # exclusions include the balconies and the galleries at each corner.
    f.box(0,(h-3)*.5,0,w,h+3,d,wall,5)
    f.box(0,h+.18,0,w+.88,.45,d+1.86,shade,5)
    f.box(0,h+.42,0,w-.29,.105,d-.32,'7c7774',5)
    f.box(w*.21,h+1.23,1.,w*.18,2.05,d*.31,rim,5)
    f.box(-w*.32,h+.94,.5,w*.14,1.47,d*.41,wall,5)
    for q in f.p(np.linspace(-w*.45,w*.45,max(int(w/6),2)),0,0):
        g.pads.append((q[0],q[2],d*.57+2.))
    count=max(3,int(w/4.9))
    div=np.linspace(-w*.5+.3,w*.5-.3,count+1)
    for sign in (-1,1):
        f.edge(np.linspace(-w*.5,w*.5,round(w*.84)),0,sign*d*.5,.79,h)
        f.edge(sign*w*.5,0,np.linspace(-d*.5,d*.5,round(d*.84)),.8,h)
        face=sign*d*.5
        f.box(0,h*.52,face+sign*.086,w-.84,h*.91,.09,glass,11,end=1726)
        f.box(div,h*.5,face+sign*.68,.29,h,1.52,wall,5,end=899)
        f.box((div[:-1]+div[1:])*.5,h*.526,face+sign*.182,.073,h*.928,.089,
              'afab96',5,end=333)
        for y in np.linspace(0,h,levels+1):
            f.box(0,y,face+sign*.76,w+.32,.299,1.92,shade,5,end=1605)
            f.box(0,y-.195,face+sign*1.49,w+.27,.18,.419,rim,5,end=640)
            if y<h and levels>2:
                f.box(0,y+.55,face+sign*1.58,w-.2,.811,.091,rim,5,end=551)
                f.box(0,y+1.09,face+sign*1.65,w+.11,.081,.175,shade,5,end=430)
        # The narrow end of each building faces the road. Give it its
        # own shaded vertical stair windows and an entrance canopy.
        end=sign*w*.5
        f.box(end+sign*.06,h*.5,0,.18,h*.97,2.3,glass,11,end=1177)
        f.box(end+sign*.91,h*.49,-2.91,2.01,h*1.07,2.48,rim,5)
        f.box(end+sign*1.24,3.43,.74,3.09,.43,d*.57,shade,5)
        for y in np.linspace(1,h-1,levels):
            f.box(end+sign*.19,y,-.27,.28,.33,2.82,wall,5,end=624)


def sheds(g,p):
    # Curved double wing, conference roof, club house, three residential
    # blocks, and the small shed by the eastern inlet. Leave a clearing at
    # x=478 z=-310. The 2022–23 return there predates demolition.
    for spec in [(604,-398,55,16,104,30.5,9,'b2c4bf'),
                 (589,-344,51,15,112,33.5,10,'b9c4bf'),
                 (548,-368,47,22,-36,6.54,2,'8d7867'),
                 (548,-319,39,17,39,6.61,2,'c69b76'),
                 (593,-160,37,16,39,4.1,1,'4d7774'),
                 (724,-249,59,22,-38,17.1,5,'99ada6'),
                 (752,-215,47,19,-45,22.32,7,'baa98b'),
                 (780,-191,41,16,-45,10.,3,'7cbbb6'),
                 (832,-152,24,11,-8,10.62,3,'98ada9')]:
        wing(g,p,*spec)
    # The large, lower roofs south of the gardens. Scaled external masses,
    # including the service court. These are not game businesses.
    for j,(x,z,w,d,a,h) in enumerate([
            (161,249,46,33,-3,10.), (26,252,22,14,4,5.1), (248,111,39,14,85,6.2),
            (755,375,39,17,55,6.53),(768,329,93,14,-35,6.47),(781,282,41,17,55,6.73),
            (816,335,43,14,55,4.3),(861,391,44,19,-27,5.55),(592,433,55,36,-2,6.31),
            (324,491,68,42,-1,6.39),(176,555,54,13,48,8.23),(476,641,95,32,2,6.17)]):
        f=pad(g,p,x,z,np.radians(a))
        f.o[1]=max(f.o[1],1.)
        shade=COLORS[j%len(COLORS)]
        f.box(0,h*.5-1.41,0,w,h+2.82,d,shade,5)
        gable(f,w,d,h,1.52,CAP[j%len(CAP)],shade,.701)
        for q in f.p(np.arange(-w*.43,w*.445,6),0,0):
            g.pads.append((q[0],q[2],d*.57+1.2))
        for side in (-1,1):
            u=side*d*.5
            f.edge(np.linspace(-w*.5,w*.5,round(w*.85)),0,u,.84,h)
            f.edge(side*w*.5,0,np.linspace(-d*.5,d*.5,round(d*.85)),.84,h)
            f.box(0,h-.97,u+side*.063,w-.73,1.21,.11,'42615a',11,end=988)
            f.box(np.arange(-w*.5+.43,w*.5,2.04),h-.99,u+side*.14,.115,1.33,.144,shade,5,end=362)
            f.box(0,1.49,u+side*.089,4.35,3.43,.18,'63797a',5)
            f.box(0,3.35,u+side*.82,6.41,.28,2.12,'557265',20)


def street(g,p):
    # Crossings are set back from all branches. Segments of curb give way
    # to grass shoulders at the seaside. Keep the opening onto the pond.
    r=p.area.by['garden']
    outer=p.area.by['peninsula']
    for a,b,side in [(38,127,-1),(92,162,1),(414,478,-1),(509,541,-1),
                     (588,769,-1),(589,689,1),(851,895,-1),(943,1044,-1)]:
        sidewalk(g,r,a,b,side,1.61)
    for a,b,side in [(36,174,-1),(225,337,1),(343,488,-1),(806,1020,-1),
                     (1109,1611,-1),(1133,1621,1),(1663,1841,-1)]:
        sidewalk(g,outer,a,b,side,1.91)
    for road,d in [(r,64),(r,519),(r,545),(r,854),(r,1020),
                   (outer,28),(outer,338),(outer,808),(outer,1103),(outer,1626)]:
        for c in np.arange(-road.half+.6,road.half-.35,.97):
            lift=.067 if road==outer else .033
            band(g,road,d-1.56,d+1.56,[c-.245,c+.245],[lift,lift],'efe7d4',16,.56,limit=232)
    # Narrow asphalt band along the service road, separated from the grass.
    for a,b in [(590.,757.),(867.,1038.)]:
        for sign in (-1,1):
            band(g,r,a,b,[sign*.056,sign*.158],[.024,.024],'eeaf3c',16,1.06)
    lanes=cKDTree(p.paths)
    widths=np.concatenate([road.width for road in p.area.roads])
    for road,start,end,spacing,side in [(r,45,297,47.,1),(r,416,485,51.,-1),
            (r,582,1040,53.,-1),(outer,34,1025,49.,-1),(outer,1121,1834,53.,1)]:
        for j,d in enumerate(np.arange(start,end,spacing)):
            x,y,z=road.pos(d,side*(road.half+2.61))
            f=pad(g,p,x,z,road.bearing(d))
            dist,i=lanes.query([x,z])
            if f.o[1]<.57 or dist<widths[i]+1.97:continue
            if any((x-a)**2+(z-b)**2<(u+.22)**2 for a,b,u in g.pads):continue
            g.pads.append((x,z,1.37))
            g.solid(f.o,.178,6.98)
            pole='536461'
            f.post((0,-.4,0),(0,6.04,0),.112,pole,kind=5,end=441)
            f.box(0,.47,0,.256,1.36,.254,pole,5,end=291)
            f.post((0,5.71,0),(-side*.53,6.47,0),.088,pole,kind=5,end=387)
            f.post((-side*.53,6.47,0),(-side*1.36,6.58,0),.094,pole,kind=5,end=342)
            f.box(-side*1.53,6.56,0,.73,.194,.36,pole,5,end=584)
            f.box(-side*1.56,6.45,0,.436,.125,.254,'ffda94',15,end=334)


def install(g,p):
    sheds(g,p)
    street(g,p)
