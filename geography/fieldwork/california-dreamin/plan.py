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
GRID=315.
CLIFF=(2490.,12890.)
SLALOM=4510.
FAN=1250.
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
    rows=np.loadtxt(TRAIL/'charts/REDW-line.csv',delimiter=',',skiprows=1)
    return sh.LineString(np.vstack([rows[:,1:3],rows[0,1:3]]))

def circuit_source():
    geo=json.loads((TRAIL/'routes/REDW.geojson').read_text())
    f=geo['features'][0] if geo['type']=='FeatureCollection' else geo
    return sh.transform(sh.force_2d(sh.geometry.shape(f['geometry'])),TO['red'].transform,interleaved=False)


def junction(g,key,end=0,roads=None):
    m=roads if roads is not None else survey()
    return g.project(sh.Point(m[key].coords[end]))

def connectors(r):
    h=r['heeser'];pch=r['pch']
    little=junction(h,'village',0,r)
    lansing=junction(h,'village',-1,r)
    x=junction(pch,'snake',-1,r)
    y=junction(pch,'beach',0,r)
    return dict(
     lap=[('heeser',GRID,None),('heeser',0,GRID)],
     town=[('heeser',GRID,little),('village',0,None),('heeser',lansing,None),('heeser',0,GRID)],
     streets=[('heeser',2590.,lansing),('village',None,junction(r['village'],'ukiah',-1,r)),
              ('ukiah',None,0.),('village',junction(r['village'],'ukiah',0,r),0.),
              ('heeser',little,junction(h,'spur',0,r)),('spur',0,None)],
     descent=[('snake',SLALOM-100,None),('pch',x,y),('beach',0,None)],
     cove=[('pch',620.,y),('beach',0,None)])

@lru_cache(None)
def survey():
    r=fitted()
    for name,arms in connectors(r).items():r[name]=trace(r,arms,0. if name=='lap' else 5.6)
    r['classic']=classic()
    return r

def ocean_end(k='descent'):
    return survey()[k].length-(survey()['beach'].length-FAN)

def choices():
    r=survey()
    return {
     'BALD':[('Lady Bird Johnson Grove','classic',0.,r['classic'].length),
             ('Bald Hills ascent','bald',150.,4170.),
             ('The prairie descent','bald',10700.,4600.)],
     'MEND':[('Heeser Drive','lap',0.,r['lap'].length),
             ('Main Street return','town',0.,r['town'].length),
             ('Ukiah Street sprint','streets',65.,r['streets'].length-72.)],
     'PSUR':[('Highway 1','one',*CLIFF),
             ('The arches','one',210.,4830.),
             ('Hurricane climb','one',10320.,5610.),
             ('Point Sur approach','one',9950.,15040.)],
     'LEOC':[('Mulholland to North Beach','descent',100.,ocean_end()),
             ('Upper Mulholland','snake',130.,5790.),
             ('Pacific Coast Highway','cove',95.,ocean_end('cove'))]}

def sectors():
    # The circuit sectors below correspond to the unrotated physical road.
    r=survey();pch=junction(r['descent'],'snake',-1)
    gate=junction(r['descent'],'beach')
    return {
      'MEND':[(GRID,'Heeser Drive'),(619.,'West bend'),(1080.,'Goat Island'),
              (1340.,'Little Lake'),(1785.,'The village'),(2214.,'Lansing'),(2690.,'North rise'),(118.,'Bluff turn')],
      'PSUR':[(CLIFF[0],'Big Sur'),(3200.,'Rocky Creek'),(4220.,'Bixby Creek'),
              (5240.,'The climb'),(6200.,'Hurricane Point'),(7490.,'The long descent'),
              (8790.,'Switchback'),(9610.,'Little Sur River'),(10630.,'Sand hills'),(11950.,'Point Sur')],
      'LEOC':[(100.,'Mulholland'),(815.,'Upper bends'),(1850.,'Canyon floor'),
              (3200.,'Sequit rise'),(4160.,'The notch'),(5210.,'Lower bends'),
              (6120.,'Sycamore run'),(pch,'Coast Highway'),(gate,'Park entrance'),
              (gate+398.,'Under the highway'),(gate+804.,'North Beach')]}

def timing_axes():
    return dict(MEND=('heeser',GRID,GRID),PSUR=('one',*CLIFF),
                LEOC=('descent',100.,ocean_end()))
