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
MEADOW=2860.   # cut the transfer west of Tuolumne before exporting
GRID=0.
GIANT=(152.,8430.)
RIVER=(11200.,212.)  # distances on the eastbound source road, in race order
PASS=(3580.,19412.)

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
    rows=np.loadtxt(TRAIL/'charts/YOSE-line.csv',delimiter=',',skiprows=1)
    return sh.LineString(np.vstack([rows[:,1:3],rows[0,1:3]]))

def circuit_source():
    geo=json.loads((TRAIL/'routes/YOSE.geojson').read_text())
    f=geo['features'][0] if geo['type']=='FeatureCollection' else geo
    return sh.transform(sh.force_2d(sh.geometry.shape(f['geometry'])),TO['val'].transform,interleaved=False)


def junction(g,key,end=0,roads=None):
    m=roads if roads is not None else survey()
    return g.project(sh.Point(m[key].coords[end]))


def connectors(r):
    divide=junction(r['fork'],'front',-1,roads=r)
    west=junction(r['canyon'],'lodge',roads=r)
    cedar=junction(r['north'],'lodge',-1,r)
    end=junction(r['canyon'],'north',roads=r)
    return {
        'giants':[('generals',0.,None),('front',0.,None),('fork',divide,None),('grove',0.,None)],
        'bypass':[('fork',divide,0.)],
        'ascent':[('climb',0.,None),('grade',0.,None)],
        'descent':[('canyon',None,west),('lodge',0.,None),('north',cedar,0.),('canyon',end,0.)],
        'tioga':[('pass',MEADOW,None)],
    }

@lru_cache(None)
def survey():
    r=fitted()
    for k,steps in connectors(r).items():
        r[k]=trace(r,steps,6.0 if k=='giants' else 6.35 if k=='descent' else 3.2 if k=='ascent' else 0)
    r['classic']=classic()
    return r

def down(s):
    if s<1200:return survey()['descent'].length-s
    return survey()['canyon'].length-s

def choices():
    r=survey()
    return {
      'SEQU':[('Sequoia','giants',*GIANT),('Generals Highway climb','ascent',205.,r['ascent'].length-108.),
              ('Back to the giants','generals',4250.,145.)],
      'KICA':[('Kings Canyon','descent',*map(down,RIVER)),('Into the canyon','canyon',192.,11200.),
              ('North Side Road','north',6900.,148.)],
      'YOSE':[('Cook’s Meadow Loop','classic',0.,r['classic'].length),
              ('Southside to Sentinel Bridge','drives',175.,8432.),
              ('Out of the valley','oak',144.,9470.)],
      'TIOG':[('Tioga Pass','tioga',PASS[0]-MEADOW,PASS[1]-MEADOW),
              ('Along the meadows','pass',3420.,8950.),('Down to the river','pass',19400.,8450.)],
    }

def sectors():
    return {
     'SEQU':[(GIANT[0],'Giant Forest'),(915.,'General Sherman'),(1690.,'The long bend'),
       (2380.,'Through the grove'),(3150.,'Generals Highway'),(3810.,'Round Meadow'),
       (4310.,'Giant Forest Museum'),(5040.,'The rise'),(6180.,'Moro Rock Road'),
       (6760.,'Tunnel Log'),(7310.,'East through the trees'),(8120.,'Crescent Meadow')],
     'KICA':[(down(d),label) for d,label in [
       (RIVER[0],'Road’s End'),(10240.,'Zumwalt Meadow'),(9620.,'Granite Creek'),
       (8640.,'South Fork'),(7670.,'Roaring River'),(6900.,'Under the walls'),
       (5520.,'The river bends'),(4200.,'Moraine'),(2980.,'Cedar Grove'),
       (2530.,'Over the Kings'),(1980.,'Cedar Lane'),(1190.,'North Side Road'),(510.,'Lewis Creek')]],
     'TIOG':[(d-MEADOW,label) for d,label in [
       (PASS[0],'Pothole Dome'),(4810.,'Tuolumne Meadows'),(6630.,'Soda Springs'),
       (7490.,'Across the grass'),(8040.,'Tuolumne River'),(8820.,'Lembert Dome'),
       (9910.,'The long climb'),(11430.,'Dana Fork'),(13400.,'Granite and pine'),
       (15000.,'Mono Pass Trail'),(16170.,'The upper road'),(17330.,'Dana Meadows'),
       (18480.,'Mount Dana'),(19110.,'Tioga Pass')]]}

def timing_axes():
    return {k:v[0][1:] for k,v in choices().items() if k!='YOSE'}
