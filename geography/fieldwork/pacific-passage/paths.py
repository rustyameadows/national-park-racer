"""Three Washington road studies, a water crossing and an Olympic resurvey.
All source plane geometry is in NAD83 / UTM zone 10N. Runtime +z is south.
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
PLAY={'DIAB':'diablo-lake','DECP':'deception-pass','EBEY':'ebeys-landing','OLYM':'olympic'}
AREA=dict(zip(PLAY,['dia','pas','pra','hoh']))
RACES={k:k for k in PLAY}
PARKS=dict(zip(PLAY,['Ross Lake National Recreation Area','Deception Pass State Park',
                    'Ebey’s Landing National Historical Reserve','Olympic National Park']))
CRS={k:26910 for k in [*AREA.values(),'sea']}
ORIGINS={'dia':[639000,5396500,400],'pas':[527000,5361000,0],'pra':[523000,5339500,0],
         'hoh':[430240,5301520,189],'sea':[518400,5331200,0]}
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
    area='dia'  # all layers share zone 10
    return sh.transform(sh.force_2d(sh.geometry.shape(f['geometry'])),TO[area].transform,interleaved=False)

# Standalone source chains, never a road race from one park to the next.
# A minus sign means reverse the stored segment. Small survey gaps stay in assembly.json.
CHAINS={
 'dia31':{
   'cascade':[37020336,37020337,37020334,37020332,37020325,37020328,37020323,37020324],
 },
 'dia32':{
   'dam':[37020267],'vista':[37020326],'turnout':[37020327],'gorge':[37020322],
   'launch':[37020244,-37020330,37020331],
   'camp':[37020243,37020242,37020240,37020237,-37020235,37020239,37020329],
   'lakeside':[37020236],'upper':[37020241],'middle':[37020238],
   'north':[37020333],'knobLot':[37020248,37020246,37020245],'bay':[37020247],
 },
 'dia37':{
   'knob':[2796327,2796594],'knobView':[2796591],
   'forest':[2801135,2801133,2796623],'pyramid':[2796599],
   'inlet':[2796468],'peninsula':[2801139],'diablo':[2796479],
 },
 'pas31':{
   'strait':[-22271452,-15993591,-6544926,-1191266,-14716241,-13312097,-20862665,
             -14843740,-26944740,-13566884,-19068239,-13439476,-14776731,-5711629,-7182815],
 },
 'pas32':{
   'rosario':[-25603509,29196127,555921],'bowman':[28038202],
   'beach':[10502179,28553296,-26756752,-3355151,22271850,4246284,29000128,20923566],
   'west':[30800447],'northBeach':[4373780,1446208],'northLot':[14333431,7565905],
   'picnic':[32672504],'cranberry':[28296284],
 },
 'pas37':{
   'point':[2862778,2862773,2862779],'light':[2862780],
   'head':[2862775,2862783],'cliffs':[2862776,2862782,2862781],
   'lottie':[2862827,2862784],'pointLoop':[2862785],
   'bowmanPath':[-2879978,-2879971],'cross':[2879948,2879933],
   'goose':[2865117,2865110,2865109,2865108],'summit':[-2865121],
   'discovery':[2865111,2865131,2865132,2865118],'tideline':[2865116],
 },
 'pra32':{
   'landing':[-37019505,-37019439,37019451,37019471,37019488,37019540,37019541,-37019528,-37019521],
   'engle':[-37019437,-37019430,37019398,-37019386,-37019385,-37019380,-37019379,-37019377],
   'cook':[-37019525,-37019527],'cemetery':[-37019526],
   'coupeville':[37019533,37019569],'terry':[37019529],
 },
 'pra37':{
   'bluff':[-2795306,-2795390],'shore':[2879688,2879683,2879678,2879675,2879671,2879670,
                                       2879667,2879666,2879662],
   'casey':[2879655],'bluffSouth':[2795300,2795304,2795303,2879687],
 },
 'pra34':{'ferry':[-37019345,-25943784]},
 'hoh37':{
   'moss':[2795730],'taft':[2795731],'spruce':[2795732],'spruceIn':[2795733,2795734],
   'mini':[2800746,2800745,2795669,2795736],'river':[2795735,2795585],
 },
 'hoh32':{'hohRoad':[37048886,37048891],'hohCamp':[37048888,37048878],'hohLoop':[37048883]},
}
ZONE={n:src[:3] if n!='ferry' else 'sea' for src,part in CHAINS.items() for n in part}
LOCAL={a:[-8192,-8192,8192,8192] for a in AREA.values()}
LOCAL['sea']=[-12288,-12288,12288,12288]
OUTER={'dia':[-32768,-28672,32768,32768],'hoh':[-12288,-12288,32768,32768],
       'pas':[-49152,-24576,32768,65536],'pra':[-45056,-32768,32768,65536],
       'sea':[-40960,-28672,32768,61440]}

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
