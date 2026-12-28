"""California Dreamin’ • metre frames on NAD83. x east, z south, y up.
The source geometry remains in its own UTM zone until travel is shown on the state map.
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
PLAY={'BALD':'redwood','MEND':'mendocino-headlands','PSUR':'point-sur','LEOC':'leo-carrillo'}
RACES={k:('REDW' if k=='BALD' else k) for k in PLAY}
PARKS={'BALD':'Redwood National and State Parks','MEND':'Mendocino Headlands State Park',
       'PSUR':'Point Sur State Historic Park','LEOC':'Leo Carrillo State Park'}
AREA=dict(zip(PLAY,('red','men','sur','leo')))
CRS={a:(26911 if a=='leo' else 26910) for a in AREA.values()}
TO={a:Transformer.from_crs(4326,k,always_xy=True) for a,k in CRS.items()}
LL={a:Transformer.from_crs(k,4326,always_xy=True) for a,k in CRS.items()}
ORIGINS={'red':[415000,4572000,0],'men':[431000,4351000,0],
         'sur':[599000,4023000,0],'leo':[322000,3771000,0]}
LOCAL={'red':[-8192,-8192,8192,8192],'men':[-6144,-6144,6144,6144],
       'sur':[-8192,-10240,8192,10240],'leo':[-8192,-8192,8192,8192]}
OUTER={a:[-24576,-24576,32768,24576] for a in AREA.values()}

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

# Order and sign preserve travel, including the return into the village.
HEESER=[-33377069,-33395427]
LAKE=[33446567,33397569,33378307,33377861,33369633,33380049,33445490,33375764]
LANSING=[33393291,33389190,33391609,33366220,33366024,33451286,33467590]
VILLAGE=[33440153,33460698,33398462,33441119,33377625,33401915,33367728,33392047,33383873,33437535,33421521]
COAST=[-i for i in (31816557,24623510,21932324,22188877,25136673,24239677,27314180,29884913,
                     23213770,9653302,37571842,37571843,31428635,37571486,37571485,30141868,
                     27314107,12721819,11824420,12846539,18343813,17317554,32591702,3528886)]
MULHOLLAND=[-i for i in (34796921,34759034,34632890,34691416,34605175,34610992,34768759,34662474,
                         34651493,34901738,34653860,34786991,34647063,34602161,34721547)]
PCH=[-23215403,-4038064,-3019333,34778245,34887827,34850595,34786274,34661967,
     34864609,34775611,34811145,34638487,34817520,34792073,34625246,34834106,34801015]
NORTH_BEACH=[-34690172,-34635571,-34605723,-34763817,-34671235,-34615268,34786274,-34722621,-34763776]
# NTD splits the lower road twice at the highway. Its 8 m common
# piece is an inventory artefact. See alignment.py for the crossing repair.
LINES={
 'red':{'bald':[37547665,37547664,33416285,33477398,33477396],
        'creek':[33477401], 'parking':[33477400,33477399], 'approach':[2470178],
        'grove':[2470183,2470185], 'berry':[-2470188,-2470193],
        'lower':[2470175,2470162,2470161,2470160,2470142,2470140]},
 'men':{'heeser':HEESER+LAKE+LANSING,'village':VILLAGE,'spur':[-33391613],
        'ukiah':[33437247,33449289,33454727,33402370,33452104,33373114],
        'albion':[33420423,33417430,33471297],'kasten':[33400744,33432858,33428172,33456947],
        'william':[33412113,33467438],'ford':[33417746,33445038],
        'calpella':[33408796,33444018,33459072],'bigRiver':[33410393],
        'bluffs':[2408273,2408293,2408351,2408349,2408368],
        'arch':[-2408263,-2408264,-2408268,-2408271,-2408249,-2408254],
        'window':[2408234,2408237,2408238,2408228,2408223,2408225,2408233],
        'main':[-2408247,-2408256,-2408272],
        'river':[2408245,2408244]},
 'sur':{'one':COAST,
        'station':[-2382391,2382375,2382380,2382383,2382384],
        'switch':[2382382],'keepers':[2382379],'link':[2382381],
        'causeway':[-2382401]},
 'leo':{'snake':MULHOLLAND,'pch':PCH,'beach':NORTH_BEACH,
        'camp':[-34792265,34662587,34665240,-34724782,-34617546,34831692],
        'return':[34841546,34712749],
        'tent':[34779960,34712577], 'trail':[2463412,2463413], 'willow':[2463451,2463486,2463505],
        'ridge':[-2463514,-2463589,-2463641,-2463627,2463630,2463635],
        'north':[2463480], 'sequit':[2463378], 'point':[2463381], 'south':[2463400]}
}
DIGITIZED={'groveLot':'red','castle':'sur','hurricane':'sur','sand':'sur',
           **dict.fromkeys(['daylot','tide','shore','low','dune','southEnd','access'],'leo')}
ZONE={**{k:a for a,g in LINES.items() for k in g},**DIGITIZED}
NAMES={'redgnis':[75809,208186],
       'mengnis':[26361,18389,170616],
       'surgnis':[120102,180491,99634,99568,68465,68842,195183,89086,212513,7962,151321],
       'leognis':[205843,47498,127540,17203,38798,54479,119204,180016,17896,24807]}
def line(features,ids):
    parts=[np.asarray(features[abs(i)].coords)[::1 if i>0 else -1,:2] for i in ids]
    gaps=[float(np.linalg.norm(a[-1]-b[0])) for a,b in zip(parts,parts[1:])]
    return sh.LineString(np.vstack([parts[0]]+[p[1:] if np.array_equal(p[0],q[-1]) else p for p,q in zip(parts[1:],parts)])),gaps

def features():return {f['id']:project(f) for f in read('data/features.geojson')['features']}

def routes():
    data=features()
    return {k:line(data,v)[0] for by in LINES.values() for k,v in by.items()}
