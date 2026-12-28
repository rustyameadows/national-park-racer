"""Short interpreted transitions. None is a new inventory line or a real campsite.

Park access is for the game only. Positions are metres east and north in
NAD83 / UTM zone 12. The controls below are read against the named aerial
sheets, the two-metre terrain and (for the slot) Visit Utah's road pin.
"""
import numpy as np
import shapely as sh
from scipy.interpolate import CubicSpline
from paths import ZONE
from heights import follow

CAMP=[480378.5,4197132.7]
ROAD_PIN=[-111.30048,37.864849]
# Anchors are (arm, distance). None leaves a free end.
ARMS={
 # bry-point and existing hand-shaped spans in bryce/landmarks.gd
 'pointLot':('bry',('point',-1),[(397917,4162498),(397906,4162518),(397894,4162530),
             (397884,4162526),(397885,4162515),(397901,4162492),(397910,4162475),(397913,4162462)],('point',3081)),
 'lookout':('bry',('pointLot',60),[(397892,4162536)],('rim',0)),
 'twins':('bry',('navajo',1407),[(397300,4164380),(397301,4164386),(397301,4164393)],None),
 # ctr-creek. The actual trailhead parking lies on the north bank.
 'portal':('ctr',('highway',6307),[(463044,4181092),(463038,4181077),(463039,4181059),
            (463051,4181051),(463057,4181049),(463051,4181031),(463046,4181025)],None),
 'register':('ctr',('portal',-1),[(463043,4181024)],('escalante',0)),
 # ctr-pool and ctr-calf. The access lane is separate from the descent on foot.
 'pullout':('ctr',('highway',17549),[(461542,4190381),(461534,4190354),(461522,4190335),
             (461502,4190319),(461494,4190316)],None),
 'poolPath':('ctr',('pullout',-1),[(461490,4190314)],('pool',0)),
 'cottonwood':('ctr',('calf',-1),[(463577,4183080),(463573,4183079),(463558,4183081),(463543,4183083),(463531,4183085)],('calf',421)),
 # ctr-entry. Aerial shadow masks the slot. Follow the measured draw until
 # it is too narrow for reliable ground returns, then stop at the chamber.
 'turnout':('ctr',('burr',18422),[(473561,4190853),(473555,4190865),
            (473563,4190875),(473578,4190877)],('burr',18475)),
 'singing':('ctr',('turnout',30),[(473541,4190868),(473534,4190874),(473521,4190881),
            (473514,4190894),(473508,4190900),(473505,4190907),(473499,4190913),
            (473492,4190920),(473489,4190926),(473481,4190932),(473476,4190942)],None),
 # ctr-camp. The entire spur, clearing and tent are fiction.
 'camp':('ctr',('wolverine',337),[(480448,4197154),(480424,4197140),(480407,4197131),
         (480396,4197124),(480387,4197115),(480390,4197100),(480401,4197086)],('wolverine',423)),
 'canvas':('ctr',('camp',75),[(480387,4197127),(480384,4197130)],None),
 # ctr-strike and ctr-muley
 'twist':('ctr',('upper',-1),[(495881,4192676),(495868,4192670)],('muley',0))}
TIES={k:tuple(u[0] if u else None for u in (a,b)) for k,(_,a,_,b) in ARMS.items()}
ZONE.update({k:v[0] for k,v in ARMS.items()})

def curve(points):
    p=np.array(points,dtype='d')
    s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
    return CubicSpline(s,p,bc_type='natural')(np.linspace(0,s[-1],max(9,int(s[-1]*2.0))))

def place(planes):
    def at(pair):
        key,d=pair
        g=sh.LineString(planes[key])
        return follow(g,g.length if d==-1 else float(d))
    # Keep only the crossing of the Sunset apron between the two curbs.
    from shapely.ops import substring
    spur=sh.LineString(planes['spur'])
    hits=sh.get_coordinates(spur.intersection(sh.LineString(planes['sunsetLot'])))
    if len(hits)>=2:
        d=spur.project(sh.points(hits))
        planes['spur']=np.asarray(substring(spur,d.min(),d.max()).coords)
    # The 2024 Calf Creek flight resolves both ends of the suspension
    # bridge. The mapped trail touches the channel at two bends upstream.
    # Put the foot line on the southwest bank, keeping the river continuous.
    trail=planes['falls']
    station=np.r_[0,np.cumsum(np.linalg.norm(np.diff(trail,axis=0),axis=1))]
    for d,w,v in [(3506.,56.,(-4.6,-4.5)),(4342.,36.,(-1.8,-4.1))]:
        weight=.5+.5*np.cos(np.minimum(1,abs(station-d)/w)*np.pi)
        trail+=np.asarray(v)*weight[:,None]
    for name,(_,a,mid,b) in ARMS.items():
        result=curve([at(a),*mid]+([at(b)] if b else []))
        assert sh.LineString(result).is_simple,name
        planes[name]=result
