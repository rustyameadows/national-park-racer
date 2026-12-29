"""Interpret three visible walking spans, separately from the road inventory.

Endpoint pairs are readings from the georeferenced 2024 photographs. Carry
them back to the mapped trail at both ends. Preserve the unmodified trail
and DEM and approximate deck levels from the banks. A summer foot crossing
on the path near Dana Fork has no sufficiently clear outline for a deck.
"""
from functools import lru_cache
import numpy as np
import shapely as sh
from paths import DATA,ZONE,read,write
from heights import follow,ground

# Source, measured direction, approximate bearing seats and game width.
CONTROLS={
    'zumwalt':('kin-meadow','South Fork • Zumwalt',
               [(357199.7,4072915.7),(357210.6,4072884.3)],2.42),
    'talus':('kin-end','South Fork • east trail',
             [(358386.6,4073046.3),(358412.5,4073055.2)],2.02),
    'parsons':('tio-bridge','Tuolumne • Old Tioga Road',
               [(291893.4,4194830.3),(291897.3,4194857.2)],2.67)
}

def align(path,points):
    if path not in CONTROLS:return points
    ab=np.array(CONTROLS[path][2])
    base=sh.LineString(points)
    d=base.project(sh.points(ab))
    s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(points,axis=0),axis=1))]
    u=(ab[1]-ab[0])/(d[1]-d[0])
    pos=ab[0]+(s-d[0])[:,None]*u
    margin=np.maximum(d[0]-s,s-d[1])
    f=np.clip((margin-1)/14,0.,1.)
    blend=(1-f*f*(3-2*f))[:,None]
    assert np.max(np.linalg.norm((pos-points)*blend,axis=1))<6,path
    return points+(pos-points)*blend

def study():
    from alignment import fitted
    records={}
    for path,(sheet,title,coords,width) in CONTROLS.items():
        axis=fitted()[path]
        ab=np.array(coords)
        bounds=axis.project(sh.points(ab))
        assert np.max(np.linalg.norm(follow(axis,bounds)-ab,axis=1))<.05
        stations=np.arange(np.floor(bounds[0]-13),np.ceil(bounds[1]+14),1.)
        bed=ground(ZONE[path],follow(axis,stations))
        # The public surface includes boulders and water. Use the median
        # of the short approach on dry ground, not the lowest return.
        supports=np.array([np.median(bed[(stations<bounds[0]-3)&(stations>bounds[0]-11)]),
                           np.median(bed[(stations>bounds[1]+3)&(stations<bounds[1]+11)])])
        crown=supports.mean()+.28
        level=crown+np.clip(supports-supports.mean(),-.24,.24)
        inside=(stations>=bounds[0])&(stations<=bounds[1])
        depth=np.interp(stations[inside],bounds,level)-bed[inside]
        records[path]=dict(name=title,axis=path,sheet=sheet,controls=coords,
             bounds=bounds.round(4).tolist(),length_m=round(float(np.diff(bounds)[0]),3),
             width_m=width,endLevels_m=level.round(4).tolist(),bankAt=stations.tolist(),
             ground=bed.round(3).tolist(),depths=np.percentile(depth,[0,50,100]).round(3).tolist())
    return dict(units='NAD83 / UTM 11N and NAVD88 metres. Distances along each fitted path.',
        note='Interpretations from aerial, path and ground. Unmeasured deck widths and levels. Depths are minimum, median and maximum height over bare ground. These are not bridge inventory records.',
        walks=records,ford=dict(sheet='tio-walk',axis='basin',station=732.,note='The aerial shows the crossing near Dana Fork but does not resolve a structure.'))
@lru_cache(None)
def walks():return read('data/walkways.json')['walks']

if __name__=='__main__':
    s=study()
    write(DATA/'walkways.json',s)
    for k,v in s['walks'].items():
        print(k,v['bounds'],v['endLevels_m'],v['depths'])
