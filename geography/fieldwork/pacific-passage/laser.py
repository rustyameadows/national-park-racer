"""Crop public point data in the field frame. No moving the road to a bare-earth depression.
Keep all deck returns and separate coverage, ground, vegetation and water observations.
"""
from pathlib import Path
import argparse
import json
from collections import Counter
import laspy
import numpy as np
from pyproj import Transformer
from paths import TERRAIN,DATA,ORIGINS,CRS,read,digest,write
from inventory import record

SITES={
 'pas43':('pas',(525920,5361300,526705,5362220)),
 'dia21':('dia',(639790,5394480,640380,5395100)),
 'dia44':('dia',(636950,5396750,637865,5397900)),
 'dia13':('dia',(641540,5397700,642260,5398440)),
 'hoh39':('hoh',(430000,5301000,430870,5301980)),
 'dia16':('dia',(639630,5396660,640485,5397440)),
}
OUT=TERRAIN/'returns'
def xyz(tile):
    with np.load(OUT/(tile+'.npz')) as q:
        return q['decks'].astype('f8')/[1000,1000,1000,1]+[*ORIGINS[SITES[tile][0]][:2],0,0]

def collect(cache,name):
    area,bounds=SITES[name];l,b,r,t=bounds
    x0,y0=ORIGINS[area][:2]
    nx,ny=(r-l+1)//2,(t-b+1)//2
    lo=np.full(nx*ny,np.inf)
    hi=-lo.copy()
    ground=lo.copy();veg=hi.copy()
    src=cache/(name+'.laz')
    ids=Counter();keep=[];crest=[]
    water=[]
    with laspy.open(src) as f:
        h=f.header
        src_crs=h.parse_crs()
        # The 2016 Western Washington delivery uses the south zone throughout.
        if name=='hoh39':
            # TNM's original UTM tiles, not the later NOAA geographic conversion.
            # The header identifies the horizontal CRS only. See the task report.
            assert src_crs.to_epsg()==26910
            horiz,factor=src_crs,1.
        else:
            horiz,vertical=src_crs.sub_crs_list
            factor=vertical.axis_info[0].unit_conversion_factor
        tx=Transformer.from_crs(horiz,CRS[area],always_xy=True)
        description=dict(reference=src_crs.name,verticalScale=factor,points=h.point_count,
                         nativeBounds=[list(h.mins),list(h.maxs)],units='metres in NAD83 / UTM zone 10N and NAVD88')
        if name=='hoh39':
            description['verticalSource']='https://www.fisheries.noaa.gov/inport/item/50175/full-list'
        for chunk in f.chunk_iterator(500000):
            X,Y=tx.transform(chunk.x,chunk.y)
            valid=(X>=l)&(X<r)&(Y>b)&(Y<=t)
            if not valid.any():continue
            x=X[valid];y=Y[valid]
            z=np.asarray(chunk.z)[valid]*factor
            c=np.asarray(chunk.classification)[valid].astype('i2')
            ids.update({i:int(n) for i,n in enumerate(np.bincount(c)) if n})
            cells=((t-y)//2).astype(int)*nx+((x-l)//2).astype(int)
            ok=(c!=7)&(c!=18)
            np.minimum.at(lo,cells[ok],z[ok])
            np.maximum.at(hi,cells[ok],z[ok])
            sel=(c==2)
            np.minimum.at(ground,cells[sel],z[sel])
            sel=((c>=3)&(c<=5))|(c==1)
            np.maximum.at(veg,cells[sel],z[sel])
            if (c==9).any():water.append(z[c==9])
            if name=='dia44':
                # The class 17 returns in this tile belong to a smaller,
                # unrelated bridge. Keep the near-horizontal band of
                # unclassified points on the Diablo crest separately.
                gate=(x>=637300)&(x<=637500)&(y>=5397130)&(y<=5397530)
                top=gate & (z>372.4)&(z<373.75)
                if top.any():
                    crest.append(np.rint(np.column_stack(((x[top]-x0)*1000,(y[top]-y0)*1000,
                        z[top]*1000,c[top]))).astype('<i4'))
            sel=c==17
            if sel.any():
                keep.append(np.rint(np.column_stack(((x[sel]-x0)*1000,(y[sel]-y0)*1000,z[sel]*1000,c[sel]))).astype('<i4'))
    def pack(data):
        # Preserve outlying returns. Some flights include unclassified
        # points well above the canopy. Never wrap those into the low grid.
        raw=np.where(np.isfinite(data),np.rint(data*20),-32768)
        print(name,'range',data[np.isfinite(data)].min(initial=9999),data[np.isfinite(data)].max(initial=-9999))
        assert not np.any(np.isfinite(data)&(raw==-32768))
        return raw.astype('<i2' if raw.min()>=-32768 and raw.max()<32768 else '<i4').reshape(ny,nx)
    OUT.mkdir(exist_ok=True)
    dest=OUT/(name+'.npz')
    decks=np.vstack(keep) if keep else np.empty((0,4),'<i4')
    extra={"crest":np.vstack(crest)} if crest else {}
    np.savez_compressed(dest,**extra,decks=decks,low=pack(lo),high=pack(hi),ground=pack(ground),unclassified=pack(veg))
    summary=dict(file=dest.name,bounds=bounds,classes=dict(sorted(ids.items())),deck=len(decks),
         water_p05_p50_p95=np.percentile(np.concatenate(water),[5,50,95]).round(3).tolist() if water else None,
         bytes=dest.stat().st_size,sha256=digest(dest),**description)
    print(name,summary['deck'],summary['water_p05_p50_p95'],summary['classes'],flush=True)
    write(OUT/(name+'.json'),summary)

def main(cache,keys):
    for name in keys:collect(cache,name)
    if not all((OUT/(name+'.json')).exists() for name in SITES):return
    write(DATA/'laser.json',dict(
     note='2 m pixels, north up. Min/max non-noise, min class 2 and max classes 1/3/4/5 in 5 cm increments, -32768 void. Class 17 returns (decks) and the separate dia44 crest band are east/north millimetres from the respective study origin then NAVD88 millimetres and original class. Unclassified heights may include structures.',
     register={k:record(cache,k+'.laz','USGS 3DEP lidar point cloud') for k in SITES},
     surveys={k:read('terrain/returns/'+k+'.json') for k in SITES}))
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('cache',type=Path)
    p.add_argument('--only',nargs='+',choices=SITES)
    o=p.parse_args()
    main(o.cache,o.only or SITES)
