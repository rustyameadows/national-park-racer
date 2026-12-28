"""The Grand Staircase. Two NAD83 / UTM 12N survey frames, metres, north up.

Sunset Point keeps the Bryce chart origin. The last three stops share the
same field. Coordinates can pass through Boulder and the Fold unchanged.
"""
from pathlib import Path
import hashlib,json
import numpy as np
import shapely as sh
from pyproj import Transformer

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[2]
DATA=HERE/'data'
TERRAIN=HERE/'terrain'
PLAY={'AMPH':'bryce-canyon','HOGB':'hogback','LCYN':'long-canyon','BURR':'burr-trail-switchbacks'}
RACES={k:('BRCA' if k=='AMPH' else k) for k in PLAY}
PARKS={'AMPH':'Bryce Canyon National Park','HOGB':'Grand Staircase–Escalante National Monument',
       'LCYN':'Grand Staircase–Escalante National Monument','BURR':'Capitol Reef National Park'}
AREA=dict(zip(PLAY,('bry','ctr','ctr','ctr')))
CRS={'bry':26912,'ctr':26912}
ORIGINS={'bry':[397100,4164500,2300],'ctr':[480000,4192000,1850]}
LOCAL={'bry':[-8192,-8192,8192,8192],'ctr':[-28672,-16384,28672,16384]}
OUTER={'bry':[-32768,-32768,32768,32768],'ctr':[-65536,-49152,65536,49152]}
TO={a:Transformer.from_crs(4326,k,always_xy=True) for a,k in CRS.items()}
LL={a:Transformer.from_crs(k,4326,always_xy=True) for a,k in CRS.items()}

def write(path,obj):
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(json.dumps(obj,indent=2,allow_nan=False,ensure_ascii=False)+'\n')

def read(name):
    return json.loads((HERE/name).read_text())

def digest(file):
    with Path(file).open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()

def xy(area,points):return (np.asarray(points)-ORIGINS[area][:2])*[1,-1]
def utm(area,points):return np.asarray(points)*[1,-1]+ORIGINS[area][:2]

def project(f):
    area=f['properties']['source'][:3]
    return sh.transform(sh.force_2d(sh.geometry.shape(f['geometry'])),TO[area].transform,interleaved=False)

LINES={
    'bry':{
        'park':[36961665,36961663,36961658,36961655,36961649,36961683,36961681,
                 36961631,36961621,36961606,36961594,36961584,36961575],
        'point':[36961569,36961566,36961563,36961564],
        'inspire':[36961567],
        'inspireLot':[36961565],
        'sunset':[36961585],
        'sunsetLot':[36961583],
        'fairy':[36961664],
        'fairyLot':[36961662],
        'lodge':[36961632,36961625,36961622,36961615,36961614,36961612,36961611,
                 36961609,36961607,36961602,36961598,36961595],
        'morning':[-36961623,-36961626,-36961627,-36961628],
        'rise':[2689119,2689121,-2689123],
        'trail':[2689051],
        'navajo':[2689035,2689062],
        'rim':[2688860,2688970,2689041,2689042,2689046,2689068,2689079,
                 2689113,2689115],
        'queens':[2689116,2689107,2689101],
        'peek':[2688880,2688881,2688963,2688988,2688989],
        'link':[-2688994,-2688992],
        'under':[2688857,2688882],
        'window':[2689058],
        'spur':[2689073],
        'bluff':[2688969],
    },
    'ctr':{
        'highway':[-2706992,-23413003,-15727197,-8192242,-5001107,-17609897,-26819626,
                 -16439865,-4053978,13501967,36958009,36958008,-25922912,-2,
                 -12406658,-14449588,-26360913],
        'burr':[-30084620,-12662333,-28027200,-24054174,-12917719,-29184982,-19056683,
                 -23028890,-32660971,-19184606,31242298,416906,-14577444,-26873069,
                 -9596461,-25336304,-4873082,-29441982,-7299170,-10873697,-14194071,
                 -23412927,-26616904,-32531906,-17645669,-25464120,-8064856,-25976743,
                 -1052702,-16365482,-5640002,-162304,-2325108,-10873786,-31756992,
                 -13301125,-30985146,-17517280,-27513493,-6150807,-36961857,-36961855],
        'fold':[-36961850,-36961845,-36961847,36961846],
        'post':[36961844,36961843],
        'postLot':[36961842],
        'calf':[27641981],
        'notom':[-36961848,-36961852],
        'upper':[36961851],
        'strike':[-2690178],
        'surprise':[-2689994],
        'hq':[-2689983],
        'muley':[-2690493],
        'wolverine':[-3979913],
        'falls':[6980],
        'pool':[7190],
        'escalante':[-6123],
    },
}
NAMES={
    'brygnis':[6738,22334,25494,29698,34573,34974,36447,37166,37326,51245,65173,86483,
               95779,95794,95856,107098,107855,107877,112408,113620,118048,138624,144338,144535,
               144893,145763,151485,152183,157021,157023,169025,169036,169080,174231,187566,199432,
               199461,199482,205128,218023,218381,219145,220517,234784,241942],
    'ctrgnis':[32808,52534,56599,65543,66227,76464,82271,90749,95861,97661,117230,117621,
               128501,137876,157432,152586,187444,187717,206129,218348,235886,242563],
    'ctrpeaks':[28766,96231,96232,105911,157391,181328,205179,217975,233048],
    'brypeaks':[21508,117111,150538],
}
ZONE={k:z for z,by in LINES.items() for k in by}
def line(features,ids):
    parts=[np.asarray(features[abs(i)].coords)[::1 if i>0 else -1,:2] for i in ids]
    gaps=[float(np.linalg.norm(a[-1]-b[0])) for a,b in zip(parts,parts[1:])]
    return sh.LineString(np.vstack([parts[0]]+[p[1:] if np.array_equal(p[0],q[-1]) else p for p,q in zip(parts[1:],parts)])),gaps

def features():return {f['id']:project(f) for f in read('data/features.geojson')['features']}

# Independent state line. In the canyon the federal trace cuts through solid rock.
WOLVERINE=117895
CHECK=[383934,371678,320123,320140,276956,319543,277032,320163,117898,119055,147550,147571,147577]

def highway_check(data):
    state,gaps=line(data,CHECK)
    assert max(gaps)<.01
    road=line(data,LINES['ctr']['burr'])[0]
    ends=list(map(sh.Point,[state.coords[0],state.coords[-1]]))
    assert max(road.distance(p) for p in ends)<.04
    return road,state,[road.project(p) for p in ends]

# Keep the full source, clip long side trips to the local approach.
WINDOW={'notom':(0,7700),'wolverine':(0,3400)}
def routes():
    from shapely.ops import substring
    data=features()
    roads={k:line(data,v)[0] for by in LINES.values() for k,v in by.items()}
    roads['wolverine']=data[WOLVERINE]
    for key,limits in WINDOW.items():roads[key]=substring(roads[key],*limits)
    original,state,(a,b)=highway_check(data)
    # Preserve both complete traces and trim the overlap at common junctions.
    head=substring(original,0,a)
    tail=substring(original,b,original.length)
    roads['burr']=sh.LineString([*head.coords[:-1],*state.coords,*tail.coords[1:]])
    assert roads['burr'].is_simple
    return roads
