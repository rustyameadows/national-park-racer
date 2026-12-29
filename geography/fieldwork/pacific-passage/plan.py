"""What is timed, what is walked and what is an alternative.

Orders are local to each park. Gaps never count towards a race. Measured
axes are in metres. Engine scale, starting grids and sectors are design.
"""
import json
from functools import lru_cache
import numpy as np
import shapely as sh
from scipy.ndimage import gaussian_filter1d
from paths import ROOT, ZONE, AREA, TO, routes
from alignment import fitted
from heights import follow, sample

TRAIL=ROOT/'geography/tour'
LAKE=(1210.,8350.)
PASS=345.
BEACH=1390.
GRID=320.

def trace(roads,steps,soft=0):
    segments=[]
    for key,start,end in steps:
        g=roads[key]
        if start is None:start=g.length
        if end is None:end=g.length
        if max(start,end)>g.length+.05:raise ValueError((key,start,end,g.length))
        pts=follow(g,np.linspace(start,end,round(abs(end-start)*2)+1))
        if segments:
            if np.linalg.norm(segments[-1][-1]-pts[0])>.05:raise ValueError(key)
            pts=pts[1:]
        segments.append(pts)
    p=np.vstack(segments)
    if soft:
        # Limit rounding to a few metres at either side of the two joins.
        ends=np.cumsum([len(seg) for seg in segments])[:-1]
        for j,c in enumerate(ends):
            sigma=soft if j==0 else min(soft,5.3)
            w=np.clip(1.5-np.abs(np.arange(len(p))-c)/(sigma*8),0,1)
            p+=w[:,None]*(gaussian_filter1d(p,sigma*2,axis=0)-p)
    return sh.LineString(p)

def classic():
    rows=np.loadtxt(TRAIL/'charts/OLYM-line.csv',delimiter=',',skiprows=1)
    return sh.LineString(np.vstack([rows[:,1:3],rows[0,1:3]]))

def circuit_source():
    geo=json.loads((TRAIL/'routes/OLYM.geojson').read_text())
    f=geo['features'][0] if geo['type']=='FeatureCollection' else geo
    return sh.transform(sh.force_2d(sh.geometry.shape(f['geometry'])),TO['hoh'].transform,interleaved=False)


def junction(g,key,end=0,roads=None):
    m=roads if roads is not None else survey()
    return g.project(sh.Point(m[key].coords[end]))


def connectors(r):
    gate=junction(r['strait'],'beach',roads=r)
    branch=junction(r['landing'],'engle',roads=r)
    return {
      'crossing':[('strait',0.,gate),('beach',0.,None)],
      'harbour':[('landing',0.,branch),('engle',0.,None)],
    }

@lru_cache(None)
def survey():
    r=fitted()
    for k,steps in connectors(r).items():r[k]=trace(r,steps,6.0)
    r['classic']=classic()
    return r

def west():
    return survey()['crossing'].length-survey()['beach'].length+BEACH

def choices():
    r=survey()
    return {
      'DIAB':[('Diablo Lake','cascade',*LAKE),('The lower climb','cascade',150.,4210.),
              ('Thunder Arm descent','cascade',9550.,5060.)],
      'DECP':[('Deception Pass','crossing',PASS,west()),('From the south','strait',6690.,2010.),
              ('Between lakes','strait',305.,7040.)],
      'EBEY':[('Ebey’s Landing','landing',0.,r['landing'].length),
              ('South to the harbour','harbour',235.,r['harbour'].length-168.),
              ('Up from the beach','landing',3770.,950.)],
      'OLYM':[('Hall of Mosses','classic',0.,r['classic'].length),
              ('Spruce Nature Trail','spruce',0.,r['spruce'].length),
              ('Hoh Road','hohRoad',160.,1650.)],
    }

def sectors():
    return {
     'DIAB':[(LAKE[0],'North Cascades'),(2070.,'The high shelf'),(3130.,'West arm'),
       (4260.,'The long drop'),(5200.,'Colonial Creek'),(5610.,'Thunder Arm'),(6260.,'The forest'),
       (7190.,'The climb'),(7810.,'Diablo Lake Overlook')],
     'DECP':[(PASS,'Fidalgo Island'),(1510.,'Lake road'),(2660.,'Rosario Road'),
       (3370.,'The headland'),(3910.,'Canoe Pass'),(4074.,'Pass Island'),(4160.,'Deception Pass'),
       (4690.,'Whidbey Island'),(5290.,'Park entrance'),(5830.,'Cranberry Lake'),(6440.,'West Beach')],
     'EBEY':[(GRID,'Ebey’s Prairie'),(1100.,'The straight'),(1950.,'Hill Road'),(2620.,'Across the fields'),
       (3130.,'Down the bluff'),(3730.,'Beach turn'),(4200.,'Up from the water'),
       (5320.,'Cook Road'),(5990.,'Terry Road'),(6510.,'Coupeville'),(100.,'Engle Road')]}

def timing_axes():
    return dict(DIAB=('cascade',*LAKE),DECP=('crossing',PASS,west()),EBEY=('landing',GRID,GRID))
