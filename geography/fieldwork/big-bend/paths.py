"""Big Bend • NAD83 / UTM 13N. Positive numbers follow the inventory's digitization."""
from pathlib import Path
import hashlib
import json
from pyproj import Transformer
import numpy as np
import shapely as sh

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
DATA = HERE / 'data'
TO = Transformer.from_crs(4326, 26913, always_xy=True)
LL = Transformer.from_crs(26913, 4326, always_xy=True)
PLAY = {'BOQU':'boquillas-canyon', 'CHIS':'chisos-basin', 'ROSS':'ross-maxwell', 'ELEN':'santa-elena-canyon'}
ORIGIN = [668000, 3236000, 800]

# The NPS inventory IDs for roads share a prefix. Keep the full IDs in the archive.
def roads(*parts):
    return [(1 if i>0 else -1)*(36278000+abs(i)) for i in parts]

# Through routes are assembled eastbound or westbound to share real T junctions.
# A terminal loop is its own path, never a chord between approach and return.
LINES = {
    'boquillas':roads(93,91,92,97,99),
    'boquillasEnd':roads(98), 'boquillasView':roads(-96),
    'villageView':roads(95), 'villageTurn':roads(94),
    'rgv':roads(131,129,127,125), 'daniels':roads(124,128),
    'camp':roads(122,136,-133,132,110,105,100), 'campEnd':roads(102,103),
    'rimTurn':roads(85),
    'village':roads(46,53,213,212,144,143,84,87)+[36288947,36288946]+roads(86),
    'west':roads(-38,-39,-42,-217,-256),
    'chisos':roads(241,239,243,244),
    'lowerBasin':roads(240,225),
    'ross':roads(-255,-253,-251,-250,-246,-265),
    'sotol':roads(249), 'sotolTurn':roads(248),
    'burro':roads(-252),
    'mule':roads(247), 'muleTurn':roads(245), 'castolon':roads(257),
    'santa':roads(-259,-264,-270,-273,-275,-276),
    'santaEnd':roads(271), 'santaView':roads(274), 'santaTurn':roads(272),
    'cottonwood':roads(263), 'cottonEnd':roads(261,-262),
    'landing':roads(268), 'landingEnd':roads(269,267),
    'old':roads(277,-281,-283,-285,-287,-288,289,290,292),
    'oak':roads(254), 'dugout':roads(74), 'hot':roads(-83),
    'canyonWalk':[-2802308], 'window':[2802392], 'lostMine':[2802321],
    'tuff':[2802294], 'mesas':[2802322], 'muleWalk':[-2802406],
    'nature':[2802316], 'riverSpur':[2802312], 'farm':[2802289],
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
    return sh.transform(sh.geometry.shape(feature['geometry']),TO.transform,interleaved=False)

def line(features,ids):
    parts=[np.asarray(features[abs(i)].coords)[::1 if i>0 else -1,:2] for i in ids]
    gaps=[float(np.linalg.norm(a[-1]-b[0])) for a,b in zip(parts,parts[1:])]
    return sh.LineString(np.vstack([parts[0]]+[p[1:] if np.array_equal(p[0],q[-1]) else p for p,q in zip(parts[1:],parts)])),gaps
