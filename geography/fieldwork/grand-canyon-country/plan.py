"""Alternatives, gates and independently parked looks. Public approaches only.

The race at SUCR remains the shipped tour circuit. All other entries refer
to the fitted ground plan in metres. The final approach joins the actual
Desert View and Grandview lanes. The small corner easement is game design.
"""
import json
from functools import lru_cache
import numpy as np
import shapely as sh
from shapely.ops import substring
from scipy.ndimage import gaussian_filter1d
from paths import ROOT, ZONE, AREA, PLAY, LINES, read, project, routes
from alignment import fitted
from heights import follow, sample

# A virtual road used only by the timer. Both sides of the junction are
# driven on the physical arms in Explore.
ALTERNATES={'toLipan':('lipan',25640.,31674.605),'toMoran':('moran',16820.,23503.995)}
RIM_START=7220.
RIM_FORK=14023.004
FINAL=100.
FINAL_ARMS=[('drive',RIM_START-90,RIM_FORK),('grandview',0,None),('grandviewTurn',0,FINAL+92)]
TRAIL=ROOT/'geography/tour'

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
        # At the fork a 10 m Gaussian shoulder would cross the inside dirt.
        ends=np.cumsum([len(seg) for seg in segments])[:-1]
        for j,c in enumerate(ends):
            sigma=soft if j==0 else 2.35
            w=np.clip(1.5-np.abs(np.arange(len(p))-c)/(sigma*8),0,1)
            p+=w[:,None]*(gaussian_filter1d(p,sigma*2,axis=0)-p)
    return sh.LineString(p)

def classic():
    rows=np.loadtxt(TRAIL/'charts/SUCR-line.csv',delimiter=',',skiprows=1)
    return sh.LineString(np.vstack([rows[:,1:3],rows[0,1:3]]))

def circuit_source():
    geo=json.loads((TRAIL/'routes/SUCR.geojson').read_text())
    f=geo['features'][0] if geo['type']=='FeatureCollection' else geo
    return project(f)

@lru_cache(None)
def survey():
    r=fitted()
    r['approach']=trace(r,FINAL_ARMS,6.3)
    for key,(branch,start,fork) in ALTERNATES.items():
        r[key]=trace(r,[('drive',start,fork),(branch,0,None)],5.8)
    r['classic']=classic()
    return r

def junction(road,key):
    return road.project(sh.Point(survey()[key].coords[0]))

def endpoint():
    return survey()['approach'].length-92

def choices():
    return {
      'WACA':[('Pines to the rim','entrance',130.,4585.),('The climb back','entrance',4580.,220.),
              ('Lower bends','entrance',3020.,4620.)],
      'BONI':[('Lava Flow Trail','classic',0.,survey()['classic'].length),
              ('Cinder Hills ascent','loop',3190.,8680.),('Through the cones','loop',9000.,14100.)],
      'WUPA':[('Doney climb','loop',32130.,40830.),('Painted Desert descent','loop',23590.,31480.),
              ('Northern grasslands','loop',45200.,49100.)],
      'GRCA':[('Grandview Point','approach',90.,endpoint()),('East through the forest','drive',15100.,23100.),
              ('Lipan spur','toLipan',90.,survey()['toLipan'].length-76.),
              ('Moran approach','toMoran',90.,survey()['toMoran'].length-61.)]
    }

def sectors():
    fork=junction(survey()['approach'],'grandview')
    return {
      'WACA':[(130,'South gate'),(529,'Pine bend'),(1430,'Long sweep'),(2300,'The clearing'),
              (3230,'Juniper shade'),(4010,'Last dip'),(4340,'West turn')],
      'WUPA':[(32130,'Painted horizon'),(32920,'Red ground'),(33782,'Visitor turn'),
              (35135,'Open grass'),(36820,'Long grade'),(38240,'The shelf'),(39315,'Doney climb')],
      'GRCA':[(90.,'Ponderosa'),(1190.,'Pine shade'),(2640.,'The ridge'),(3840.,'High country'),
              (5230.,'South sweep'),(fork-92,'Grandview turn'),(fork+575,'Last trees')]
    }

# The multipoint index matters. A GNIS point is a named target, not a
# camera and not necessarily the highest point or the parking area.
TARGETS={
 'Elden Mountain':(190919,0),'Turkey Hills':(48604,0),'Anderson Mesa':(60339,0),
 'Sunset Crater':(181405,0),'Bonito Lava Flow':(129222,0),'O’Leary Peak':(213463,0),
 'San Francisco Mountain':(99320,0),'Lenox Crater':(68555,0),'Doney Mountain':(220275,0),
 'Woodhouse Mesa':(170974,0),'Strawberry Crater':(7532,0),'Middle Mesa':(37974,0),
 'Vishnu Temple':(150929,0),'Wotans Throne':(98818,0),'Horseshoe Mesa':(30261,0),
 'Cape Royal':(170141,0),'Lipan Point':(220797,0),'Moran Point':(220621,0),
 'Coronado Butte':(152736,0),'Desert View Point':(86913,0),'O’Neill Butte':(239355,0)
}
# Local terrain targets from a measured shelf. An exact cultural location
# is never a target. Numbers describe topography only.
TERRAIN_LOOKS={'Island ridge':[453611,3891802],'East wall':[454039,3891720],
               'West break':[453251,3892177],'Open horizon':[482520,3946200]}
VIEWS={
 'WACA':[('North forest','entrance',465,'Elden Mountain'),('High shoulder','entrance',2020,'Anderson Mesa'),
         ('Last turn','entrance',4550,'West break'),('Parking end','entranceTurn',113,'Island ridge'),
         ('Patio side','rimWalk',7,'Island ridge'),('Second overlook','rimWalk',414,'East wall')],
 'BONI':[('Bonito Meadow','loop',2460,'Sunset Crater'),('The dark flow','loop',4870,'Bonito Lava Flow'),
         ('Lava entrance','lava',104,'Sunset Crater'),('Flow edge','bonito',140,'O’Leary Peak'),
         ('Cinder Hills road','loop',8790,'Sunset Crater'),('Cinder Hills','cinderTurn',16,'Sunset Crater'),
         ('Looking back','loop',12700,'Lenox Crater')],
 'WUPA':[('Desert descent','loop',27900,'Open horizon'),('Stage start','loop',32130,'Woodhouse Mesa'),
         ('Public turn','visitor',40,'Open horizon'),('Grassland','loop',36130,'Doney Mountain'),
         ('Below the rise','loop',37830,'Doney Mountain'),('High return','loop',40510,'San Francisco Mountain'),
         ('West horizon','loop',46750,'Strawberry Crater')],
 'GRCA':[('Forest road','drive',11200,'Vishnu Temple'),('The fork','grandview',70,'Vishnu Temple'),
         ('Last pines','grandview',800,'Vishnu Temple'),('First bend','grandviewTurn',18,'Vishnu Temple'),
         ('Finish','grandviewTurn',FINAL,'Vishnu Temple'),('Northern edge','grandviewTurn',137,'Wotans Throne'),
         ('The lower bench','grandviewTurn',137,'Horseshoe Mesa'),
         ('West alternative','moranTurn',109,'Cape Royal'),('East alternative','lipanTurn',77,'Vishnu Temple'),
         ('Tower road','drive',34130,'Desert View Point')]
}
