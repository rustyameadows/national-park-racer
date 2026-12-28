"""Canopy and bed edges from classified laser returns. Preserve crossing samples.

Two metre footprints, aligned to the DEM. High relief is not a tree unless
the returns also split. See the atlas for the native and derived layers.
"""
import argparse,json
from pathlib import Path
import laspy
import numpy as np
from inventory import record
from paths import DATA,TERRAIN,digest,write

CHIPS=["bry-396-4163","bry-397-4162","bry-397-4163","bry-397-4164","bry-397-4165",
       "bry-398-4164","bur-496-4189","bur-496-4190","bur-496-4192","bur-497-4188",
       "bur-497-4189","bur-497-4190","bur-498-4189","bur-498-4190","bur-499-4190",
       "hog-460-4180","hog-460-4189","hog-462-4188","hog-463-4180","hog-463-4181",
       "hog-463-4182","hog-463-4183","hog-463-4186","hog-463-4187","hog-463-4188",
       "lng-472-4189","lng-472-4190","lng-473-4190","lng-473-4191","lng-474-4191",
       "lng-475-4192","lng-476-4193","lng-477-4194","lng-478-4196","lng-479-4197",
       "lng-480-4197","lng-481-4196"]
SITES={
 'river':(463138,4181016,53),'wash':(481911,4196422,34),
 'ford':(463458,4182898,36),'walk':(463556,4183085,39),'loop':(463599,4183234,35),
 'calf':(463166,4181969,35)}
FOLDER=TERRAIN/'returns'

def extract(cache,k):
    _,e,n=k.split('-')
    x0=int(e)*1000;y0=int(n)*1000
    row=record(cache,k+'.laz','USGS 3DEP lidar point cloud')
    sites={name:(x,y,r) for name,(x,y,r) in SITES.items() if x-r<x0+1000 and x+r>x0 and y-r<y0+1000 and y+r>y0}
    decks={name:[] for name in sites}
    count=np.zeros(256,np.int64)
    size=500*500
    high=np.full(size,-9999.,'f');low=-high
    rock=np.full_like(high,-9999.)
    evidence=np.zeros(size,'i4')
    with laspy.open(cache/row['file']) as f:
        header=f.header
        crs=header.parse_crs()
        assert crs.is_compound and 'UTM zone 12N' in crs.name and 'NAVD88' in crs.name,crs.name
        assert all(a.unit_conversion_factor==1 for a in crs.axis_info)
        row.update(crs=crs.name,bounds=[x0,y0,x0+1000,y0+1000],points=int(header.point_count))
        for p in f.chunk_iterator(1_000_000):
            cls=np.asarray(p.classification)
            count+=np.bincount(cls,minlength=256)
            x,y,z=map(np.asarray,(p.x,p.y,p.z))
            use=(np.asarray(p.withheld)==0)&(cls!=7)&(cls!=18)&(z>1100)&(z<3200)
            use&=(x>=x0)&(x<x0+1000)&(y>=y0)&(y<y0+1000)
            for name,(a,b,r) in sites.items():
                mask=use&(abs(x-a)<=r)&(abs(y-b)<=r)
                if mask.any():decks[name].append(np.c_[x[mask],y[mask],z[mask],cls[mask]])
            ix=(499-((y[use]-y0)*.5).astype('i'))*500+((x[use]-x0)*.5).astype('i')
            v=z[use].astype('f')
            np.maximum.at(high,ix,v)
            np.minimum.at(low,ix,v)
            on=cls[use]==2
            np.maximum.at(rock,ix[on],v[on])
            m=np.asarray(p.number_of_returns)[use]>1
            evidence+=np.bincount(ix[m],minlength=size).astype('i')
    row['classes']={str(i):int(count[i]) for i in np.flatnonzero(count)}
    assert count.sum()==row['points']
    def field(rangeH,covered):
        return np.where(covered,np.minimum(254,np.rint(np.maximum(0,rangeH)*5)),255).astype('u1').reshape(500,500)
    data=dict(span=field(high-low,high>0),rock=field(rock-low,rock>0),split=field(np.sqrt(evidence)*.4,high>0))
    row['multiCells']=int((evidence>0).sum())
    row['siteCounts']={}
    for name,parts in decks.items():
        if not parts:continue
        q=np.vstack(parts)
        ox,oy,_=SITES[name]
        q[:,:2]-=[ox,oy]
        data[name]=np.rint(q*[1000,1000,1000,1]).astype('<i4')
        row['siteCounts'][name]=len(q)
    fn=FOLDER/(k+'.npz')
    np.savez_compressed(fn,**data)
    row.update(result=fn.name,exportSha=digest(fn),size=fn.stat().st_size)
    print(k,row['points'],row['siteCounts'],row['classes'].get('17',''),flush=True)
    write(cache/(k+'.result.json'),row)
    return row

def build(cache,partial=False,again=False):
    FOLDER.mkdir(exist_ok=True,parents=True)
    rows={}
    for k in CHIPS:
        if not (cache/(k+'.laz')).exists() and partial:continue
        existing=cache/(k+'.result.json')
        if again or not existing.exists() or not (FOLDER/(k+'.npz')).exists():rows[k]=extract(cache,k)
        else:
            row=json.loads(existing.read_text())
            assert digest(FOLDER/row['result'])==row['exportSha']
            rows[k]=row
    if set(rows)==set(CHIPS):
        write(DATA/'laser.json',dict(register=rows,sites=SITES,
            notes='Each footprint covers 1000 m square at 2 m, north up. Span and rock are max minus low return and max classified ground minus low return at 0.2 m, saturated at 254. Split stores twice square root of count of multi-return points. 255 = no return. Sites are easting/northing offsets and NAVD88 millimetres, then LAS class unchanged.',
            points=sum(v['points'] for v in rows.values())))
    print(len(rows),'of',len(CHIPS),flush=True)

def samples(key):
    q=[]
    for k in CHIPS:
        p=FOLDER/(k+'.npz')
        if not p.is_file():continue
        with np.load(p) as d:
            if key in d.files:q.append(d[key])
    if not q:return np.empty((0,4))
    x,y,_=SITES[key]
    return np.vstack(q)/[1000,1000,1000,1]+[x,y,0,0]

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    cli.add_argument('--partial',action='store_true')
    cli.add_argument('--again',action='store_true')
    a=cli.parse_args()
    build(a.cache,a.partial,a.again)
