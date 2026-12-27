"""Plan adjustments from 2021/23/25 NAIP and 3DEP at parking returns.

The Grandview and Lipan tips use the older flight and laser surface.
The values are visual estimates in the same NAD83 / 12N frame. These are
controls for a game, not survey monuments. Keep the public approach separate
from the turning lane so routing cannot mistake a return for a through road.
"""
import numpy as np
from scipy.interpolate import CubicSpline
from heights import follow
import shapely as sh

# UTM prefix, axis cut on preliminary fit (m), approach, ring. The points
# go down the driving lane, not through the middle of the parked cars.
LANES={
 'grandview':((410000,3980000),828,
     [(900,3965),(910,3990),(922,4016),(931,4035)],
     [(935,4046),(945,4054),(957,4073),(970,4097),(982,4123),
      (988,4138),(988,4156),(980,4172),(967,4177),(952,4175),
      (939,4167),(936,4153),(943,4138),(953,4124),(952,4111),
      (942,4104),(930,4095),(924,4080),(923,4061)]),
 'lipan':((423000,3980000),543,
     [(205,7824),(201,7852),(195,7880),(187,7902)],
     [(172,7929),(156,7935),(139,7932),(131,7923),(128,7906),
      (128,7884),(134,7873),(148,7868),(159,7874),(163,7886),
      (158,7900),(150,7913),(151,7923),(161,7929)]),
 'moran':((416000,3980000),138,[(725,4772)],
     [(720,4790),(720,4808),(727,4828),(738,4854),(735,4872),
      (717,4880),(704,4870),(695,4850),(690,4823),(693,4807),(708,4797)]),
 'entrance':((453000,3890000),4732,[(621,2360)],
     [(612,2339),(602,2324),(598,2305),(601,2282),(611,2255),
      (622,2238),(633,2233),(641,2238),(640,2247),(628,2264),
      (618,2286),(614,2306),(616,2325)]),
 'visitor':((466000,3927000),28,[(436,3800)],
     [(423,3806),(410,3816),(388,3814),(361,3808),(337,3805),
      (326,3800),(325,3791),(335,3783),(351,3783),(377,3789),(401,3797)]),
 'lava':((452000,3910000),79,[(809,3382)],
     [(825,3374),(846,3371),(869,3373),(895,3384),(916,3400),
      (923,3418),(920,3431),(908,3435),(896,3428),(878,3415),
      (856,3400),(841,3390)]),
}
# Lipan is an out-and-back lane with two small tip turns. Keep the road
# ends on the same side of the island at each fork.
def curve(points,closed=False):
    p=np.array(points,dtype=float)
    if closed:p=np.vstack((p,p[0]))
    s=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
    spline=CubicSpline(s,p,bc_type='periodic' if closed else 'natural')
    return spline(np.linspace(0,s[-1],round(s[-1])+1))

def overlay(planes,joins):
    for name,(base,cut,approach,turn) in LANES.items():
        stem=sh.LineString(planes[name])
        part=follow(stem,np.arange(cut))
        connector=curve(np.vstack([part[-1],np.asarray(approach+[turn[0]])+base]))
        stem=np.vstack([part,connector[1:]])
        ring=curve(np.asarray(turn)+base,True)
        planes[name]=stem
        planes[name+'Turn']=ring
        joins[name+'Turn'].update(stem_m=round(sh.LineString(stem).length,3),
            ring_m=round(sh.LineString(ring).length,3),control_after_m=cut)
    # The Cinder Hills bulb sits just east of the federal feature.
    base=[455000,3914000]
    bulb=curve(np.asarray([(461,338),(465,346),(472,351),(479,347),
                           (479,339),(472,334),(466,333)])+base,True)
    lead=sh.LineString(planes['cinder'])
    part=follow(lead,np.arange(217))
    planes['cinder']=np.vstack([part,curve(np.vstack([part[-1],np.asarray([(428,330),(446,333),(461,338)])+base]))[1:]])
    planes['cinderTurn']=bulb
    # At Desert View the agency lanes walk up the same pavement twice.
    # Preserve both in the study, use a single stem and the lot circulation
    # visible on the eastern sheet in the export.
    p=planes['parking']
    a=follow(sh.LineString(p),np.arange(216))
    base=np.array([425000,3988000])
    p=np.vstack((a,curve(np.vstack([a[-1],base+[(422,803),(447,830),(464,860),(474,874)]]))[1:]))
    planes['parking']=p
    path=sh.LineString(p)
    q=planes['parkingExit'][::-1]
    q=follow(sh.LineString(q),np.arange(200))
    q=np.vstack((q,curve(np.vstack([q[-1],base+[(399,793),(420,807),(443,831),(464,864),(474,874)]]))[1:]))
    planes['parkingExit']=q[::-1].copy()
    joins['parkingExit'][0].update(station=round(path.length,3),endpoint=p[-1].tolist())

def lot(parking):
    """Turn into the eastern aisle and leave along the through-access lane."""
    hook=sh.LineString(parking)
    stem=follow(hook,np.arange(80))
    base=np.array([425000,3988000])
    loop=curve(np.vstack([stem[-1],base+[(345,733),(376,767),(405,791),(439,818),(463,858),
                   (482,880),(517,870),(546,854),(546,835),(519,795),
                   (495,756),(466,710),(435,681),(395,673),(355,687)]]),True)
    return stem,loop
