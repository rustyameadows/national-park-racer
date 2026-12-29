"""Ten California crossings. Public dimensions and interpolated road profiles.

The centre is referenced to our fitted line and checked in the named NAIP
frame. The 3DEP bare-earth product usually records water beneath a structure.
The estimated deck joins the banks. No structural or inspection use.
"""
import argparse,json
from pathlib import Path
from functools import lru_cache
import numpy as np
import shapely as sh
from paths import HERE,DATA,ZONE,TO,read,write,digest
from alignment import fitted
from heights import follow,ground

DECK={
 'lewis':('8580001P','canyon',283,'kin-entry'),
 'westFork':('8580004P','canyon',1104,'kin-entry'),
 'roaring':('8580003P','canyon',7516,'kin-falls'),
 'eastFork':('8580005P','canyon',8234,'kin-falls'),
 'granite':('8580002P','canyon',9569,'kin-meadow'),
 'cedar':('8580006P','lodge',304,'kin-camp'),
 'tuolumne':('8800023P','pass',8189,'tio-camp'),
 'pohono':('8800001P','drives',22,'val-fork'),
 'sentinel':('8800004P','drives',8183,'val-cooks'),
 'yosemite':('8800003P','exit',1020,'val-cooks'),
}
URL='https://www.fhwa.dot.gov/bridge/nbi/2025/JSON/CA25.json'

def collect(cache):
    path=cache/'CA25.json'
    rows=json.loads(path.read_bytes())
    sample={}
    for name,(bid,key,station,sheet) in DECK.items():
        record,=[r for r in rows if r['BID01']==bid+'0000000']
        sample[record['BID01']]={k:record[k] for k in ('BID01','BL05','BL06','BL11','BG02','BG03','BG05','BG06','SpanSets')}
        sample[record['BID01']]['crossed']=[f.get('BF03') for f in record['Features'] if f['BF02']!='C']
    info=dict(file=path.name,url=URL,sha256=digest(path),bytes=path.stat().st_size,accessed='2026-12-29',
              source='FHWA • 2025 National Bridge Inventory, California',
              units='BL05/06 latitude and longitude in decimal degrees. BG02 total length, BG03 longest span, BG05 overall and BG06 curb width in feet.',
              dictionary='https://www.fhwa.dot.gov/bridge/snbi/datacrosswalk.cfm',
              interpretation='https://www.fhwa.dot.gov/bridge/snbi/codemapping.cfm',rows=sample)
    write(DATA/'inventory-bridges.json',info)

def build():
    db=read('data/inventory-bridges.json')['rows']
    lines=fitted()
    result={}
    for name,(bid,key,at,sheet) in DECK.items():
        row=db[bid+'0000000']
        g=lines[key];area=ZONE[key]
        pin=sh.Point(TO[area].transform(row['BL06'],row['BL05']))
        length,width,curb=np.array([row[k] for k in ('BG02','BG05','BG06')])*.3048
        a,b=at-length/2,at+length/2
        assert 0<a<b<g.length and 0<curb<=width and g.distance(pin)<7 and abs(g.project(pin)-at)<17
        # Estimate each road approach from six metres of pavement beyond the
        # footprint. The valley DEM drops before some of the reported limits.
        pad={'cedar':12,'westFork':9,'eastFork':11,'pohono':6}.get(name,10.)
        x=max(a-pad,2.5);y=min(b+pad,g.length-2.5)
        offsets=np.arange(-2.5,2.6,.5)
        banks=ground(area,follow(g,np.array([[x],[y]])+offsets))
        z=np.median(banks,axis=1)
        slope=(z[1]-z[0])/(y-x)
        assert abs(slope)<.1,(key,name,slope)
        levels=z[0]+slope*(np.array([a,b])-x)
        s=np.linspace(a,b,1+round(length/.5))
        p=follow(g,s)
        bare=ground(area,p)
        gap=np.interp(s,[a,b],levels)-bare
        chord=sh.LineString([p[0],p[-1]])
        offset=sh.distance(sh.points(p),chord)
        m=lambda x:round(float(x),4)
        span,=row['SpanSets']
        assert span['BSP02'] in (1,3) and span['BSP01']=='M01'
        result[name]=dict(key=key,source=row['BID01'],crossed=row['crossed'],sheet=sheet,
            pinDistance=m(g.distance(pin)),inventoryStation=m(g.project(pin)),bounds=[m(a),m(b)],
            count=span['BSP02'],longest_m=m(row['BG03']*.3048),
            spanLongerThanTotal=bool(row['BG03']>row['BG02']),spanType=span['BSP06'],material=span['BSP04'],
            length_m=m(length),width_m=m(width),pavement_m=m(curb),maxChordOffset_m=m(offset.max()),
            controls=[[m(x),m(z[0])],[m(y),m(z[1])]],endLevels_m=[m(v) for v in levels],
            gradePercent=m(slope*100),greatestLift_m=m(gap.max()),minLift_m=m(gap.min()))
        print(name,m(g.distance(pin)),m(length),m(offset.max()),m(slope*100),m(gap.max()),m(gap.min()))
    write(DATA/'spans.json',dict(source='inventory-bridges.json',units='metres, NAVD88. Distances from the fitted line origin.',
        note='Positions use the reported point, photo, and break of slope. End levels extend the local approach grade over the gap in the bare-earth data. Use reported span families and materials. Interpret intermediate pier positions, sections, parapets and furniture for the game.',
        spans=result))

@lru_cache(None)
def spans():return read('data/spans.json')['spans']

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('cache',nargs='?',type=Path)
    opt=parser.parse_args()
    if opt.cache:collect(opt.cache)
    build()
