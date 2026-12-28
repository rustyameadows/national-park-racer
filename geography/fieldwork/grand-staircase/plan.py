"""Timed sections of the Grand Staircase and separate local alternatives.

Horizontal metres along an oriented arm. The clock never runs between stops.
The existing Bryce timer measures the three-dimensional lap at its original scale.
"""
from functools import lru_cache
import numpy as np
import shapely as sh
from paths import ROOT,ZONE,AREA,routes,utm,LINES
from alignment import fitted

TRACE=ROOT/'bryce/trace.dat'
CREST=(5550.,15540.)
WALLS=(16940.,27720.)
TWISTS=(1690.,7920.)

def classic():
    data=np.fromfile(TRACE,'<f4').reshape(-1,7).astype('d')
    points=utm('bry',data[:,[0,2]]/1.9)
    heights=data[:,1]/1.9+2300
    return np.vstack([points,points[0]]),np.r_[heights,heights[0]]

def circuit_source():
    return sh.reverse(routes()['navajo'])

@lru_cache(None)
def survey():
    lines=fitted()
    lines['classic']=sh.LineString(classic()[0])
    return lines

def junction(g,key,end=0,roads=None):
    return g.project(sh.Point((roads if roads is not None else survey())[key].coords[end]))

def choices():
    r=survey()
    return {
      'AMPH':[('Navajo Loop','classic',0.,r['classic'].length),
              ('Bryce Point Road','point',90.,3005.),('Fairyland to Inspiration','park',168.,4345.)],
      'HOGB':[('The Hogback','highway',*CREST),('Calf Creek descent','highway',13610.,6350.),
              ('The Boulder bends','highway',18240.,25710.)],
      'LCYN':[('Long Canyon','burr',*WALLS),('The Deer Creek road','burr',3130.,10955.),
              ('Back down to the Gulch','burr',22165.,15805.),('Circle Cliffs','burr',35980.,46060.)],
      'BURR':[('Burr Trail Switchbacks','fold',*TWISTS),('Climb the Fold','fold',7885.,3180.),
              ('Along Strike Valley','notom',130.,7540.)]}

def timing_axes():
    return dict(HOGB=('highway',*CREST),LCYN=('burr',*WALLS),BURR=('fold',*TWISTS))

def sectors():
    return {
      'HOGB':[(CREST[0],'River descent'),(6165.,'Escalante River'),(6800.,'Slickrock bend'),
              (8030.,'Calf Creek'),(9140.,'The climb'),(10160.,'High shelf'),(11760.,'The domes'),
              (13090.,'The Hogback'),(14440.,'Last ridge')],
      'LCYN':[(WALLS[0],'The Gulch'),(17790.,'Inside wall'),(18940.,'Sandstone bends'),
              (20280.,'Wingate'),(21430.,'Dark alcove'),(22690.,'Brush flats'),
              (24120.,'Red ramparts'),(25760.,'Pale cap'),(26980.,'The opening')],
      'BURR':[(TWISTS[0],'Capitol Reef'),(2480.,'The west slope'),(3475.,'Upper Muley'),
              (4230.,'The red cut'),(5110.,'Waterpocket Fold'),(5760.,'First hairpin'),
              (6240.,'Below the rim'),(6810.,'The lower turns'),(7220.,'East narrows')]}
