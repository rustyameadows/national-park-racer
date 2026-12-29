"""Read only the PSLC 2001 cloud. The legacy LAZ headers lack a CRS.

Confirm the deposited State Plane North US feet against the federal map
before using any height. Independent check and canopy cues only. Class 1
contains mixed returns and cannot stand in for labelled ground or decks.
"""
import argparse
from pathlib import Path
import numpy as np
import laspy
from pyproj import Transformer
from paths import read,write,DATA,TERRAIN,digest
from inventory import record
from heights import fine
from bridges import measured
from scipy.spatial import cKDTree

SITES={'pas1':(524600,5360100,527900,5363352),
       'pra13':(520100,5336972,523460,5340200),
       'pra14':(521000,5335800,523420,5337320),
       'pra15':(523000,5333060,524700,5337352)}
OUT=TERRAIN/'legacy'

def extract(cache,name):
    tx=Transformer.from_crs(2285,26910,always_xy=True)
    l,b,r,t=SITES[name]
    nx=(r-l)//4;ny=(t-b)//4
    assert not (r-l)%4 and not (t-b)%4
    lo=np.full(nx*ny,np.inf);hi=-lo.copy()
    if name=='pas1':
        bridge=measured()['pass']
        tree=cKDTree(bridge[:,:2])
        check=[]
    count=0
    file=name+'.laz'
    ref=record(cache,file,'USGS 3DEP archive, Puget Sound Lidar Consortium, 2001')
    assert '/WA_PSLC_2001/' in ref['url']
    with laspy.open(cache/file) as f:
        for chunk in f.chunk_iterator(750000):
            assert np.all(chunk.classification==1)
            count+=len(chunk)
            x,y=tx.transform(chunk.x,chunk.y)
            valid=(x>=l)&(x<r)&(y>b)&(y<=t)
            x=x[valid];y=y[valid]
            z=np.asarray(chunk.z)[valid]*1200/3937
            cells=((t-y)//4).astype(int)*nx+((x-l)//4).astype(int)
            np.minimum.at(lo,cells,z)
            np.maximum.at(hi,cells,z)
            if name=='pas1':
                sel=(x>526275)&(x<526340)&(y>5361334)&(y<5361694)
                d,i=tree.query(np.c_[x[sel],y[sel]])
                use=d<3.
                check.extend(zip(i[use].tolist(),z[sel][use].tolist()))
        assert count==f.header.point_count
    def pack(z):
        return np.where(np.isfinite(z),np.rint(20*z),-32768).astype('<i2').reshape(ny,nx)
    low,high=pack(lo),pack(hi)
    j,i=np.where(low!=-32768)
    bare=fine(name[:3],np.c_[l+2+4*i,t-2-4*j])
    residual=low[j,i]*.05-bare
    assert np.sum(np.abs(residual)<.75)>1000,(name,len(residual))
    OUT.mkdir(exist_ok=True)
    dest=OUT/(name+'.npz')
    np.savez_compressed(dest,low=low,high=high)
    survey=dict(file=dest.name,sha256=digest(dest),bytes=dest.stat().st_size,points=count,bounds=SITES[name],
      cells=len(j),fineCells=int(np.isfinite(residual).sum()),within75cm=int(np.nansum(abs(residual)<.75)),
      p05_10_50_90_95=np.nanpercentile(residual,[5,10,50,90,95]).round(2).tolist())
    if name=='pas1' and len(check):
        ix,h=np.array(check).T
        h=h-bridge[ix.astype(int),2]
        d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(bridge[:,:2],axis=0),axis=1))][ix.astype(int)]
        by=[]
        for x in range(0,300,10):
            v=h[(d>=x)&(d<x+10)]
            if not len(v):continue
            by.append([x,len(v),round(float(np.median(v)),2),int((abs(v)<.8).sum())])
        survey['span']=by
        print(name,len(h),'within 80 cm',sum(abs(h)<.8),'tail',by[-10:],flush=True)
    print(name,survey['cells'],survey['within75cm'],survey['p05_10_50_90_95'],flush=True)
    return ref,survey

def build(cache):
    a={k:extract(cache,k) for k in SITES}
    reg=dict(metadata='https://www.fisheries.noaa.gov/inport/item/50139/full-list',
          units='Original 2001 returns, EPSG:2285 and NAVD88 US survey feet. Each derived 4 m cell holds min and max height in 5 cm units. North up. -32768 empty.',
          caveat='Header lacks CRS. Check absolute heights against the 2 m DEM. All returns are unclassified, so tall vegetation, low outliers and structures are expected. Independence from the legacy DEM is not assumed.',
          spanColumns=['start m along Deception Pass Bridge','returns within 3 m of centre','median difference from proposed deck (m)','number within 0.80 m of proposed elevation'],
          register={k:v[0] for k,v in a.items()},surveys={k:v[1] for k,v in a.items()})
    write(DATA/'legacy.json',reg)
if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    build(cli.parse_args().cache)
