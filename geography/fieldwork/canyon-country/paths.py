"""Canyon Country. One survey frame, identical to Cedar Mesa on the valley floor."""
from pathlib import Path
import hashlib,json
import numpy as np
import shapely as sh
from pyproj import Transformer

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[2]
DATA=HERE/'data'
TERRAIN=HERE/'terrain'
CEDAR=HERE.parent/'cedar-mesa'
PLAY={'GOOS':'goosenecks','VALL':'valley-of-the-gods','MOKI':'moki-dugway','NABR':'natural-bridges'}
RACES={k:k for k in PLAY}
PARKS={'GOOS':'Goosenecks State Park','VALL':'Bears Ears National Monument',
       'MOKI':'Cedar Mesa · UT 261','NABR':'Natural Bridges National Monument'}
AREA={k:'mes' for k in PLAY}
CRS={'mes':26912}
ORIGINS={'mes':[594000,4126000,1500]}
LOCAL={'mes':[-16384,-40960,16384,16384]}
OUTER={'mes':[-65536,-73728,65536,49152]}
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
    area='mes'
    return sh.transform(sh.force_2d(sh.geometry.shape(f['geometry'])),TO[area].transform,interleaved=False)

# Signed, directed source chains. Keep the county, NPS and UGRC versions
# separate at Bridge View Drive. The two spurs form a Y at the entrance.
CHAINS={
  'mesUtahRoads':{
    'eastRim':[134881,133166,135603],
    'rimWest':[135734],'rimCut':[135755],
    'rim':[-328987,-294332,-294319,-329012,-329045,-294374,-294291,-294344,-294317,-294289,
             -295834,-294282,-294274,-294307,-294298,-294366,-294260,-294301],
  },
  'topUtahRoads':{
    'high':[328193,328219,294394,294404,293924,293681,328236,293762,293770,293777,
             293933,293936,293723,294019,293947,294360,293670,294357,293733,293916,
             294352,293955,328263,293940,294002,294034,294047,294053,333156,294062,
             294055,295864,293742,293790,294011,294014,293665,293888,293891,293899,
             293784,333153,293902,293871,293877,293834,293908,293799,293802,293813,
             293839,293848,293857,293860,293818,293827,294068,293754,293693,294076,
             293707,294097,294109,293715,328278,293675,294153,294181,293975,293782,
             293585,293653,293635,293556],
    'bear':[-293568,-293622,-293626,-293611,-328917,-328896],
  },
  'nobUtahRoads':{
    'gate':[293537,293546,318284,318283,325570],
    'bridgeCheck':[140570],'gateCheck':[140571],
  },
  'nob31':{
    'visitor':[36961250,36961244,36961236,36961238],
    'driveIn':[36961252],'driveOut':[36961237],
  },
  'nob32':{
    'drive':[36961253],'link':[36961251],
    'lot':[36961243,36961241,36961240,-36961239],
    'lotEast':[36961242],'camp':[36961249],'circle':[36961248],
  },
  'nob37':{
    'sipapu':[2688961],
    'upper':[2688955,2688965],
    'kachina':[2688843],
    'owachomo':[2688793,2688791],
    'under':[2688792],
    'mesa':[2688942,2688853],
    'south':[2688854],
    'nature':[2688885,2688884],
  },
  'meswater':{
    'sanjuan':[10441678,3952107,16728957,17627701,28410350,25487648,20096779,12910740,16728956,20321411,
             6412093,19870682,5294308,5964742,2834574,17402211,3728018,24813568,24813569,3281668,
             12461630,24138434,15157089,21218625,2165401,18525121,19422572,13584420,14482885,3728077,
             5294485,3728161,22566426,3504706,4847071,5071506,14931693,5517882,19870812,15830699,
             23914195,18525206,3058855,12461622,18301023,26611690],
  },
}
CHECKS={'bridgeCheck','gateCheck','sanjuan'}
NAMES={'mesAreas':[9154772,12356,37570],'mesgnis':[4758,14673,43836,59522,65292,65432,76016,90535,95832,106344,
                  121040,128395,151498,158965,167595,175168,187354,212643,242437],
       'topgnis':[46827,123750,211212,234363],
       'nobgnis':[52933,86595,117114,239040,205025,229631,198209,218227]}
LINES={k:ids for part in CHAINS.values() for k,ids in part.items()}
BELT=['muley','mesaTop','dug','base','valley','return','south261','east','mexican']
ZONE={k:'mes' for k in [*LINES,*BELT,'ascent','neck','point','ledge','riverbend'] if k not in CHECKS}
ZONE.update(ascent='mes',neck='mes')

def line(features,ids):
    parts=[np.asarray(features[abs(i)].coords)[::1 if i>0 else -1,:2] for i in ids]
    gaps=[float(np.linalg.norm(a[-1]-b[0])) for a,b in zip(parts,parts[1:])]
    return sh.LineString(np.vstack([parts[0]]+[p[1:] if np.array_equal(p[0],q[-1]) else p for p,q in zip(parts[1:],parts)])),gaps

def features():return {f['id']:project(f) for f in read('data/features.geojson')['features']}


def cedar(key):
    """Read the original Cedar Mesa survey directly, including the 2026 approved edits."""
    from importlib.util import spec_from_file_location,module_from_spec
    spec=spec_from_file_location('cedar_roads',ROOT/'web/gpu/parks/cedar/alignment.py')
    module=module_from_spec(spec)
    spec.loader.exec_module(module)
    assert tuple(ORIGINS['mes'])==module.FRAME
    if key=='design':
        return {k:sh.LineString(utm('mes',p)) for k,(_,_,p) in zip(BELT,module.roads(),strict=False)}
    parts=module.SOURCE
    def take(name,first=None,until=None,back=False):
        seq=parts[name]
        start=0 if first is None else [v[0] for v in seq].index(first)
        end=len(seq) if until is None else [v[0] for v in seq].index(until)
        rows=seq[start:end]
        assert rows and all(a[-1][-1]==b[-1][0] for a,b in zip(rows,rows[1:]))
        ids=[v[0] for v in rows]
        points=utm('mes',[p for row in rows for p in row[-1][:-1]]+[rows[-1][-1][-1]])
        if back:points=points[::-1];ids=[-v for v in ids[::-1]]
        return ids if key=='ids' else sh.LineString(points)
    return {'muley':take('MULEY POINT RD',back=True),'mesaTop':take('HWY 261',294382,328193,True),
            'dug':take('HWY 261',358637,294382,True),'base':take('HWY 261',358635,358637,True),
            'valley':take('VALLEY OF THE GODS RD'),'return':take('HWY 163',332481,332517,True),
            'south261':take('HWY 261',327618,358635),'east':take('HWY 163',332517,back=True),
            'mexican':take('HWY 163',until=332481,back=True)}

def routes():
    data=features()
    return {**cedar('raw'),**{k:line(data,ids)[0] for k,ids in LINES.items() if k not in CHECKS}}

def channel():
    return line(features(),LINES['sanjuan'])[0]
