"""Independent road comparison in metres. These checks do not move the courses."""
import argparse,json
from pathlib import Path
import numpy as np
import shapely as sh
from alignment import fitted,metrics
from heights import sample
from paths import DATA,digest,read,routes,project,write

CONTROL={
 'cascade':('diaWSDOT',[258]),
 'strait':('pasWSDOT',[258]),
 'landing':('praWSDOT',[13200,24406,20474,83842,145792,155036,132995]),
}

def report(cache):
    out={}
    for axis,(key,ids) in CONTROL.items():
        reg=read('data/vectors.json')[key]
        path=cache/reg['file']
        assert digest(path)==reg['sha256']
        features={f['id']:f for f in json.loads(path.read_text())['features']}
        assert set(ids)<=set(features)
        g=fitted()[axis]
        mask=sh.box(*g.bounds).buffer(100.)
        geom=sh.union_all([project(features[i]).intersection(mask) for i in ids])
        def score(road):
            st,p,d=sample(road,5)
            gap=sh.distance(sh.points(p),geom)
            return dict(count=len(st),distance=metrics(gap),peakStation=round(float(st[gap.argmax()]),2))
        out[axis]=dict(register=key,objectIds=ids,inventory=score(routes()[axis]),fit=score(g))
        print(axis,out[axis]['inventory'],out[axis]['fit'])
    write(DATA/'controls.json',dict(percentiles=[50,90,98,100],units='m',
          method='5 m chainage on each line to the nearest WSDOT feature in the independent comparison. An agreement measure, not ground truth. No state vector geometry redistributed.',checks=out))
if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    report(cli.parse_args().cache)
