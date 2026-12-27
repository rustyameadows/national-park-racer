"""Grand Canyon Country. Fixed survey frames, NAD83 / UTM 12N, local +z south."""
from pathlib import Path
import hashlib
import json

import numpy as np
from pyproj import Transformer
import shapely as sh

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
DATA = HERE / 'data'
TERRAIN = HERE / 'terrain'
TO = Transformer.from_crs(4326,26912,always_xy=True)
LL = Transformer.from_crs(26912,4326,always_xy=True)
PLAY = {'WACA':'walnut-canyon','BONI':'sunset-crater','WUPA':'wupatki','GRCA':'grand-canyon-south-rim'}
RACES = {k:('SUCR' if k=='BONI' else k) for k in PLAY}
PARKS = {'WACA':'Walnut Canyon National Monument','BONI':'Sunset Crater Volcano National Monument',
         'WUPA':'Wupatki National Monument','GRCA':'Grand Canyon National Park'}
AREA = {'WACA':'walnut','BONI':'loop','WUPA':'loop','GRCA':'rim'}
# Region, local grid (16 m), horizon grid (32 m), x/z limits refer to posts.
ORIGINS = {'walnut':[454000,3894000,2100],'loop':[458000,3926000,2100],'rim':[413000,3987000,2100]}
LOCAL = {'walnut':[-8192,-8192,8192,8192],'loop':[-16384,-16384,16384,16384],
         'rim':[-20480,-28672,20480,12288]}
OUTER = {'walnut':[-40960,-40960,32768,16384],'loop':[-45056,-40960,40960,32768],
         'rim':[-53248,-49152,53248,36864]}

# Sign follows travel. The 8-digit TNM IDs preserve agency handoffs.
WALNUT = [33119434,33121136,33113810,33114330,33098178,33125337,33127191,37523215]
SOUTH = [33126301,33119729,33098767,33099747,33090702,33127062,33126534,37522977,
         -37522979,-37522981,-37522986,-37522985,-37522983]
FOREST = [33106155,33106326,33125951,33125451,33100621,33129150,33096191,33104724,
          33100076,33120685,33125202,33117105,-33082725,-33082726,-24098529,33082723,
          -33082724,-29487466,-5173080,-37519985]
NORTH = [-37522963,-37522965,-37522966,-37522973,37522962,33130084,33125892,33129004,
         33130156,33110953,37522955,37522960,37522953]
DRIVE = [37522233,37522237,37522240,37522238,37522243,37522241,37522251,37522253,
         37522246,37522248,37522249,37522254,37522259,37522289]
LINES = {
    'walnut':{'entrance':WALNUT,'rimWalk':[-2453750,-2453749,-2453746],'upperWalk':[-2453757,-2453753,-2453751]},
    'loop':{'loop':SOUTH+FOREST+NORTH,'lava':[37522980],'cinder':[-37522984],'cinderTurn':[37522982],
            'visitor':[37522968,37522969,37522967],'bonito':[2454115,2454113]},
    'rim':{'drive':DRIVE,'duck':[37522239],'grandview':[37522242],'moran':[37522252],
           'lipan':[37522250],'navajo':[37522247],'parking':[37522286,37522290,37522294],
           'parkingExit':[37522295]}
}
ZONE = {k:a for a,v in LINES.items() for k in v}
NAMES = {
    'walnut':[29757,48604,60339,190919,190937],
    'vGe5':[61048,68555,7532,83654,99320,129222,181405,213463,220275,170974,37974,108974,7659,129970],
    'rGe5':[30261,47865,47946,47948,61052,67333,91393,91554,115369,148533,152736,170082,200540,
            220621,220797,221166,239355,86913,190201],
    'north':[7048,7196,17546,23649,37239,37497,54317,68212,98818,119572,139886,150929,160080,
             170141,189130,190413,200795,241381],
    'river':[81011,180788]
}

def write(path,obj):
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(json.dumps(obj,indent=2,allow_nan=False,ensure_ascii=False)+'\n')

def read(name):
    return json.loads((HERE/name).read_text())

def digest(file):
    with Path(file).open('rb') as stream:
        return hashlib.file_digest(stream,'sha256').hexdigest()

def project(feature):
    return sh.transform(sh.force_2d(sh.geometry.shape(feature['geometry'])),TO.transform,interleaved=False)

def line(features,ids):
    parts=[np.asarray(features[abs(i)].coords)[::1 if i>0 else -1,:2] for i in ids]
    gaps=[float(np.linalg.norm(a[-1]-b[0])) for a,b in zip(parts,parts[1:])]
    return sh.LineString(np.vstack([parts[0]]+[p[1:] if np.array_equal(p[0],q[-1]) else p for p,q in zip(parts[1:],parts)])),gaps

def xy(area,points):
    return (np.asarray(points)-ORIGINS[area][:2])*[1,-1]

def utm(area,points):
    return np.asarray(points)*[1,-1]+ORIGINS[area][:2]

def features():
    return {f['id']:project(f) for f in read('data/features.geojson')['features']}

def routes():
    data=features()
    return {k:line(data,v)[0] for by in LINES.values() for k,v in by.items()}
