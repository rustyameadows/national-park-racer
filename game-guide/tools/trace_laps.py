"""Register the six park trail traces with their playable laps, in metres.

Run after 'node game-guide/build.mjs' or after staging the production route files.
Requires NumPy, SciPy and pyproj. The book needs only the resulting record.
"""
from hashlib import sha256
from pathlib import Path
import json
import numpy as np
from pyproj import Transformer
from scipy.spatial import cKDTree

BOOK = Path(__file__).resolve().parents[1]
ROOT = BOOK.parent
TOUR = ROOT / 'geography/tour'


def samples(line):
    dist = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    tick = np.arange(0, dist[-1], .1)
    return np.column_stack([np.interp(tick, dist, a) for a in line.T])


def measure(code):
    source = TOUR / 'routes' / (code+'.geojson')
    raw = json.loads(source.read_bytes())['features'][0]['geometry']
    assert raw['type']=='LineString'
    projection = json.loads((TOUR/'terrain'/code/'info.json').read_bytes())['crs']
    transformer = Transformer.from_crs(4326, projection, always_xy=True)
    coords = np.array(raw['coordinates'])
    points = np.column_stack(transformer.transform(coords[:,0], coords[:,1]))
    origin = np.array(json.loads((ROOT/'atlas'/code/'profile.dat').read_bytes())['origin'])
    chart = np.loadtxt(TOUR/'charts'/(code+'-line.csv'), delimiter=',', skiprows=1)
    trace = BOOK/'.work/routes'/(code+'.dat')
    route = np.fromfile(trace, '<f4').reshape((-1,7))
    scale = json.loads((ROOT/'web/gpu/bundles'/(code+'.json')).read_bytes())['scale']
    line = (chart[:,1:3]-origin)*[1,-1]
    # Catch an out-of-date chart, the wrong origin or a different grid.
    assert np.max(np.abs(line-route[:,[0,2]]/scale)) < .003, code
    local = (points-origin)*[1,-1]
    lap,walk = samples(line),samples(local)
    # Same two directed measurements as geography/tour/fit.py. No point of
    # the trail is matched to a racing distance by percentage of the lap.
    offsets = cKDTree(walk).query(lap)[0]
    back = cKDTree(lap).query(walk)[0]
    # Index a bend where a whole loop overlay would conceal the edit.
    i = np.argmax(back)
    k = int(cKDTree(line).query(walk[i])[1])
    record = dict(source=sha256(source.read_bytes()).hexdigest(),
                  trace=sha256(trace.read_bytes()).hexdigest(),
                  trail=local.round(2).tolist(),focus=k,mark=walk[i].round(2).tolist(),
                  p95=round(float(np.quantile(offsets,.95)),2),
                  maxOut=round(float(offsets.max()),2),maxBack=round(float(back[i]),2))
    print(code, k, record['p95'], record['maxOut'], record['maxBack'])
    return record


if __name__=='__main__':
    result = {code:measure(code) for code in ('ROMO','WHSA','YELL','ACAD','MORA','LAVO')}
    (BOOK/'measurements/park-trails.json').write_text(json.dumps(result,allow_nan=False,separators=(',',':'))+'\n')
