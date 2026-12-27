"""Local Lost & Found windows, approaches and two resting places per item.

These kiosks and letters are fictional. The stop, trail and road station
references stay attached to the measured routes as their surfaces change.
"""
import numpy as np

from places import Frame, PI, gable
from signs import label

# area, ribbon, metres along, side. Place a window a few metres clear
# of the driving line, with the visitor facing a signed counter.
WINDOWS={
    'SHEN':('ridge','Buck Hollow',82,-1),
    'ABBT':('peaks','lake',1233,-1),
    'LINN':('linn','Visitor center',53,1),
    'SMKY':('sugar','Sugarlands',33,-1),
}

# (stop, path, station of the object, lateral, direction from approach)
# The two pickups are separated on the same trail. Approach lines lead
# in from the same side of the item. There is no travel by coordinate alone.
LETTERS={
  'SHEN':[(1,'Tunnel Overlook',80,-1.89,1),(3,'Hazel Mountain',94,-1.88,1),
          (4,'Pinnacles',48,-1.87,-1),(7,'Thorofare',123,-1.84,1),(8,'tunnel',27083,3.28,1)],
  'ABBT':[(1,'lake',31,1.21,1),(2,'lake',255,-1.28,1),(3,'lake',628,1.47,1),
          (5,'Lodge lane',42,-1.28,1),(6,'Johnson Farm',42,.81,1)],
  'LINN':[(2,'Rough Ridge',41,-1.32,1),(3,'Tanawha Trail',123,.58,1),
          (4,'Visitor center',27,-1.38,1),(5,'Viaduct trail',44,.59,1),(6,'Beacon Heights',36,-1.27,1)],
  'SMKY':[(2,'fighting',516,1.05,-1),(4,'Cataract Falls',428,.92,1),
          (9,'Trillium Gap',2073,.37,1),(12,'John Oliver',42,-.98,1),(13,'Millrace path',205,.65,1)]
}


def outpost(g,t,plates,window=None,letters=None):
    name,path,s,side=window or WINDOWS[t.code]
    p=next(p for p in plates if p.area.name==name)
    road=next(r for r in p.area.roads if r.name==path)
    center=road.pos(s,side*(road.half+3.9))
    f=Frame(g,center,road.bearing(s)+side*PI*.5)
    x,z=f.o[[0,2]]
    g.pads.append((x,z,7.7))
    # Match the counter and shelf height used by the shared prop renderer.
    def ground(x,z):
        q=f.p(x,0,z)
        return float(p.field(q[:1],q[2:3])[0])
    f.o[1]=max(ground(x,z) for x in [-2.1,0,2.1] for z in [-1.48,0,1.48])
    f.box(0,-.81,0,4.32,1.99,2.28,'746552',5)
    f.box(0,.84,0,4.15,1.24,1.88,'915527')
    f.box(0,2.07,-.86,4.15,1.74,.21,'59301e')
    f.box(0,2.,-.72,3.74,1.25,.18,'174343')
    for i in (-1,1):
        f.box(i*1.96,1.6,0,.28,2.88,1.96,'985b35')
        f.box(i*1.92,2.,1.01,.19,2.18,.17,'ba7c41')
        f.box(i*1.63,2.18,.98,.15,.32,.14,'ffd278',15,end=126)
    f.box(0,1.411,.946,4.34,.13,.72,'d99b54')
    f.box(0,2.895,1.035,4.34,.64,.22,'124244')
    label(f,'LOST & FOUND',0,2.895,1.155,.304,3.97)
    label(f,'RANGER STATION',0,2.21,-.602,.158,2.71)
    gable(f,4.06,2.04,3.32,.92,'25403d')
    f.edge(np.arange(-1.85,2.,.51),-1,0,1.,4.38)
    face=f.ez[[0,2]]
    at=road.pos(s-9.,side*1.1)[[0,2]]
    sites=[]
    for stop,labelled,where,lateral,direction in (letters or LETTERS[t.code]):
        r=next(r for a in t.areas for r in a.roads if r.name==labelled)
        spots=[]
        for offset in [0,7.7]:
            d=where+offset*direction
            assert 0<d<r.axis[-1] and abs(lateral)<r.half
            found=r.pos(d,lateral)[[0,2]]
            near=r.pos(d-direction*(6.3 if labelled=='Trillium Gap' else 10.8),lateral*.24)[[0,2]]
            spots.extend([found,near])
        sites.append(dict(title=t.stops[stop]['name'],points=np.round(spots,4).tolist()))
    return dict(shelf=float(f.o[1]),post=[float(x),float(z)],outward=face.tolist(),arrival=at.tolist(),sites=sites)
