"""High Sierra • four independent local studies in NAD83 / UTM 11N.
Positive X is east. Game Z increases south, grid north is negative Z.
"""
from pathlib import Path
from functools import lru_cache
import hashlib,json
import numpy as np
import shapely as sh
from pyproj import Transformer

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[2]
DATA=HERE/'data'
TERRAIN=HERE/'terrain'
PLAY={'SEQU':'sequoia','KICA':'kings-canyon','YOSE':'yosemite-valley','TIOG':'tioga-pass'}
AREA=dict(zip(PLAY,['seq','kin','val','tio']))
RACES={k:k for k in PLAY}
PARKS=dict(zip(PLAY,['Sequoia National Park','Kings Canyon National Park',
                    'Yosemite National Park','Yosemite National Park']))
CRS={k:26911 for k in AREA.values()}
ORIGINS={'seq':[342200,4047650,2050],'kin':[353750,4072900,1510],
         'val':[271720,4180600,1220],'tio':[295700,4195700,3000]}
TO={a:Transformer.from_crs(4326,k,always_xy=True) for a,k in CRS.items()}
LL={a:Transformer.from_crs(k,4326,always_xy=True) for a,k in CRS.items()}

def write(path,obj):
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(json.dumps(obj,indent=None if path.suffix=='.geojson' else 2,allow_nan=False,ensure_ascii=False)+'\n')

def read(name):
    return json.loads((HERE/name).read_text())

def digest(file):
    with Path(file).open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()

def xy(area,points):return (np.asarray(points)-ORIGINS[area][:2])*[1,-1]
def utm(area,points):return np.asarray(points)*[1,-1]+ORIGINS[area][:2]

def project(f):
    area='seq'  # all layers share zone 11
    return sh.transform(sh.force_2d(sh.geometry.shape(f['geometry'])),TO[area].transform,interleaved=False)

# Standalone source chains, never a road race from one park to the next.
# A minus sign means reverse the stored segment. Small survey gaps stay in assembly.json.
CHAINS={
 'seq':{
    'generals':[-37570924,-37571054,-37570891,-37570941,-37571051],
    'front':[37570850,37570868,-37571067,37570975,37570974],
    'fork':[37570987],
    'grove':[37570906,37570874,37571062,37571048,37571023],
    'crescentLot':[37570840],
    'moro':[37571115],
    'turn':[37571116],
    'grade':[37570925,37571059],
    'climb':[37570963],
    'museum':[37570940,37570933],
    'museumLoop':[37571045],
    'wolverton':[37570969,-37570865,-37570872,-37570894],
    'shermanParking':[37570907],
    'sherman':[2466409,-2466407,-2466406,-2466405,-2466400],
    'giant':[2466383,2466375,-2466374,-2466379,2466392],
    'returnGiant':[2466395,2466396,2466391,2466390,2466389,2466388],
    'photo':[2466377,2466387],
    'accessible':[2466381,2466382,2466380,2466376],
    'bigTrees':[2466323,-2466309],
    'round':[2466307],
    'congress':[2466371,2466364,2466350,-2466346],
    'summit':[-2466026],
    'wall':[-2466090,-2466085,-2466064],
    'crescent':[2466162,2466133,2466146,-2466163,2466225,-2466226,-2466229,2466230,2466228,2466227],
    'tharp':[2466234]
 },
 'kin':{
    'canyon':[-37570740,-37570593,37570648,37570719,37570711,-37570738,-37570736,37570705,37570662,37570608,37570692,37570686,37570599,37570687,37570649,37570628,37570689,37570729,37570704,37570707,37570658,37570734,37570714],
    'roadsLoop':[37570635],
    'turnaround':[37570671],
    'north':[37570716,37570652,-37570604,-37570665,-37570677,37570682,-37570605,37570607],
    'lodge':[-37570602,-37570637,-37570717,37570630],
    'river':[37570622,37570651,37570656,-37570663,37570629,37570715],
    'sentinel':[37570720,37570643,-37570709,37570626],
    'sentinelLoop':[37570685,37570690,37570591,37570694,-37570590],
    'swale':[37570634,-37570589],
    'moraine':[-37570601,-37570691,-37570684,37570698,37570610,37570620],
    'falls':[2466846,2466845,2466843],
    'bank':[2466876],
    'zumwalt':[-2466893,2466877,-2466881],
    'talus':[2466884,2466888,2466885,2466895],
    'muir':[2466896,2466890],
    'pool':[2466891],
    'stone':[37570647,37570641,37570678,37570609,37570668],
    'swaleLoop':[37570644,37570617,37570660]
 },
 'tio':{
    'pass':[37567457,37567454,37567456,37567420,37567428,37567424,37567418,37567404,37567397,37567395,37567398,37567399,37567400],
    'lake':[-37567394,-37551166,-33677786],
    'eastLake':[37568856],
    'lakeside':[37568855],
    'lodgeRoad':[37567403,37567410,37567411,37567413,37567416,37567406],
    'parking':[37567415],
    'meadows':[-37567427,-37567417,-37567422,-37567425],
    'campRoad':[-37567444,-37567435,37567450,-37567433,37567452],
    'campWest':[-37567447,-37567429,37567439],
    'campLoop':[37567442,-37567453],
    'campEast':[37567440],
    'parsons':[2468892,-2468894,2468900,2468899,2468904,2468906],
    'lodgeWalk':[2468909],'soda':[2468910,2468911],'oldRoad':[2468913],
    'dome':[2468927,2468931,2468940,2468941,2468935],
    'dog':[2468945,2468955],
    'spur':[2468923,2468924,-2468934],
    'trail':[2468890,2468897],
    'gaylor':[2469106],
    'basin':[2468957]
 },
 'val':{
    'drives':[37567731,37567732,37567747,37567741,37567749,37567743,37567775,-37567777,-37567780,-37567779],
    'exit':[37567848,-37567832,-37567844,-37567830,-37567828,-37567763,-37567771,-37567768,-37567765,-37567772],
    'oak':[-37567753,-37567752,-37567748,-37567751,-37567736,-37567735,-37567728,-37567730,-37567716]
 }
}
ZONE={n:src[:3] for src,part in CHAINS.items() for n in part}
if len(ZONE)!=sum(len(lines) for lines in CHAINS.values()):raise ValueError('Repeat path key across parks')
LOCAL={a:[-8192,-8192,8192,8192] for a in AREA.values()}
# The approach corridors extend west of the 16 km play window.
COVER={**LOCAL,'val':[-10240,-8192,8192,8192],'tio':[-10240,-8192,8192,8192]}
OUTER={'seq':[-32768,-32768,32768,32768], 'kin':[-30720,-20480,32768,32768],
       'val':[-32768,-26624,32768,32768], 'tio':[-32768,-32768,26624,32768]}

def line(parts,seq):
    chain=[];gaps=[]
    for key in seq:
        g=parts[abs(key)]
        p=list(g.coords)
        if key<0:p=p[::-1]
        if len(chain):
            gap=np.linalg.norm(np.subtract(chain[-1],p[0]))
            gaps.append(gap)
            if gap<1e-7:p=p[1:]
        chain.extend(p)
    return sh.LineString(chain),gaps

@lru_cache(None)
def routes():
    geo=read('data/features.geojson')
    parts={f['id']:project(f) for f in geo['features']}
    return {k:line(parts,seq)[0] for sub in CHAINS.values() for k,seq in sub.items()}
