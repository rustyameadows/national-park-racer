"""Recheck the two deck planes and independent lines above Long Canyon."""
import numpy as np
import shapely as sh
from shapely.ops import substring
from bridges import profile
from heights import sample
from levels import SPANS
from paths import DATA,features,highway_check,write
from plan import survey,WALLS

def offsets(source,reference):
    d,p,_=sample(source,2.)
    error=sh.distance(sh.points(p),reference)
    j=error.argmax()
    return dict(samples=len(d),mm=np.rint(np.percentile(error,[50,90,99,100])*1000).astype(int).tolist(),
        peakUTM=p[j].round(2).tolist(),station=round(float(d[j]),2))

def measure():
    original,state,(a,b)=highway_check(features())
    fed=substring(original,a,b)
    reaches={}
    for name,start,end in [('overlap',a,b),('west',a,WALLS[0]),('canyon',*WALLS)]:
        first=substring(original,start,end)
        second=substring(state,0 if start==a else state.project(sh.Point(first.coords[0])),
                                 state.length if end==b else state.project(sh.Point(first.coords[-1])))
        reaches[name]=dict(federal=offsets(first,state),state=offsets(second,fed))
    rows={}
    for k in ('river','wash'):
        line,lo,hi=SPANS[k]
        rows[k]=dict(path=line,stations=[lo,hi],**profile(k,survey()[line],lo,hi))
    return dict(crosscheck=dict(utm='EPSG:26912',percentiles=[50,90,99,100],start=round(a,3),end=round(b,3),
        stateLength=round(state.length,3),reaches=reaches,
        method='Distance to nearest point on the other complete line, sampled every two metres. Federal station limits select the reaches. Not an estimate of absolute error.'),
        structures=rows)

if __name__=='__main__':
    data=measure()
    write(DATA/'checks.json',data)
    for label,r in data['crosscheck']['reaches'].items():print(label,r['federal']['mm'],r['state']['mm'])
