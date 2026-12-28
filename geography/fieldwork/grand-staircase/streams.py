"""NHD lines independent of trail and road coordinates. Track downhill along stream order.

The two falls are relief breaks, not heights interpolated between trailheads.
See water.py for the interpretation of the slot and the plunge pools.
"""
import argparse,json
from pathlib import Path
import numpy as np
import shapely as sh
from paths import DATA,write,read,line,project
from inventory import record

REACHES={
 'escalante':[10333499,22681497,15947582,22233846,20661396,5856754,20885418],
 'calf':[24930303,11455124,25154353,5186640,21558852,23131174,14598395,17518461,
         25828523,24479412,13476215,27400381,28526419,11904276],
 'deer':[19090676,3620313,12353046],
 'boulder':[22233797,24479206,23579853],
 # These three are washes. Keep their line as evidence and leave them dry.
 'fold':[19485337],'long':[8539119],'bench':[5856757]}

def reaches():
    by={f['id']:project(f) for f in read('data/flowlines.geojson')['features']}
    out={}
    for k,ids in REACHES.items():
        g,gaps=line(by,ids)
        assert max(gaps or [0])<.02,(k,gaps)
        out[k]=g
    return out

def collect(cache):
    ids={i for seq in REACHES.values() for i in seq}
    src=record(cache,'water6.json','USGS National Hydrography Dataset • NHDFlowline')
    rows=[]
    for f in json.loads((cache/src['file']).read_text())['features']:
        if f['id'] not in ids:continue
        f['properties'].update(source='ctrwater')
        rows.append(f)
    assert len(rows)==len(ids)
    write(DATA/'flowlines.geojson',dict(type='FeatureCollection',features=sorted(rows,key=lambda f:f['id'])))
    for k,g in reaches().items():print(k,g.is_simple,round(g.length),np.rint(g.bounds))
    write(DATA/'hydrology.json',dict(source=src,crs='EPSG:4326',chains=REACHES,
          public='https://www.usgs.gov/national-hydrography/national-hydrography-dataset',
          notes='IDs follow flow direction. FCODE 46006, perennial. FCODE 46003, intermittent. No surveyed water levels.'))

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    collect(cli.parse_args().cache)
